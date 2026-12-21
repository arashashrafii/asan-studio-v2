// The Go runtime uses a Node-like filesystem interface on js/wasm.
importScripts('browserfs.min.js', 'wasm_exec.js');

const Buffer = BrowserFS.BFSRequire('buffer').Buffer;
const flags = { O_WRONLY: 1, O_RDWR: 2, O_CREAT: 64, O_EXCL: 128,
  O_TRUNC: 512, O_APPEND: 1024, O_DIRECTORY: 65536 };

function memoryFileSystem() {
  BrowserFS.initialize(new BrowserFS.FileSystem.InMemory());
  const fs = BrowserFS.BFSRequire('fs');
  const originalMkdirSync = fs.mkdirSync.bind(fs);
  fs.mkdirSync = (path, options) => {
    try {
      return originalMkdirSync(path, options);
    } catch (error) {
      if (error.code === 'EEXIST' && fs.statSync(path).isDirectory()) return;
      throw error;
    }
  };
  const directories = new Map();
  let directoryDescriptor = 1000000;

  function statForGo(stat) {
    return Object.assign(stat, {
      atimeMs: stat.atime.getTime(),
      mtimeMs: stat.mtime.getTime(),
      ctimeMs: stat.ctime.getTime(),
    });
  }

  globalThis.fs = Object.assign(Object.create(fs), {
    constants: flags,
    open(path, mode, permissions, callback) {
      try {
        const stat = fs.statSync(path);
        if (stat.isDirectory()) {
          const fd = directoryDescriptor++;
          directories.set(fd, stat);
          callback(null, fd);
          return;
        }
      } catch (error) {
        if (error.code !== 'ENOENT') {
          callback(error);
          return;
        }
      }

      let kind = mode & flags.O_RDWR ? 'r+' : 'r';
      if (mode & flags.O_CREAT) {
        if (mode & flags.O_APPEND) kind = 'a';
        else if (mode & flags.O_TRUNC || mode & flags.O_EXCL) kind = 'w';
        if (kind !== 'r+' && mode & flags.O_EXCL) kind += 'x';
        if (kind !== 'r+' && mode & flags.O_RDWR) kind += '+';
      }
      fs.open(path, kind, permissions, callback);
    },
    close(fd, callback) {
      if (directories.delete(fd)) callback(null);
      else fs.close(fd, callback);
    },
    stat(path, callback) {
      fs.stat(path, (error, stat) => callback(error, stat && statForGo(stat)));
    },
    lstat(path, callback) {
      fs.lstat(path, (error, stat) => callback(error, stat && statForGo(stat)));
    },
    fstat(fd, callback) {
      if (directories.has(fd)) {
        callback(null, statForGo(directories.get(fd)));
      } else {
        fs.fstat(fd, (error, stat) => callback(error, stat && statForGo(stat)));
      }
    },
    read(fd, bytes, offset, length, position, callback) {
      const buffer = Buffer.from(bytes.buffer, bytes.byteOffset, bytes.byteLength);
      fs.read(fd, buffer, offset, length, position, callback);
    },
    writeSync(fd, bytes) {
      if (fd !== 1 && fd !== 2) {
        return fs.writeSync(fd, Buffer.from(bytes));
      }
      console.info(new TextDecoder().decode(bytes));
      return bytes.length;
    },
    write(fd, bytes, offset, length, position, callback) {
      if (fd === 1 || fd === 2) {
        console.info(new TextDecoder().decode(bytes.subarray(offset, offset + length)));
        callback(null, length);
        return;
      }
      const buffer = Buffer.from(bytes.buffer, bytes.byteOffset, bytes.byteLength);
      fs.write(fd, buffer, offset, length, position, callback);
    },
  });
  // BrowserFS omits the error argument for some successful callbacks.
  // Go expects the Node callback convention of an explicit null.
  for (const name of ['chmod', 'chown', 'close', 'fchmod', 'fchown', 'fstat',
    'fsync', 'ftruncate', 'lchown', 'link', 'lstat', 'mkdir', 'open', 'read',
    'readdir', 'readlink', 'rename', 'rmdir', 'stat', 'symlink', 'truncate',
    'unlink', 'utimes', 'write']) {
    const method = globalThis.fs[name];
    globalThis.fs[name] = (...args) => {
      const callback = args.pop();
      if (!method) {
        queueMicrotask(() => callback(Object.assign(new Error(name), { code: 'ENOSYS' })));
        return;
      }
      method(...args, (error, ...values) =>
        queueMicrotask(() => callback(error ?? null, ...values)));
    };
  }
  return fs;
}

async function fetchWasmBytesOrCompile(url) {
  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`Hugo engine download failed (${response.status})`);
  }
  if ((response.headers.get('Content-Type') || '').includes('application/wasm')) {
    return WebAssembly.compileStreaming(response);
  }
  return WebAssembly.compile(await response.arrayBuffer());
}

