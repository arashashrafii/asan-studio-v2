import { spawn, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import http from 'node:http';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import zlib from 'node:zlib';
import { createAiGatewayHandler } from './ai_server.mjs';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT_DIR = path.resolve(__dirname, '..');

function loadDotEnv() {
  const envPath = path.join(ROOT_DIR, '.env');
  if (!fs.existsSync(envPath)) return;
  const raw = fs.readFileSync(envPath, 'utf8');
  for (const line of raw.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eqIdx = trimmed.indexOf('=');
    if (eqIdx <= 0) continue;
    const key = trimmed.slice(0, eqIdx).trim();
    let val = trimmed.slice(eqIdx + 1).trim();
    if (
      (val.startsWith('"') && val.endsWith('"')) ||
      (val.startsWith("'") && val.endsWith("'"))
    ) {
      val = val.slice(1, -1);
    }
    if (key && !(key in process.env)) {
      process.env[key] = val;
    }
  }
}

loadDotEnv();

const TOOLCHAIN_DIR = process.env.ASAN_TOOLCHAIN_DIR || '/tmp/asan-toolchain';
const GO_VERSION = '1.25.5';
const FLUTTER_VERSION = '3.50.1';

const GO_DIR = path.join(TOOLCHAIN_DIR, 'go');
const FLUTTER_DIR = path.join(TOOLCHAIN_DIR, 'flutter');

const SERVER_DIR = path.join(ROOT_DIR, 'apps', 'server_go');
const SERVER_BIN = path.join(SERVER_DIR, 'build', 'studio');
const FLUTTER_DIR_APP = path.join(ROOT_DIR, 'apps', 'admin_flutter');
const FLUTTER_WEB_DIR = path.join(FLUTTER_DIR_APP, 'build', 'web');
const FLUTTER_WEB_OUTPUTS = [
  path.join(FLUTTER_WEB_DIR, 'index.html'),
  path.join(FLUTTER_WEB_DIR, 'flutter_bootstrap.js'),
  path.join(FLUTTER_WEB_DIR, 'main.dart.js'),
  path.join(FLUTTER_WEB_DIR, 'hugo', 'engine.wasm'),
  path.join(FLUTTER_WEB_DIR, 'hugo', 'engine.wasm.gz'),
];
const GENERATED_WEB_HUGO_FILES = new Set([
  'engine.wasm',
  'engine.wasm.gz',
  'wasm_exec.js',
  'wasm-exec.LICENSE.txt',
  'browserfs.min.js',
  'browserfs.LICENSE.txt',
]);

function webBundleExists() {
  return FLUTTER_WEB_OUTPUTS.every((filePath) => fs.existsSync(filePath));
}

function newestMtimeMs(paths, shouldSkip) {
  let latest = 0;
  const walk = (target) => {
    if (!fs.existsSync(target) || (shouldSkip && shouldSkip(target))) return;
    const stat = fs.statSync(target);
    if (stat.isDirectory()) {
      for (const entry of fs.readdirSync(target)) {
        walk(path.join(target, entry));
      }
      return;
    }
    if (stat.mtimeMs > latest) latest = stat.mtimeMs;
  };
  for (const p of paths) walk(p);
  return latest;
}

function goServerNeedsRebuild() {
  if (!fs.existsSync(SERVER_BIN)) return true;
  const binMtime = fs.statSync(SERVER_BIN).mtimeMs;
  const latestSrc = newestMtimeMs([
    path.join(SERVER_DIR, 'cmd'),
    path.join(SERVER_DIR, 'internal'),
    path.join(SERVER_DIR, 'go.mod'),
    path.join(SERVER_DIR, 'go.sum'),
  ]);
  return latestSrc > binMtime;
}

function webBundleNeedsRebuild() {
  if (!webBundleExists()) return true;
  const oldestOutput = Math.min(...FLUTTER_WEB_OUTPUTS.map((p) => fs.statSync(p).mtimeMs));
  const webHugoDir = path.join(FLUTTER_DIR_APP, 'web', 'hugo');
  const latestSrc = newestMtimeMs(
    [
      path.join(FLUTTER_DIR_APP, 'lib'),
      path.join(FLUTTER_DIR_APP, 'web'),
      path.join(FLUTTER_DIR_APP, 'assets'),
      path.join(FLUTTER_DIR_APP, 'pubspec.yaml'),
      path.join(SERVER_DIR, 'engine'),
      path.join(ROOT_DIR, 'apps', 'site'),
    ],
    (target) =>
      path.dirname(target) === webHugoDir &&
      GENERATED_WEB_HUGO_FILES.has(path.basename(target)),
  );
  return latestSrc > oldestOutput;
}

function log(msg) {
  console.log(`[asan-studio] ${msg}`);
}

function findInPath(cmd) {
  const res = spawnSync('which', [cmd], { encoding: 'utf8' });
  if (res.status === 0) {
    const found = (res.stdout || '').trim();
    if (found && fs.existsSync(found)) return found;
  }
  return null;
}

function run(cmd, args, opts = {}) {
  const res = spawnSync(cmd, args, {
    stdio: 'inherit',
    ...opts,
  });
  if (res.error) throw res.error;
  if (res.status !== 0) {
    throw new Error(`Command failed (${res.status}): ${cmd} ${args.join(' ')}`);
  }
}

function runQuietGo(cmd, args, opts = {}) {
  const res = spawnSync(cmd, args, {
    stdio: ['inherit', 'inherit', 'pipe'],
    encoding: 'utf8',
    ...opts,
  });
  if (res.stderr) {
    const filtered = res.stderr
      .split(/\r?\n/)
      .filter((line) => line && !/^go: (?:downloading|extracting) /.test(line))
      .join('\n');
    if (filtered) {
      process.stderr.write(`${filtered}\n`);
    }
  }
  if (res.error) throw res.error;
  if (res.status !== 0) {
    throw new Error(`Command failed (${res.status}): ${cmd} ${args.join(' ')}`);
  }
}

function ensureDir(dir) {
  fs.mkdirSync(dir, { recursive: true });
}

function sleepSync(ms) {
  Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);
}

