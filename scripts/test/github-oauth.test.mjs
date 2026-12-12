import assert from 'node:assert/strict';
import test from 'node:test';
import { createGitHubOAuthHandlers } from '../github_oauth.mjs';

function response() {
  return {
    statusCode: 0,
    headers: {},
    body: '',
    writeHead(status, headers) { this.statusCode = status; Object.assign(this.headers, headers); },
    setHeader(key, value) { this.headers[key] = value; },
    end(body = '') { this.body = body; },
  };
}

function request(url, body = '') {
  const parsed = new URL(url, 'https://studio.example');
  return {
    url: `${parsed.pathname}${parsed.search}`,
    headers: { host: parsed.host, origin: parsed.origin },
    on(event, callback) { if (event === 'data' && body) callback(Buffer.from(body)); if (event === 'end') queueMicrotask(callback); return this; },
  };
}

test('reports missing OAuth configuration and exact callback URL', async () => {
  const oauth = createGitHubOAuthHandlers({ env: {}, randomBytes: () => Buffer.alloc(24, 1) });
  const res = response();
  await oauth.url(request('/api/github-oauth/url'), res);
  assert.equal(res.statusCode, 501);
  assert.match(res.body, /GITHUB_OAUTH_CLIENT_ID/);
  assert.equal(JSON.parse(res.body).callbackUrl, 'https://studio.example/api/github-oauth/callback');
});

test('completes OAuth with mocked provider, exchanges a session once, and never logs tokens', async () => {
  const logs = [];
  const requests = [];
  const oauth = createGitHubOAuthHandlers({
    env: { GITHUB_OAUTH_CLIENT_ID: 'client-placeholder', GITHUB_OAUTH_CLIENT_SECRET: 'secret-placeholder', GITHUB_OAUTH_REDIRECT_URI: 'https://studio.example/api/github-oauth/callback' },
    randomBytes: (() => { let n = 0; return () => Buffer.alloc(24, ++n); })(),
    log: (message) => logs.push(message),
    fetchImpl: async (url, options) => {
      requests.push({ url, options });
      return url.includes('access_token')
        ? { ok: true, async json() { return { access_token: 'mock-access-token' } } }
        : { ok: true, async json() { return { login: 'mock-user' } } };
    },
  });
  const urlRes = response();
  await oauth.url(request('/api/github-oauth/url?platform=web'), urlRes);
  const auth = JSON.parse(urlRes.body);
  const authorize = new URL(auth.url);
  assert.equal(authorize.searchParams.get('redirect_uri'), auth.callbackUrl);
  assert.equal(authorize.searchParams.get('state'), auth.state);

  const callbackRes = response();
  await oauth.callback(request(`/api/github-oauth/callback?code=mock-code&state=${auth.state}`), callbackRes);
  assert.equal(callbackRes.statusCode, 200);
  assert.match(callbackRes.body, /mock-user/);
  assert.ok(!callbackRes.body.includes('mock-access-token'));
  assert.ok(!requests[0].options.body.includes('mock-access-token'));
  assert.equal(requests[1].options.headers.Authorization, 'Bearer mock-access-token');

  const deepLink = callbackRes.body.match(/href="(asanstudio:[^"]+)/)?.[1]?.replaceAll('&amp;', '&');
  assert.ok(deepLink);
  const callback = new URL(deepLink);
  const payload = JSON.stringify({ sessionCode: callback.searchParams.get('sessionCode'), state: auth.state });
  const exchangeRes = response();
  await oauth.exchange(request('/api/github-oauth/exchange', payload), exchangeRes);
  assert.deepEqual(JSON.parse(exchangeRes.body), { accessToken: 'mock-access-token', username: 'mock-user' });

  const replayRes = response();
  await oauth.exchange(request('/api/github-oauth/exchange', payload), replayRes);
  assert.equal(replayRes.statusCode, 400);
  assert.deepEqual(logs, []);
});

test('returns actionable denial and expired state errors without contacting GitHub', async () => {
  let now = 1_000;
  let calls = 0;
  const oauth = createGitHubOAuthHandlers({
    env: { GITHUB_OAUTH_CLIENT_ID: 'placeholder', GITHUB_OAUTH_CLIENT_SECRET: 'placeholder' },
    now: () => now,
    randomBytes: () => Buffer.alloc(24, 2),
    fetchImpl: async () => { calls++; throw new Error('unexpected network request'); },
  });
  const urlRes = response();
  await oauth.url(request('/api/github-oauth/url'), urlRes);
  const state = JSON.parse(urlRes.body).state;
  const denied = response();
  await oauth.callback(request(`/api/github-oauth/callback?error=access_denied&state=${state}`), denied);
  assert.equal(denied.statusCode, 400);
  assert.match(denied.body, /access_denied/);

  const secondUrl = response();
  await oauth.url(request('/api/github-oauth/url'), secondUrl);
  now += 11 * 60 * 1000;
  const expired = response();
  await oauth.callback(request(`/api/github-oauth/callback?code=x&state=${JSON.parse(secondUrl.body).state}`), expired);
  assert.equal(expired.statusCode, 400);
  assert.match(expired.body, /expired/);
  assert.equal(calls, 0);
});
