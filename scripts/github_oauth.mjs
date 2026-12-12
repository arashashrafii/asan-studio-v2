import crypto from 'node:crypto';

function sendJson(res, statusCode, payload) {
  res.writeHead(statusCode, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
  res.end(JSON.stringify(payload));
}

function readJsonBody(req, maxBytes = 16 * 1024) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on('data', chunk => { total += chunk.length; if (total > maxBytes) { reject(Object.assign(new Error('too large'), { statusCode: 413 })); req.destroy(); return; } chunks.push(chunk); });
    req.on('end', () => { try { resolve(JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}')); } catch { reject(Object.assign(new Error('bad json'), { statusCode: 400 })); } });
    req.on('error', reject);
  });
}

export function createGitHubOAuthHandlers({
  env = process.env,
  fetchImpl = globalThis.fetch,
  log = () => {},
  now = Date.now,
  randomBytes = crypto.randomBytes,
} = {}) {
  const states = new Map();
  const sessions = new Map();
  const config = () => getGitHubOAuthConfig(env);
  const callbackUrl = (req) => getGitHubOAuthCallbackUrl(req, env);
  const prune = (map) => {
    for (const [key, value] of map) if (value.expiresAt <= now()) map.delete(key);
    while (map.size > 1000) map.delete(map.keys().next().value);
  };
  const randomToken = () => randomBytes(24).toString('base64url');

  return {
    status: async (req, res) => {
      res.setHeader('Cache-Control', 'no-store');
      return sendJson(res, 200, {
        configured: config().configured,
        callbackUrl: callbackUrl(req),
      });
    },
    url: async (req, res) => {
      const { clientId, configured } = config();
      const redirectUri = callbackUrl(req);
      if (!configured) {
        return sendJson(res, 501, {
          code: 'GITHUB_OAUTH_NOT_CONFIGURED',
          callbackUrl: redirectUri,
          error: 'GitHub OAuth is not configured. Set GITHUB_OAUTH_CLIENT_ID and GITHUB_OAUTH_CLIENT_SECRET.',
        });
      }
      const parsed = new URL(req.url || '/', 'http://127.0.0.1');
      const platform = parsed.searchParams.get('platform') === 'mobile' ? 'mobile' : 'web';
      prune(states);
      const state = randomToken();
      states.set(state, { redirectUri, platform, expiresAt: now() + 10 * 60 * 1000 });
      const params = new URLSearchParams({ client_id: clientId, redirect_uri: redirectUri, scope: 'repo read:user', state });
      return sendJson(res, 200, {
        url: `https://github.com/login/oauth/authorize?${params}`,
        state,
        callbackUrl: redirectUri,
      });
    },
    callback: async (req, res) => {
      const parsed = new URL(req.url || '/', 'http://127.0.0.1');
      const code = (parsed.searchParams.get('code') || '').trim();
      const state = (parsed.searchParams.get('state') || '').trim();
      const providerError = (parsed.searchParams.get('error_description') || parsed.searchParams.get('error') || '').trim();
      prune(states);
      const saved = state ? states.get(state) : null;
      const isMobile = saved?.platform === 'mobile';
      const callback = (status, title, message, payload, deepLink) => {
        res.writeHead(status, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' });
        res.end(renderGitHubOAuthCallbackHtml({ ok: status === 200, title, message, payload, appCallbackUrl: deepLink, isMobile }));
      };
      if (providerError || !saved || !code) {
        const message = providerError || (!saved ? 'Invalid or expired GitHub OAuth state. Please try again.' : 'GitHub did not return an authorization code.');
        if (saved) states.delete(state);
        return callback(400, providerError ? 'GitHub sign-in cancelled' : 'GitHub sign-in failed', message,
          { type: 'asan-github-oauth-callback', state, error: message }, buildGitHubAppDeepLink({ state, error: message }));
      }
      states.delete(state);
      const { clientId, clientSecret, configured } = config();
      if (!configured) {
        const message = 'GitHub OAuth is not configured on the server.';
        return callback(500, 'GitHub OAuth not configured', message, { type: 'asan-github-oauth-callback', state, error: message }, buildGitHubAppDeepLink({ state, error: message }));
      }
      try {
        const tokenResp = await fetchImpl('https://github.com/login/oauth/access_token', {
          method: 'POST', headers: { Accept: 'application/json', 'Content-Type': 'application/json' },
          body: JSON.stringify({ client_id: clientId, client_secret: clientSecret, code, redirect_uri: saved.redirectUri }),
        });
        const token = await tokenResp.json().catch(() => ({}));
        const accessToken = String(token.access_token || '').trim();
        if (!tokenResp.ok || !accessToken) throw new Error('GitHub token exchange failed. Check OAuth configuration and try again.');
        const userResp = await fetchImpl('https://api.github.com/user', {
          headers: { Authorization: `Bearer ${accessToken}`, Accept: 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28', 'User-Agent': 'asan-studio' },
        });
        const user = await userResp.json().catch(() => ({}));
        const username = String(user.login || '').trim();
        if (!userResp.ok || !username) throw new Error('Could not verify GitHub user account.');
        prune(sessions);
        const sessionCode = randomToken();
        sessions.set(sessionCode, { accessToken, username, state, expiresAt: now() + 2 * 60 * 1000 });
        return callback(200, `Connected as @${username}`, 'You can close this window and return to Asan Studio.',
          { type: 'asan-github-oauth-callback', sessionCode, state }, buildGitHubAppDeepLink({ sessionCode, state }));
      } catch (error) {
        log('GitHub OAuth exchange failed.');
        const message = error instanceof Error ? error.message : 'GitHub sign-in failed. Please try again.';
        return callback(502, 'GitHub connection failed', message, { type: 'asan-github-oauth-callback', state, error: message }, buildGitHubAppDeepLink({ state, error: message }));
      }
    },
    exchange: async (req, res) => {
      let body;
      try { body = await readJsonBody(req, 16 * 1024); }
      catch (error) { return sendJson(res, error.statusCode || 400, { error: 'Invalid OAuth exchange request.' }); }
      const sessionCode = String(body.sessionCode || '').trim();
      const state = String(body.state || '').trim();
      prune(sessions);
      const entry = sessionCode ? sessions.get(sessionCode) : null;
      if (!entry || !state || entry.state !== state) return sendJson(res, 400, { error: 'Invalid or expired GitHub OAuth session.' });
      sessions.delete(sessionCode);
      return sendJson(res, 200, { accessToken: entry.accessToken, username: entry.username });
    },
  };
}

function escapeHtmlText(value) {
  return String(value || '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#39;');
}

export function getGitHubOAuthConfig(env = process.env) {
  const clientId = (env.GITHUB_OAUTH_CLIENT_ID || '').trim();
  const clientSecret = (env.GITHUB_OAUTH_CLIENT_SECRET || '').trim();
  return { clientId, clientSecret, configured: Boolean(clientId && clientSecret) };
}

export function getGitHubOAuthCallbackUrl(req, env = process.env) {
  const explicit = (env.GITHUB_OAUTH_REDIRECT_URI || '').trim();
  if (explicit) return explicit;
  const appUrl = (env.APP_URL || '').trim().replace(/\/+$/, '');
  if (appUrl) return appUrl + '/api/github-oauth/callback';
  const origin = String(req.headers.origin || '').trim().replace(/\/+$/, '');
  if (origin) return origin + '/api/github-oauth/callback';
  const host = String(req.headers['x-forwarded-host'] || req.headers.host || '127.0.0.1:3000').split(',')[0].trim();
  const proto = String(req.headers['x-forwarded-proto'] || '').split(',')[0].trim() || (/^(127\.0\.0\.1|localhost)/.test(host) ? 'http' : 'https');
  return proto + '://' + host + '/api/github-oauth/callback';
}

export function renderGitHubOAuthCallbackHtml({ok, title, message, payload, appCallbackUrl = '', isMobile = false}) {
  const safePayload = JSON.stringify(payload || {}).replace(/</g, '\\u003c');
  const safeLink = JSON.stringify(String(appCallbackUrl || '')).replace(/</g, '\\u003c');
  const escapedTitle = escapeHtmlText(title);
  const escapedMessage = escapeHtmlText(message);
  const link = appCallbackUrl
    ? `<p><a href="${escapeHtmlText(appCallbackUrl)}">Return to Asan Studio</a></p><p>${escapeHtmlText(appCallbackUrl)}</p>`
    : '';
  return `<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>${escapedTitle}</title></head><body><h1>${escapedTitle}</h1><p>${escapedMessage}</p>${link}<script>(function(){var p=${safePayload},d=${safeLink};try{if(window.opener&&!window.opener.closed){window.opener.postMessage(JSON.stringify(p),window.location.origin);window.close();}}catch(e){}try{if(typeof BroadcastChannel!=="undefined"){var c=new BroadcastChannel("asan-github-oauth");c.postMessage(JSON.stringify(p));setTimeout(function(){c.close()},1000)}}catch(e){}if(d&&(${isMobile ? 'true' : 'false'}||/Android|iPhone|iPad|iPod/i.test(navigator.userAgent||""))){setTimeout(function(){location.replace(d)},120)}})();</script></body></html>`;
}

export function buildGitHubAppDeepLink({sessionCode, state, error}) {
  const params = new URLSearchParams(); if (state) params.set('state', state); if (error) params.set('error', error); else if (sessionCode) params.set('sessionCode', sessionCode);
  return 'asanstudio://github-oauth/callback?' + params.toString();
}