function isPidAlive(pid) {
  if (!pid || Number.isNaN(pid)) return false;
  try {
    process.kill(pid, 0);
    return true;
  } catch {
    return false;
  }
}

function cleanupStaleToolchainArtifacts() {
  if (!fs.existsSync(TOOLCHAIN_DIR)) return;
  for (const entry of fs.readdirSync(TOOLCHAIN_DIR)) {
    const fullPath = path.join(TOOLCHAIN_DIR, entry);
    const stageMatch = entry.match(/^\.(?:flutter|go)-stage-(\d+)$/);
    if (stageMatch) {
      const pid = Number(stageMatch[1]);
      if (!isPidAlive(pid)) {
        fs.rmSync(fullPath, { recursive: true, force: true });
      }
      continue;
    }
    if (entry.endsWith('.part')) {
      try {
        const stat = fs.statSync(fullPath);
        if (Date.now() - stat.mtimeMs > 10 * 60 * 1000) {
          fs.rmSync(fullPath, { force: true });
        }
      } catch {
        // ignore
      }
    }
  }
}

function withToolchainLock(name, fn) {
  ensureDir(TOOLCHAIN_DIR);
  cleanupStaleToolchainArtifacts();
  const lockDir = path.join(TOOLCHAIN_DIR, `.${name}.lock`);
  const deadline = Date.now() + 10 * 60 * 1000;
  let acquired = false;
  while (!acquired) {
    try {
      fs.mkdirSync(lockDir);
      fs.writeFileSync(path.join(lockDir, 'pid'), `${process.pid}\n`);
      acquired = true;
    } catch (err) {
      if (err && err.code === 'EEXIST') {
        try {
          const pidRaw = fs.readFileSync(path.join(lockDir, 'pid'), 'utf8').trim();
          const pid = Number(pidRaw);
          if (pid && pid !== process.pid && !isPidAlive(pid)) {
            fs.rmSync(lockDir, { recursive: true, force: true });
            continue;
          }
        } catch {
          // ignore
        }
        if (Date.now() > deadline) {
          throw new Error(`Timed out waiting for toolchain lock: ${lockDir}`);
        }
        sleepSync(500);
      } else {
        throw err;
      }
    }
  }
  try {
    return fn();
  } finally {
    fs.rmSync(lockDir, { recursive: true, force: true });
  }
}

