import assert from 'node:assert/strict';
import { createReadStream } from 'node:fs';
import { readFile, stat } from 'node:fs/promises';
import { createServer } from 'node:http';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright-core';

const webRoot = fileURLToPath(
  new URL('../../apps/admin_flutter/build/web/', import.meta.url),
);
const contentTypes = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript',
  '.json': 'application/json',
  '.wasm': 'application/wasm',
};

function readStoredZip(bytes) {
  const files = new Map();
  for (let offset = 0; bytes.readUInt32LE(offset) === 0x04034b50;) {
    assert.equal(bytes.readUInt16LE(offset + 8), 0, 'ZIP entries are stored');
    const size = bytes.readUInt32LE(offset + 18);
    const nameLength = bytes.readUInt16LE(offset + 26);
    const extraLength = bytes.readUInt16LE(offset + 28);
    const nameStart = offset + 30;
    const name = bytes.toString('utf8', nameStart, nameStart + nameLength);
    const start = nameStart + nameLength + extraLength;
    offset = start + size;
    files.set(name, bytes.subarray(start, offset));
  }
  return files;
}

test('Flutter previews and exports one Hugo build with the network disabled', {
  timeout: 240_000,
}, async (t) => {
  await stat(path.join(webRoot, 'hugo/engine.wasm'));
  const server = createServer(async (request, response) => {
    const { pathname } = new URL(request.url, 'http://localhost');
    const file = path.join(webRoot, pathname === '/' ? 'index.html' : pathname);
    try {
      if (!(await stat(file)).isFile()) throw new Error('Not a static file');
      response.setHeader('Content-Type', contentTypes[path.extname(file)] ?? 'application/octet-stream');
      createReadStream(file).pipe(response);
    } catch {
      response.writeHead(404).end();
    }
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  t.after(() => server.close());

  const browser = await chromium.launch(process.env.CHROME_BIN
    ? { executablePath: process.env.CHROME_BIN }
    : { channel: 'chrome' });
  t.after(() => browser.close());
  const context = await browser.newContext({ acceptDownloads: true });
  const page = await context.newPage();
  const serverRequests = [];
  page.on('request', (request) => {
    if (/^\/(api|preview|media)\//.test(new URL(request.url()).pathname)) {
      serverRequests.push(request.url());
    }
  });

  await page.goto(`http://127.0.0.1:${server.address().port}/`);
  await page.locator('flt-semantics-placeholder').evaluate((node) => node.click());
  await page.getByRole('button', { name: 'سایت خالی' }).waitFor({ state: 'attached' });
  await page.evaluate(async () => {
    await window.asanHugoReady;
    await window.asanHugoAssetsReady;
    const build = window.asanHugoBuild;
    window.hugoBuildCount = 0;
    window.asanHugoBuild = async (...input) => {
      window.hugoBuildCount++;
      const files = await build(...input);
      const result = new Map(files);
      window.testHugoResult = {
        index: new TextDecoder().decode(result.get('index.html')),
        mediaCount: files.filter(([name]) => name.startsWith('media/')).length,
      };
      return files;
    };
  });

  await context.setOffline(true);
  assert.equal(await page.evaluate(() => fetch('/network-probe').then(() => true, () => false)), false);
  await page.getByRole('img', { name: 'پیش‌نمایش قالب Atelier' }).click();
  await page.getByRole('button', { name: 'داده نمونه' }).click();
  await page.getByRole('button', { name: 'پیش‌نمایش سایت', exact: true }).first().click();
  const frameSelector = 'iframe[title="پیش‌نمایش Hugo"]';
  const frame = page.frameLocator(frameSelector);
  await frame.locator('a[href="/about/"]').first().click({ timeout: 180_000 });
  await frame.locator('h1').filter({ hasText: 'About' }).first().waitFor();
  await page.waitForFunction((selector) => {
    const doc = document.querySelector(selector)?.contentDocument;
    return [...(doc?.images ?? [])].some((image) =>
      image.src.startsWith('blob:') && image.complete && image.naturalWidth > 0);
  }, frameSelector);
  await frame.locator('a[href="/"]').first().click();
  await frame.locator('a[href="/about/"]').first().waitFor();
  assert.equal(await page.locator(frameSelector).evaluate((iframe) =>
    iframe.contentDocument.title), 'Sara Rahanjam');

  const downloaded = page.waitForEvent('download', { timeout: 180_000 });
  await page.getByRole('button', { name: 'خروجی ZIP سایت', exact: true }).click();
  const download = await downloaded;
  const files = readStoredZip(await readFile(await download.path()));
  const rendered = await page.evaluate(() => window.testHugoResult);

  assert.deepEqual(serverRequests, []);
  assert.equal(await page.evaluate(() => window.hugoBuildCount), 1);
  assert.match(rendered.index, /Sara Rahanjam/);
  assert.equal(files.get('index.html').toString('utf8'), rendered.index);
  assert.equal([...files.keys()].filter((name) => name.startsWith('media/')).length, rendered.mediaCount);
  const sample = await readFile(
    path.join(webRoot, 'assets/assets/sample/sara_rahanjam.json'),
    'utf8',
  );
  const imagePaths = new Set(
    [...sample.matchAll(/"\/(media\/[^"]+)"/g)].map((match) => match[1]),
  );
  assert.ok(imagePaths.size > 0);
  assert.equal(rendered.mediaCount, imagePaths.size);
  for (const imagePath of imagePaths) assert.ok(files.has(imagePath), imagePath);
});
