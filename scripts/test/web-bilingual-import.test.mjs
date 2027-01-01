import assert from 'node:assert/strict';
import { createReadStream } from 'node:fs';
import { readFile, stat } from 'node:fs/promises';
import { createServer } from 'node:http';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright-core';
import { readOfflineContent } from './offline-storage-reader.mjs';

const webRoot = fileURLToPath(new URL('../../apps/admin_flutter/build/web/', import.meta.url));
const mime = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript',
  '.json': 'application/json',
  '.png': 'image/png',
  '.wasm': 'application/wasm',
};
const repo = 'https://raw.githubusercontent.com/arashashrafii/asan-starter-theme/main/assets/';
const starterRoot = fileURLToPath(new URL('../../apps/site/themes/asan-starter/assets/', import.meta.url));


test('fresh Web setup imports both staged starter languages through GitHub request path and survives reload', { timeout: 180_000 }, async (t) => {
  const server = createServer(async (request, response) => {
    try {
      const { pathname } = new URL(request.url, 'http://localhost');
      const file = path.resolve(webRoot, '.' + (pathname === '/' ? '/index.html' : pathname));
      if (!file.startsWith(webRoot) || !(await stat(file)).isFile()) throw new Error('Not found');
      response.setHeader('Content-Type', mime[path.extname(file)] ?? 'application/octet-stream');
      createReadStream(file).pipe(response);
    } catch {
      response.writeHead(404).end();
    }
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  t.after(() => server.close());
  const browser = await chromium.launch({
    ...(process.env.CHROME_BIN ? { executablePath: process.env.CHROME_BIN } : { channel: 'chrome' }),
    ...(process.env.ASAN_BROWSER_PROXY && {
      proxy: { server: process.env.ASAN_BROWSER_PROXY, bypass: 'localhost,127.0.0.1' },
    }),
  });
  try {
    for (const language of ['en', 'fa']) {
      await t.test(language, async () => {
        const context = await browser.newContext({ viewport: { width: 1440, height: 1000 } });
        try {
          // Deterministic transport for CI: route the exact production URLs to
          // the official starter files staged by the public-CI preparation.
          // This exercises both requests and response handling, not external
          // CDN availability. The runtime fallback has separate tests.
          await context.route(repo+'**',async route=>{
            const name=new URL(route.request().url()).pathname.split('/').at(-1);
            if(!['studio.json','studio.fa.json'].includes(name))return route.fulfill({status:404});
            return route.fulfill({status:200,body:await readFile(path.join(starterRoot,name)),headers:{'access-control-allow-origin':'*','content-type':'application/json'}});
          });
          if (language === 'fa') {
            await context.addInitScript(() => {
              if (!localStorage.getItem('flutter.studio-locale-v1')) {
                localStorage.setItem('flutter.studio-locale-v1', JSON.stringify('fa'));
              }
            });
          }
          const page = await context.newPage();
          page.setDefaultTimeout(35_000);
          const sampleRequests = new Map();
          page.on('requestfailed', (request) => {
            if (request.url().startsWith(repo)) sampleRequests.set(new URL(request.url()).pathname.split('/').at(-1), request.failure()?.errorText);
          });
          page.on('response', (response) => {
            if (response.url().startsWith(repo)) {
              sampleRequests.set(new URL(response.url()).pathname.split('/').at(-1), response.status());
            }
          });
          const activateSemantics = async () => {
            await page.locator('flt-semantics-placeholder').evaluate((node) => node.click());
          };
          await page.goto(`http://127.0.0.1:${server.address().port}/`);
          await activateSemantics();
          const start = page.getByRole('button', { name: language === 'fa' ? 'شروع با این قالب' : 'Start with Theme' });
          await start.waitFor({ state: 'attached' });
          assert.equal(await readOfflineContent(page), null);
          await page.getByRole('img', { name: /AsanStarter/i }).first().click();
          await start.click();
          await page.getByText(language === 'fa' ? 'صفحه‌ها' : 'Pages', { exact: true }).first().waitFor();
          assert.equal(sampleRequests.get('studio.json'), 200);
          assert.equal(sampleRequests.get('studio.fa.json'), 200);
          const readSaved = () => readOfflineContent(page);
          const saved = await readSaved();
          assert.equal(saved.site.language, language);
          assert.equal(saved.site.direction, language === 'fa' ? 'rtl' : 'ltr');
          const titles = saved.pages.map(({ title }) => title);
          assert.ok(titles.includes('About This Starter Site'));
          assert.ok(titles.includes('دربارهٔ این سایت نمونه'));
          await page.reload();
          await activateSemantics();
          await page.getByText(language === 'fa' ? 'صفحه‌ها' : 'Pages', { exact: true }).first().waitFor();
          assert.deepEqual(await readSaved(), saved);
        } finally {
          await context.close();
        }
      });
    }
  } finally {
    await browser.close();
  }
});
