import assert from 'node:assert/strict';
import { createReadStream } from 'node:fs';
import { stat } from 'node:fs/promises';
import { createServer } from 'node:http';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright-core';

const webRoot = fileURLToPath(new URL('../../apps/admin_flutter/build/web/', import.meta.url));
const mime = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript',
  '.json': 'application/json',
  '.png': 'image/png',
  '.wasm': 'application/wasm',
};
const repo = 'https://raw.githubusercontent.com/arashashrafii/asan-starter-theme/main/assets/';
const storageKey = 'flutter.studio-offline-content-v2';

test('fresh Web setup imports both GitHub languages and survives reload', { timeout: 180_000 }, async (t) => {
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
    ...(process.env.CHROME_BIN && { executablePath: process.env.CHROME_BIN }),
    ...(process.env.ASAN_BROWSER_PROXY && {
      proxy: { server: process.env.ASAN_BROWSER_PROXY, bypass: 'localhost,127.0.0.1' },
    }),
  });
  try {
    for (const language of ['en', 'fa']) {
      await t.test(language, async () => {
        const context = await browser.newContext({ viewport: { width: 1440, height: 1000 } });
        try {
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
            if (request.url().startsWith(repo)) sampleRequests.set(request.url().slice(repo.length), request.failure()?.errorText);
          });
          page.on('response', (response) => {
            if (response.url().startsWith(repo)) {
              sampleRequests.set(response.url().slice(repo.length), response.status());
            }
          });
          const activateSemantics = async () => {
            await page.locator('flt-semantics-placeholder').evaluate((node) => node.click());
          };
          await page.goto(`http://127.0.0.1:${server.address().port}/`);
          await activateSemantics();
          const start = page.getByRole('button', { name: language === 'fa' ? 'شروع با این قالب' : 'Start with Theme' });
          await start.waitFor({ state: 'attached' });
          assert.equal(await page.evaluate((key) => localStorage.getItem(key), storageKey), null);
          await page.getByRole('img', { name: /AsanStarter/i }).first().click();
          await start.click();
          await page.waitForFunction((key) => Boolean(localStorage.getItem(key)), storageKey);
          assert.equal(sampleRequests.get('studio.json'), 200);
          assert.equal(sampleRequests.get('studio.fa.json'), 200);
          const readSaved = () => page.evaluate((key) => {
            const stored = JSON.parse(localStorage.getItem(key));
            // SharedPreferences stores the JSON string inside its own JSON envelope.
            return typeof stored === 'string' ? JSON.parse(stored) : stored;
          }, storageKey);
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