function ensureGo() {
  const existing = findInPath('go');
  if (existing) return existing;
  const targetBin = path.join(GO_DIR, 'bin', 'go');
  if (fs.existsSync(targetBin)) return targetBin;

  return withToolchainLock('go', () => {
    if (fs.existsSync(targetBin)) return targetBin;
    log(`Installing Go ${GO_VERSION} into ${TOOLCHAIN_DIR}...`);
    const tgz = path.join(TOOLCHAIN_DIR, `go${GO_VERSION}.linux-amd64.tar.gz.${process.pid}`);
    run('curl', ['-fsSL', `https://dl.google.com/go/go${GO_VERSION}.linux-amd64.tar.gz`, '-o', tgz]);
    const stage = path.join(TOOLCHAIN_DIR, `.go-stage-${process.pid}`);
    fs.rmSync(stage, { recursive: true, force: true });
    ensureDir(stage);
    run('tar', ['-C', stage, '-xzf', tgz]);
    fs.rmSync(tgz, { force: true });
    if (!fs.existsSync(targetBin)) {
      fs.rmSync(GO_DIR, { recursive: true, force: true });
      fs.renameSync(path.join(stage, 'go'), GO_DIR);
    }
    fs.rmSync(stage, { recursive: true, force: true });
    return targetBin;
  });
}

function extractTarXz(archivePath, destDir) {
  const xzBin = findInPath('xz');
  if (xzBin) {
    run('tar', ['--no-same-owner', '-C', destDir, '-xJf', archivePath]);
    return;
  }
  const tarBin = findInPath('tar');
  const pythonBin = findInPath('python3');
  if (tarBin && pythonBin) {
    const script = [
      'import lzma, shutil, subprocess, sys',
      'p = subprocess.Popen(["tar", "--no-same-owner", "-C", sys.argv[2], "-xf", "-"], stdin=subprocess.PIPE)',
      'with lzma.open(sys.argv[1], "rb") as src:',
      '    shutil.copyfileobj(src, p.stdin, 1024 * 1024)',
      'p.stdin.close()',
      'rc = p.wait()',
      'sys.exit(rc)',
    ].join('\n');
    run(pythonBin, ['-c', script, archivePath, destDir]);
    return;
  }
  run('python3', [
    '-c',
    `import tarfile, sys\nwith tarfile.open(sys.argv[1], 'r:xz') as tf:\n    tf.extractall(sys.argv[2])\n`,
    archivePath,
    destDir,
  ]);
}

function ensureFlutter() {
  const existing = findInPath('flutter');
  if (existing) {
    const dartBin = findInPath('dart') || path.join(path.dirname(existing), 'dart');
    return { flutter: existing, dart: dartBin };
  }
  const targetFlutter = path.join(FLUTTER_DIR, 'bin', 'flutter');
  const targetDart = path.join(FLUTTER_DIR, 'bin', 'dart');
  if (fs.existsSync(targetFlutter)) {
    return { flutter: targetFlutter, dart: targetDart };
  }

  return withToolchainLock('flutter', () => {
    if (fs.existsSync(targetFlutter)) {
      return { flutter: targetFlutter, dart: targetDart };
    }
    const stage = path.join(TOOLCHAIN_DIR, `.flutter-stage-${process.pid}`);
    fs.rmSync(stage, { recursive: true, force: true });
    ensureDir(stage);

    const gitBin = findInPath('git');
    if (gitBin) {
      log(`Cloning Flutter ${FLUTTER_VERSION} (shallow web toolchain) into ${TOOLCHAIN_DIR}...`);
      run(gitBin, [
        'clone',
        '--depth',
        '1',
        '--branch',
        FLUTTER_VERSION,
        '--single-branch',
        'https://github.com/flutter/flutter.git',
        path.join(stage, 'flutter'),
      ]);
    } else {
      log(`Installing Flutter ${FLUTTER_VERSION} into ${TOOLCHAIN_DIR}...`);
      const txz = path.join(TOOLCHAIN_DIR, `flutter_linux_${FLUTTER_VERSION}-stable.tar.xz`);
      const txzPart = `${txz}.part`;
      if (!fs.existsSync(txz)) {
        run('curl', [
          '-fSL',
          '-C',
          '-',
          `https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz`,
          '-o',
          txzPart,
        ]);
        fs.renameSync(txzPart, txz);
      }
      log(`Extracting Flutter ${FLUTTER_VERSION}...`);
      extractTarXz(txz, stage);
      fs.rmSync(txz, { force: true });
    }

    if (!fs.existsSync(targetFlutter)) {
      fs.rmSync(FLUTTER_DIR, { recursive: true, force: true });
      fs.renameSync(path.join(stage, 'flutter'), FLUTTER_DIR);
    }
    fs.rmSync(stage, { recursive: true, force: true });
    try {
      run('git', ['config', '--global', '--add', 'safe.directory', FLUTTER_DIR]);
    } catch {
      // Non-fatal if git config is not writable
    }
    log(`Preparing Flutter ${FLUTTER_VERSION} web artifacts...`);
    run(targetFlutter, [
      '--suppress-analytics',
      'precache',
      '--web',
      '--no-android',
      '--no-ios',
      '--no-linux',
      '--no-macos',
      '--no-windows',
      '--no-fuchsia',
    ], {
      env: { ...process.env, CI: 'true' },
    });
    fs.rmSync(path.join(FLUTTER_DIR, 'bin', 'cache', 'downloads'), { recursive: true, force: true });
    return { flutter: targetFlutter, dart: targetDart };
  });
}

