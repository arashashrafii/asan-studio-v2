import assert from 'node:assert/strict';
import test from 'node:test';
import { createAiGatewayHandler } from '../ai_server.mjs';

function response() {
  return {
    statusCode: 0,
    headers: {},
    body: '',
    writeHead(status, headers) {
      this.statusCode = status;
      Object.assign(this.headers, headers);
    },
    end(body = '') { this.body = body; },
  };
}

function request(path, body = '{}') {
  return {
    method: 'POST',
    url: path,
    headers: { host: 'studio.example', origin: 'https://studio.example' },
    on(event, callback) {
      if (event === 'data') queueMicrotask(() => callback(Buffer.from(body)));
      if (event === 'end') queueMicrotask(callback);
      return this;
    },
  };
}

test('GitHub backup fallback refuses server-token writes even when configured', async () => {
  const previousToken = process.env.GITHUB_FALLBACK_TOKEN;
  const previousFetch = globalThis.fetch;
  process.env.GITHUB_FALLBACK_TOKEN = 'synthetic-server-token';
  let githubCalls = 0;
  globalThis.fetch = async () => {
    githubCalls++;
    throw new Error('backup endpoint must not call GitHub');
  };
  try {
    const handler = createAiGatewayHandler({ goPort: 1 });
    const res = response();
    await handler(request('/api/fallback-publish/github-backup', JSON.stringify({
      githubUsername: 'someone',
      repoName: 'public-repo',
      files: [{ path: 'backup/studio-content.json', contentBase64: 'e30=' }],
    })), res);

    assert.equal(res.statusCode, 410);
    assert.equal(JSON.parse(res.body).code, 'GITHUB_BACKUP_REQUIRES_USER_AUTH');
    assert.match(res.body, /existing private repository with write access/);
    assert.equal(githubCalls, 0);
  } finally {
    if (previousToken == null) delete process.env.GITHUB_FALLBACK_TOKEN;
    else process.env.GITHUB_FALLBACK_TOKEN = previousToken;
    globalThis.fetch = previousFetch;
  }
});
