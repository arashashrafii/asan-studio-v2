import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtemp, mkdir, readFile, writeFile, rm, readdir } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gunzipSync } from 'node:zlib';

test('public web sidecars are deterministic, exact and scoped', async () => {
  const root = await mkdtemp(join(tmpdir(), 'asan-web-compression-'));
  try {
    await mkdir(join(root, 'canvaskit', 'chromium'), {recursive:true});
    await mkdir(join(root, 'hugo'), {recursive:true});
    const assets = ['main.dart.js','canvaskit/probe.wasm','canvaskit/chromium/probe.wasm'];
    const untouched = ['canvaskit/not-wasm.js','hugo/engine.wasm','hugo/engine.wasm.gz','index.html'];
    for(const asset of [...assets,...untouched]) await writeFile(join(root,asset),Buffer.from(asset.repeat(100)));
    const script=fileURLToPath(new URL('../compress-web-assets.mjs',import.meta.url));
    const run=()=>execFileSync(process.execPath,[script,root]);
    run();
    const first = await Promise.all(assets.map(a=>readFile(join(root,a+'.gz'))));
    run();
    for (const [index,asset] of assets.entries()) {
      const zipped=await readFile(join(root,asset+'.gz'));
      assert.deepEqual(zipped,first[index]);
      assert.deepEqual(gunzipSync(zipped),await readFile(join(root,asset)));
    }
    for(const asset of untouched) assert.deepEqual(await readFile(join(root,asset)),Buffer.from(asset.repeat(100)));
    const files=await readdir(root,{recursive:true});
    assert.equal(files.some(x=>x.endsWith('.tmp')),false);
    assert.equal(files.includes('canvaskit/not-wasm.js.gz'),false);
    assert.equal(files.includes('index.html.gz'),false);
  } finally { await rm(root,{recursive:true,force:true}); }
});