function buildEnv(extras = []) {
  const extraPaths = [
    path.join(GO_DIR, 'bin'),
    path.join(FLUTTER_DIR, 'bin'),
    ...extras,
  ].filter((p) => fs.existsSync(p));
  return {
    ...process.env,
    CI: 'true',
    PATH: [...extraPaths, process.env.PATH || ''].join(':'),
  };
}

function buildGoServer() {
  const goBin = ensureGo();
  const env = buildEnv([path.dirname(goBin)]);
  ensureDir(path.dirname(SERVER_BIN));
  log('Building Go Web host and stateless relay...');
  runQuietGo(goBin, ['build', '-o', SERVER_BIN, './cmd/studio'], {
    cwd: SERVER_DIR,
    env,
  });
}

function ensurePublicThemes(env) {
  const themeZip = path.join(FLUTTER_DIR_APP, 'assets', 'themes', 'asan-starter-1.0.0.zip');
  const starterDir = path.join(ROOT_DIR, 'apps', 'site', 'themes', 'asan-starter');
  const staleCorporateDir = path.join(ROOT_DIR, 'apps', 'site', 'themes', 'corporate');
  if (fs.existsSync(staleCorporateDir)) {
    fs.rmSync(staleCorporateDir, { recursive: true, force: true });
  }
  const starterOk =
    fs.existsSync(themeZip) &&
    fs.existsSync(path.join(starterDir, 'hugo.json')) &&
    fs.existsSync(path.join(starterDir, 'layouts', '_default', 'baseof.html'));
  if (starterOk) return;

  log('Preparing public Hugo theme assets (asan-starter)...');
  const gitEnv = { ...env, GIT_TERMINAL_PROMPT: '0' };
  try {
    run('bash', [path.join(ROOT_DIR, 'scripts', 'prepare-theme-assets.sh')], { env: gitEnv });
  } catch (err) {
    log(`Theme asset script partially failed (${err.message}); verifying local theme bundles...`);
  }
  if (
    !fs.existsSync(themeZip) ||
    !fs.existsSync(path.join(starterDir, 'hugo.json')) ||
    !fs.existsSync(path.join(starterDir, 'layouts', '_default', 'baseof.html'))
  ) {
    ensureDir(path.dirname(themeZip));
    ensureDir(starterDir);
    if (!fs.existsSync(themeZip)) {
      const dl = spawnSync(
        'curl',
        [
          '-fsL',
          'https://github.com/arashashrafii/asan-starter-theme/releases/download/v1.0.0/asan-starter-1.0.0.zip',
          '-o',
          themeZip,
        ],
        { env: gitEnv, stdio: 'ignore' },
      );
      if (dl.status === 0 && fs.existsSync(themeZip)) {
        run('unzip', ['-oq', themeZip, '-d', starterDir], { env: gitEnv });
        return;
      }
      const tmpClone = fs.mkdtempSync(path.join(os.tmpdir(), 'asan-starter-'));
      try {
        run('git', ['clone', '-q', '--depth', '1', 'https://github.com/arashashrafii/asan-starter-theme.git', tmpClone], { env: gitEnv });
        for (const entry of ['LICENSE', 'README.md', 'hugo.json', 'preview.png', 'theme.json', 'theme.toml', 'assets', 'layouts', 'static']) {
          const src = path.join(tmpClone, entry);
          if (fs.existsSync(src)) {
            fs.cpSync(src, path.join(starterDir, entry), { recursive: true });
          }
        }
        run('python3', [
          '-c',
          'import os,sys,zipfile; root=sys.argv[1]; out=sys.argv[2]; z=zipfile.ZipFile(out,"w",zipfile.ZIP_DEFLATED); [z.write(os.path.join(r,f), os.path.relpath(os.path.join(r,f),root).replace(os.sep,"/")) for r,_,fs in os.walk(root) for f in sorted(fs)]; z.close()',
          starterDir,
          themeZip,
        ], { env: gitEnv });
      } finally {
        fs.rmSync(tmpClone, { recursive: true, force: true });
      }
    } else {
      run('unzip', ['-oq', themeZip, '-d', starterDir], { env: gitEnv });
    }
  }
}

