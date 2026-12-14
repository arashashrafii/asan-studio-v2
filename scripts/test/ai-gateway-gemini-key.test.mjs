import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';

import {
  createAiGatewayHandler,
  resolveGeminiApiKey,
} from '../ai_server.mjs';

const savedEnv = {
  GEMINI_API_KEY: process.env.GEMINI_API_KEY,
  GOOGLE_API_KEY: process.env.GOOGLE_API_KEY,
  API_KEY: process.env.API_KEY,
};

let server;
let baseUrl;

before(async () => {
  delete process.env.GEMINI_API_KEY;
  delete process.env.GOOGLE_API_KEY;
  delete process.env.API_KEY;
  server = http.createServer(createAiGatewayHandler({ goPort: 1 }));
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  for (const [key, value] of Object.entries(savedEnv)) {
    if (value === undefined) delete process.env[key];
    else process.env[key] = value;
  }
  await new Promise((resolve) => server.close(resolve));
});

test('resolveGeminiApiKey prefers a bounded per-request user key', () => {
  assert.equal(
    resolveGeminiApiKey({ headers: { 'x-gemini-api-key': ' user-key ' } }),
    'user-key',
  );
  assert.equal(resolveGeminiApiKey({ headers: {} }), '');
  assert.equal(
    resolveGeminiApiKey({ headers: { 'x-gemini-api-key': 'x'.repeat(513) } }),
    '',
  );
});

test('status reports unavailable without any key and available with user key', async () => {
  const without = await fetch(`${baseUrl}/api/ai/status`);
  assert.equal(without.status, 200);
  assert.equal((await without.json()).available, false);

  const withUserKey = await fetch(`${baseUrl}/api/ai/status`, {
    headers: { 'X-Gemini-Api-Key': 'test-user-key' },
  });
  assert.equal(withUserKey.status, 200);
  assert.equal((await withUserKey.json()).available, true);
});