async function fetchCompressedWasm() {
  if (typeof DecompressionStream === 'undefined') {
    throw new Error('Browser cannot decompress gzipped Hugo engine');
  }
  const response = await fetch('engine.wasm.gz');
  if (!response.ok) {
    throw new Error(`Hugo engine download failed (${response.status})`);
  }
  const encoding = (response.headers.get('Content-Encoding') || '').toLowerCase();
  if (encoding.includes('gzip')) {
    return WebAssembly.compile(await response.arrayBuffer());
  }
  if (!response.body) {
    throw new Error('Hugo engine response body is empty');
  }
  const stream = response.body.pipeThrough(new DecompressionStream('gzip'));
  const bytes = await new Response(stream).arrayBuffer();
  return WebAssembly.compile(bytes);
}

function clearGoTimers(go) {
  if (!go._scheduledTimeouts) return;
  for (const timerId of go._scheduledTimeouts.values()) clearTimeout(timerId);
  go._scheduledTimeouts.clear();
}

async function runHugoWasm(module, argv) {
  globalThis.process.cwd = () => '/';
  const go = new Go();
  go.env = { HOME: '/', TMPDIR: '/tmp' };
  go.argv = argv;
  let exitCode = 0;
  go.exit = (code) => {
    exitCode = code;
    clearGoTimers(go);
  };
  await go.run(await WebAssembly.instantiate(module, go.importObject));
  clearGoTimers(go);
  return exitCode;
}

async function readThemesCatalog(module) {
  const fs = memoryFileSystem();
  fs.mkdirSync('/tmp');
  const exitCode = await runHugoWasm(module, ['hugo', '--list-themes', '/themes.json']);
  if (fs.existsSync('/error.txt')) {
    throw new Error(fs.readFileSync('/error.txt', 'utf8'));
  }
  if (exitCode !== 0) {
    throw new Error(`Hugo theme discovery exited with code ${exitCode}`);
  }
  return fs.readFileSync('/themes.json', 'utf8');
}

const engine = (async () => {
  if (typeof DecompressionStream !== 'undefined') {
    try {
      return await fetchCompressedWasm();
    } catch (gzipError) {
      try {
        return await fetchWasmBytesOrCompile('engine.wasm');
      } catch (_) {
        throw gzipError;
      }
    }
  }
  return fetchWasmBytesOrCompile('engine.wasm');
})();

let cachedThemesJson = null;

engine
  .then(async (module) => {
    cachedThemesJson = await readThemesCatalog(module);
    postMessage({ ready: true, themesJson: cachedThemesJson });
  })
  .catch((error) => postMessage({ startupError: String(error) }));

function collectFiles(fs, root, relative = '') {
  return fs.readdirSync(root).flatMap((name) => {
    const path = `${root}/${name}`;
    const key = relative + name;
    return fs.statSync(path).isDirectory()
      ? collectFiles(fs, path, key + '/')
      : [[key, Uint8Array.from(fs.readFileSync(path))]];
  });
}

function removeTree(fs, path) {
  if (!fs.existsSync(path)) return;
  if (fs.statSync(path).isDirectory()) {
    for (const name of fs.readdirSync(path)) removeTree(fs, `${path}/${name}`);
    fs.rmdirSync(path);
  } else {
    fs.unlinkSync(path);
  }
}

let queue = Promise.resolve();
self.onmessage = ({ data }) => {
  queue = queue.then(async () => {
    const { id, action, content, media, themeId, themeBundle } = data;
    try {
      const module = await engine;
      if (action === 'listThemes') {
        if (!cachedThemesJson) {
          cachedThemesJson = await readThemesCatalog(module);
        }
        postMessage({ id, themesJson: cachedThemesJson });
        return;
      }
      const fs = memoryFileSystem();
      const siteRoot = `/site-${id}`;
      if (!fs.existsSync('/tmp')) fs.mkdirSync('/tmp');
      fs.mkdirSync(siteRoot);
      fs.mkdirSync(`${siteRoot}/public`);
      fs.mkdirSync(`${siteRoot}/public/media`);
      fs.writeFileSync(`${siteRoot}/content.json`, content);
      if (typeof themeId === 'string' && themeId.trim()) {
        fs.writeFileSync(`${siteRoot}/theme.txt`, themeId.trim());
      }
      if (themeBundle && themeBundle.length) {
        fs.writeFileSync(`${siteRoot}/theme.zip`, Buffer.from(themeBundle));
      }
      for (const [path, bytes] of media) {
        const isStagedAsset =
          (/^(\/media\/|\/images\/|\/assets\/)[a-zA-Z0-9_.\-/]+$/.test(path) ||
            path === '/favicon.svg' ||
            path === '/favicon.png' ||
            path === '/favicon.ico') &&
          !path.includes('..');
        if (isStagedAsset) {
          fs.mkdirSync(siteRoot + '/public' + path.substring(0, path.lastIndexOf('/')), { recursive: true });
          fs.writeFileSync(siteRoot + '/public' + path, Buffer.from(bytes));
        }
      }
      const exitCode = await runHugoWasm(module, ['hugo', siteRoot]);
      if (fs.existsSync(`${siteRoot}/error.txt`)) {
        throw new Error(fs.readFileSync(`${siteRoot}/error.txt`, 'utf8'));
      }
      if (exitCode !== 0) throw new Error(`Hugo exited with code ${exitCode}`);
      const files = collectFiles(fs, `${siteRoot}/output`);
      removeTree(fs, siteRoot);
      postMessage({ id, files }, files.map(([, bytes]) => bytes.buffer));
    } catch (error) {
      postMessage({ id, error: String(error) });
    }
  });
};