function crc32Bytes(buf) {
  let crc = 0xffffffff;
  for (let i = 0; i < buf.length; i++) {
    crc ^= buf[i];
    for (let j = 0; j < 8; j++) {
      crc = (crc >>> 1) ^ (crc & 1 ? 0xedb88320 : 0);
    }
  }
  return (crc ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const typeBuf = Buffer.from(type, 'ascii');
  const crcBuf = Buffer.alloc(4);
  crcBuf.writeUInt32BE(crc32Bytes(Buffer.concat([typeBuf, data])), 0);
  return Buffer.concat([len, typeBuf, data, crcBuf]);
}

function makeSolidPng(width, height, [rTop, gTop, bTop], [rBot, gBot, bBot]) {
  const sig = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 2; // RGB
  const stride = 1 + width * 3;
  const raw = Buffer.alloc(stride * height);
  for (let y = 0; y < height; y++) {
    const t = height > 1 ? y / (height - 1) : 0;
    const r = Math.round(rTop + (rBot - rTop) * t);
    const g = Math.round(gTop + (gBot - gTop) * t);
    const b = Math.round(bTop + (bBot - bTop) * t);
    const rowOffset = y * stride;
    raw[rowOffset] = 0;
    for (let x = 0; x < width; x++) {
      const px = rowOffset + 1 + x * 3;
      raw[px] = r;
      raw[px + 1] = g;
      raw[px + 2] = b;
    }
  }
  const idat = zlib.deflateSync(raw);
  return Buffer.concat([
    sig,
    pngChunk('IHDR', ihdr),
    pngChunk('IDAT', idat),
    pngChunk('IEND', Buffer.alloc(0)),
  ]);
}

function ensureFallbackSampleAssets() {
  const sampleJsonPath = path.join(FLUTTER_DIR_APP, 'assets', 'sample', 'sara_rahanjam.json');
  const mediaFiles = [
    ['11111111-1111-4111-8111-111111111111.png', [37, 75, 58], [218, 210, 195]],
    ['22222222-2222-4222-8222-222222222222.png', [155, 73, 55], [245, 242, 235]],
    ['33333333-3333-4333-8333-333333333333.png', [48, 63, 79], [229, 224, 216]],
  ];

  ensureDir(path.dirname(sampleJsonPath));
  ensureDir(path.join(FLUTTER_DIR_APP, 'assets', 'sample_media'));

  for (const [name, topColor, botColor] of mediaFiles) {
    const target = path.join(FLUTTER_DIR_APP, 'assets', 'sample_media', name);
    if (!fs.existsSync(target)) {
      fs.writeFileSync(target, makeSolidPng(320, 240, topColor, botColor));
    }
  }

  if (!fs.existsSync(sampleJsonPath)) {
    const sampleDoc = {
      site: {
        name: 'Sara Rahanjam',
        tagline: 'Selected Works & Visual Studies',
        email: 'studio@example.com',
        phone: '',
        language: 'en',
        direction: 'ltr',
      },
      pages: [
        {
          id: 'page-home',
          slug: 'home',
          title: 'Home',
          published: true,
          description: {
            source: 'manual',
            value: 'Portfolio and visual studies by Sara Rahanjam.',
          },
          blocks: [
            {
              type: 'richText',
              placementId: 'blk-home-intro',
              document: {
                type: 'doc',
                blocks: [
                  {
                    type: 'heading',
                    level: 2,
                    size: 'large',
                    align: 'start',
                    children: [{ type: 'text', text: 'Atelier & Visual Studies', marks: [] }],
                  },
                  {
                    type: 'paragraph',
                    size: 'normal',
                    align: 'start',
                    children: [
                      {
                        type: 'text',
                        text: 'A curated static portfolio built offline with Asan Studio.',
                        marks: [],
                      },
                    ],
                  },
                ],
              },
            },
            {
              type: 'image',
              placementId: 'blk-home-hero',
              align: 'center',
              size: 'large',
              media: {
                src: '/media/11111111-1111-4111-8111-111111111111.png',
                alt: 'Atelier study I',
                title: 'Atelier Study I',
              },
            },
            {
              type: 'collectionView',
              placementId: 'blk-home-works',
              collectionId: 'col-works',
              view: 'list',
              sort: 'manual',
              limit: 6,
            },
          ],
        },
        {
          id: 'page-about',
          slug: 'about',
          title: 'About',
          published: true,
          description: {
            source: 'manual',
            value: 'Biography and studio notes.',
          },
          blocks: [
            {
              type: 'richText',
              placementId: 'blk-about-body',
              document: {
                type: 'doc',
                blocks: [
                  {
                    type: 'paragraph',
                    size: 'normal',
                    align: 'start',
                    children: [
                      {
                        type: 'text',
                        text: 'Exploring material texture, light, and spatial composition.',
                        marks: [],
                      },
                    ],
                  },
                ],
              },
            },
          ],
        },
      ],
      collections: [
        {
          id: 'col-works',
          slug: 'works',
          name: 'Works',
          kind: 'gallery',
          listLayout: 'grid',
          loading: 'show-more',
          pageSize: 12,
          presetId: 'gallery',
          routeBase: 'works',
          fields: [
            {
              id: 'fld-tags',
              type: 'category',
              label: 'Tags',
              categories: [
                { id: 'cat-studies', slug: 'studies', name: 'Studies' },
              ],
            },
            {
              id: 'fld-gallery',
              type: 'gallery',
              label: 'Images',
              maxItems: 10,
            },
            {
              id: 'fld-year',
              type: 'text',
              label: 'Year',
              format: 'plain',
            },
          ],
        },
      ],
      items: [
        {
          id: 'item-study-1',
          collectionId: 'col-works',
          slug: 'study-one',
          published: true,
          title: 'Study I',
          coverImage: {
            src: '/media/11111111-1111-4111-8111-111111111111.png',
            alt: 'Study I',
          },
          description: { source: 'manual', value: 'Warm botanical and mineral tone study.' },
          values: {
            'fld-tags': ['cat-studies'],
            'fld-gallery': [
              { src: '/media/11111111-1111-4111-8111-111111111111.png', alt: 'Study I' },
            ],
            'fld-year': '2026',
          },
        },
        {
          id: 'item-study-2',
          collectionId: 'col-works',
          slug: 'study-two',
          published: true,
          title: 'Study II',
          coverImage: {
            src: '/media/22222222-2222-4222-8222-222222222222.png',
            alt: 'Study II',
          },
          description: { source: 'manual', value: 'Terracotta pigment study on textured paper.' },
          values: {
            'fld-tags': ['cat-studies'],
            'fld-gallery': [
              { src: '/media/22222222-2222-4222-8222-222222222222.png', alt: 'Study II' },
            ],
            'fld-year': '2026',
          },
        },
        {
          id: 'item-study-3',
          collectionId: 'col-works',
          slug: 'study-three',
          published: true,
          title: 'Study III',
          coverImage: {
            src: '/media/33333333-3333-4333-8333-333333333333.png',
            alt: 'Study III',
          },
          description: { source: 'manual', value: 'Slate and limestone architectural composition.' },
          values: {
            'fld-tags': ['cat-studies'],
            'fld-gallery': [
              { src: '/media/33333333-3333-4333-8333-333333333333.png', alt: 'Study III' },
            ],
            'fld-year': '2026',
          },
        },
      ],
    };
    fs.writeFileSync(sampleJsonPath, `${JSON.stringify(sampleDoc, null, 2)}\n`);
  }
}

function buildFlutterWeb() {
  const goBin = ensureGo();
  const goEnv = {
    ...buildEnv([path.dirname(goBin)]),
    GOMAXPROCS: process.env.GOMAXPROCS || '2',
    GOGC: process.env.GOGC || '50',
  };
  ensurePublicThemes(goEnv);
  ensureFallbackSampleAssets();
  if (!fs.existsSync(path.join(ROOT_DIR, 'node_modules', 'browserfs', 'dist', 'browserfs.min.js'))) {
    run('npm', ['install', '--include=dev'], { cwd: ROOT_DIR, env: goEnv });
  }
  log('Building the browser Hugo engine...');
  runQuietGo('bash', ['tool/build_hugo_engine.sh', 'web'], { cwd: FLUTTER_DIR_APP, env: goEnv });

  const { flutter, dart } = ensureFlutter();
  const env = buildEnv([path.dirname(flutter), path.dirname(goBin)]);
  try {
    run('git', ['config', '--global', '--add', 'safe.directory', FLUTTER_DIR], { env });
  } catch {
    // ignore
  }
  log('Fetching Flutter packages...');
  run(flutter, ['pub', 'get'], {
    cwd: FLUTTER_DIR_APP,
    env,
  });
  log('Configuring Flutter Web runner...');
  run(dart, ['run', 'tool/configure_runners.dart', 'web'], {
    cwd: FLUTTER_DIR_APP,
    env,
  });
  log('Building Flutter Web release...');
  const cfClientId = (process.env.CLOUDFLARE_OAUTH_CLIENT_ID || '').trim() || '19daf717fdf794dfcc0020abfc08dcd7';
  const cfRedirectUri = (process.env.CLOUDFLARE_OAUTH_REDIRECT_URI || '').trim() || 'https://asan-studio.raynab.ir/oauth/callback';
  const dartDefines = [
    `--dart-define=CLOUDFLARE_OAUTH_CLIENT_ID=${cfClientId}`,
    `--dart-define=CLOUDFLARE_OAUTH_REDIRECT_URI=${cfRedirectUri}`,
  ];
  const webHelp = spawnSync(flutter, ['build', 'web', '--help'], { encoding: 'utf8', env });
  const webFlags = ['build', 'web', '--release', '--no-pub'];
  if (`${webHelp.stdout || ''}${webHelp.stderr || ''}`.includes('web-resources-cdn')) {
    webFlags.push('--no-web-resources-cdn');
  }
  if (`${webHelp.stdout || ''}${webHelp.stderr || ''}`.includes('wasm-dry-run')) {
    webFlags.push('--no-wasm-dry-run');
  }
  run(
    flutter,
    [...webFlags, ...dartDefines],
    {
      cwd: FLUTTER_DIR_APP,
      env,
    },
  );
}

function ensureWebBuilt(force = false) {
  if (force || webBundleNeedsRebuild()) {
    withToolchainLock('flutter-build', () => {
      if (force || webBundleNeedsRebuild()) {
        buildFlutterWeb();
      }
    });
  }
}

function ensureBuilt(force = false) {
  if (force || goServerNeedsRebuild()) {
    buildGoServer();
  }
  ensureWebBuilt(force);
}

const WARMUP_HTML = `<!doctype html><html lang="en" dir="ltr"><head><meta charset="utf-8"><meta http-equiv="refresh" content="4"><title>Asan Studio</title></head><body style="font-family:system-ui;padding:2rem;max-width:660px;margin:auto;background:#f7f5f1;color:#232724;line-height:1.8"><h1>Asan Studio is preparing…</h1><p>The web host is compiling and this page refreshes automatically.</p></body></html>`;

function createWarmupHandler() {
  return (req, res) => {
    if ((req.url || '').startsWith('/api/')) {
      res.writeHead(425, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end('{"error":"Server is starting up"}');
      return;
    }
    res.writeHead(200, {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-cache, no-store, must-revalidate',
    });
    res.end(WARMUP_HTML);
  };
}

function getFreePort() {
  return new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.unref();
    srv.on('error', reject);
    srv.listen(0, '127.0.0.1', () => {
      const addr = srv.address();
      const port = addr && typeof addr === 'object' ? addr.port : 0;
      srv.close(() => resolve(String(port)));
    });
  });
}

