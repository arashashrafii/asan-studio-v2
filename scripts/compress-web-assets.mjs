import { createReadStream, createWriteStream } from 'node:fs';
import { readdir, rename, rm } from 'node:fs/promises';
import { join } from 'node:path';
import { pipeline } from 'node:stream/promises';
import { createGzip } from 'node:zlib';

const root = process.argv[2];
if (!root) throw new Error('Usage: node scripts/compress-web-assets.mjs WEB_ROOT');
const assets = [join(root, 'main.dart.js')];
const canvasKit = join(root, 'canvaskit');
for (const entry of await readdir(canvasKit, { recursive: true, withFileTypes: true })) {
  if (entry.isFile() && entry.name.endsWith('.wasm')) {
    assets.push(join(entry.parentPath || entry.path, entry.name));
  }
}
for (const asset of assets) {
  const temporary = `${asset}.gz.tmp`;
  try {
    await pipeline(createReadStream(asset), createGzip({ level: 9 }), createWriteStream(temporary));
    await rename(temporary, `${asset}.gz`);
  } finally {
    await rm(temporary, { force: true });
  }
}