function waitForPort(host, port, timeoutMs = 15000) {
  const deadline = Date.now() + timeoutMs;
  return new Promise((resolve, reject) => {
    const attempt = () => {
      const socket = net.connect({ host, port: Number(port) });
      socket.once('connect', () => {
        socket.destroy();
        resolve();
      });
      socket.once('error', () => {
        socket.destroy();
        if (Date.now() >= deadline) {
          reject(new Error(`Timed out waiting for ${host}:${port}`));
          return;
        }
        setTimeout(attempt, 100);
      });
    };
    attempt();
  });
}

function resolveServerPort(defaultPort, isDev) {
  const nginxPort = (process.env.NGINX_PORT || '8080').trim();
  if (isDev) {
    const requested = (process.env.DEV_PORT || process.env.PORT || '').trim();
    if (requested && requested !== nginxPort) {
      return requested;
    }
    return (process.env.DEFAULT_APP_PORT || '').trim() || defaultPort;
  }
  const requested = (process.env.PORT || '').trim();
  if (requested && requested !== nginxPort) {
    return requested;
  }
  return defaultPort;
}

function runCommandAsync(cmd, args, opts = {}) {
  return new Promise((resolve, reject) => {
    const child = spawn(cmd, args, { stdio: 'inherit', ...opts });
    child.on('error', reject);
    child.on('exit', (code) => {
      if (code === 0) resolve();
      else reject(new Error(`Command failed (${code}): ${cmd} ${args.join(' ')}`));
    });
  });
}

async function startServer(defaultPort = '46219', { isDev = false } = {}) {
  const port = resolveServerPort(defaultPort, isDev);
  let activeHandler = createWarmupHandler();
  const gateway = http.createServer((req, res) => activeHandler(req, res));

  await new Promise((resolve, reject) => {
    gateway.once('error', reject);
    gateway.listen(Number(port), '0.0.0.0', resolve);
  });
  log(`Listening on 0.0.0.0:${port}...`);

  let child = null;
  let webBuilder = null;

  const forwardSignal = (signal) => {
    try {
      gateway.close();
    } catch {
      // ignore
    }
    if (webBuilder && !webBuilder.killed) {
      webBuilder.kill(signal);
    }
    if (child && !child.killed) {
      child.kill(signal);
    }
  };
  process.on('SIGINT', () => forwardSignal('SIGINT'));
  process.on('SIGTERM', () => forwardSignal('SIGTERM'));

  if (goServerNeedsRebuild()) {
    log(`Go server missing or stale; building while keeping port ${port} responsive...`);
    await runCommandAsync(process.execPath, [__filename, 'build-server'], {
      cwd: ROOT_DIR,
      env: process.env,
    });
  }

  const goPort = await getFreePort();
  const env = {
    ...buildEnv(),
    PORT: goPort,
  };

  log(`Starting Asan Studio Web host + AI gateway on 0.0.0.0:${port} (Go relay on 127.0.0.1:${goPort})...`);
  child = spawn(SERVER_BIN, [], {
    cwd: ROOT_DIR,
    env,
    stdio: 'inherit',
  });

  const earlyExit = new Promise((_, reject) => {
    child.once('exit', (code, signal) => {
      reject(new Error(`Go relay exited early (code=${code}, signal=${signal})`));
    });
  });

  await Promise.race([waitForPort('127.0.0.1', goPort), earlyExit]);
  activeHandler = createAiGatewayHandler({ goPort });

  child.on('exit', (code, signal) => {
    try {
      gateway.close();
    } catch {
      // ignore
    }
    if (webBuilder && !webBuilder.killed) {
      webBuilder.kill('SIGTERM');
    }
    if (signal) {
      process.exit(1);
    }
    process.exit(code ?? 0);
  });

  if (webBundleNeedsRebuild()) {
    log('Flutter Web bundle missing or stale; compiling in background without blocking server port...');
    webBuilder = spawn(process.execPath, [__filename, 'build-web'], {
      cwd: ROOT_DIR,
      env: process.env,
      stdio: 'inherit',
    });
    webBuilder.on('exit', (code) => {
      if (code === 0) {
        log('Background Flutter Web build complete.');
      } else if (code !== null) {
        console.error(`[asan-studio] Background Flutter Web build exited with code ${code}`);
      }
      webBuilder = null;
    });
  }
}

function lintProject() {
  run(process.execPath, ['--check', __filename]);
  run(process.execPath, ['--check', path.join(ROOT_DIR, 'scripts', 'ai_server.mjs')]);
  run(process.execPath, ['--check', path.join(ROOT_DIR, 'scripts', 'test', 'browser-hugo.test.mjs')]);
  const goBin = findInPath('go') || (fs.existsSync(path.join(GO_DIR, 'bin', 'go')) ? path.join(GO_DIR, 'bin', 'go') : null);
  if (goBin) {
    const env = {
      ...buildEnv([path.dirname(goBin)]),
      GOMAXPROCS: '1',
      GOGC: '50',
    };
    ensurePublicThemes(env);
    runQuietGo(goBin, ['vet', './...'], { cwd: SERVER_DIR, env });
    const buildActive = fs.existsSync(path.join(TOOLCHAIN_DIR, '.flutter-build.lock'));
    if (!buildActive && os.freemem() > 2_000_000_000) {
      runQuietGo(goBin, ['vet', './...'], { cwd: path.join(SERVER_DIR, 'engine'), env });
    }
  }
  log('Lint checks passed.');
}

const command = process.argv[2] || 'dev';
const forceFlag = process.argv.includes('--force');

switch (command) {
  case 'build':
    ensureBuilt(forceFlag);
    break;
  case 'build-server':
    if (forceFlag || goServerNeedsRebuild()) buildGoServer();
    break;
  case 'build-web':
    ensureWebBuilt(forceFlag);
    break;
  case 'dev':
    startServer('3000', { isDev: true }).catch((err) => {
      console.error(`[asan-studio] ${err?.message || err}`);
      process.exit(1);
    });
    break;
  case 'start':
    startServer('46219', { isDev: false }).catch((err) => {
      console.error(`[asan-studio] ${err?.message || err}`);
      process.exit(1);
    });
    break;
  case 'lint':
    lintProject();
    break;
  default:
    console.error(`Unknown command: ${command}`);
    process.exit(64);
}
