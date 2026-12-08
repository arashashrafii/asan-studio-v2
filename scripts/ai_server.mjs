import { GoogleGenAI, Type } from '@google/genai';
import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT_DIR = path.resolve(__dirname, '..');

const FREE_GEMINI_MODEL = 'gemini-4-hydrogen';
const MAX_JSON_BODY_BYTES = 32 * 1024 * 1024;

function getAiClient() {
  const apiKey = (process.env.GEMINI_API_KEY || '').trim();
  if (!apiKey) return null;
  return new GoogleGenAI({
    apiKey,
    httpOptions: { headers: { 'User-Agent': 'aistudio-build' } },
  });
}

function sendJson(res, statusCode, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
  });
  res.end(body);
}

function readJsonBody(req, maxBytes = MAX_JSON_BODY_BYTES) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on('data', (chunk) => {
      total += chunk.length;
      if (total > maxBytes) {
        reject(Object.assign(new Error('Request payload too large'), { statusCode: 413 }));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      try {
        const raw = Buffer.concat(chunks).toString('utf8');
        resolve(raw.trim() ? JSON.parse(raw) : {});
      } catch {
        reject(Object.assign(new Error('Invalid JSON payload'), { statusCode: 400 }));
      }
    });
    req.on('error', (err) => reject(err));
  });
}

function isOriginAllowed(req) {
  if (req.method === 'GET' || req.method === 'HEAD') return true;
  const origin = req.headers.origin;
  if (!origin) return true; // Same-origin or server-side test calls without Origin header
  try {
    const parsed = new URL(origin);
    const fwdHost = String(req.headers['x-forwarded-host'] || '')
      .split(',')[0]
      .trim();
    const reqHost = String(req.headers.host || '').trim();
    if (
      parsed.host &&
      ((reqHost && parsed.host === reqHost) ||
        (fwdHost && parsed.host === fwdHost))
    ) {
      return true;
    }
    return (
      origin === 'http://localhost:3000' ||
      origin === 'http://127.0.0.1:3000' ||
      origin === 'http://localhost:8080' ||
      origin === 'http://127.0.0.1:8080'
    );
  } catch {
    return false;
  }
}

function slugify(value, fallback = 'item') {
  const cleaned = String(value || '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
  return cleaned || fallback;
}

function safeHex(candidate, fallback) {
  const trimmed = String(candidate || '').trim();
  return /^#[0-9a-fA-F]{6}$/.test(trimmed) ? trimmed : fallback;
}

function sanitizeSvg(rawSvg, title = 'Artwork') {
  let svg = String(rawSvg || '').trim();
  const start = svg.indexOf('<svg');
  const end = svg.lastIndexOf('</svg>');
  if (start < 0 || end < 0) return null;
  svg = svg.slice(start, end + 6);
  svg = svg
    .replace(/<script[\s\S]*?>[\s\S]*?<\/script>/gi, '')
    .replace(/\son[a-z]+\s*=\s*(['"])[\s\S]*?\1/gi, '')
    .replace(/javascript:/gi, '');
  if (!/xmlns\s*=/.test(svg)) {
    svg = svg.replace('<svg', '<svg xmlns="http://www.w3.org/2000/svg"');
  }
  if (!/viewBox\s*=/.test(svg)) {
    svg = svg.replace('<svg', '<svg viewBox="0 0 800 600"');
  }
  if (!svg.includes('<title>') && title) {
    const escapedTitle = title
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;');
    svg = svg.replace(/<svg([^>]*)>/, `<svg$1><title>${escapedTitle}</title>`);
  }
  return svg;
}

function parseAiJson(text) {
  const raw = String(text || '').trim();
  if (!raw) throw new Error('Empty response from Gemini');
  try {
    return JSON.parse(raw);
  } catch {
    const fenced = raw.match(/```(?:json)?\s*([\s\S]*?)```/i);
    if (fenced) {
      return JSON.parse(fenced[1].trim());
    }
    const firstBrace = raw.indexOf('{');
    const lastBrace = raw.lastIndexOf('}');
    if (firstBrace >= 0 && lastBrace > firstBrace) {
      return JSON.parse(raw.slice(firstBrace, lastBrace + 1));
    }
    throw new Error('Could not parse structured JSON from Gemini');
  }
}

function formatAiError(err) {
  const msg = String(err?.message || err || 'AI request failed');
  if (msg.includes('API key') || msg.includes('401') || msg.includes('403')) {
    return 'Gemini free service authentication failed. Please check server configuration.';
  }
  if (msg.includes('429') || msg.toLowerCase().includes('quota')) {
    return 'Gemini free tier rate limit reached. Please try again in a few moments.';
  }
  return msg;
}

const LOCALE_NAMES = {
  en: 'English',
  fa: 'Persian (Farsi)',
  ar: 'Arabic',
  es: 'Spanish',
  fr: 'French',
  de: 'German',
  pt: 'Portuguese',
  it: 'Italian',
  ru: 'Russian',
  tr: 'Turkish',
  zh: 'Chinese (Simplified)',
  ja: 'Japanese',
  ko: 'Korean',
  hi: 'Hindi',
  ur: 'Urdu',
  id: 'Indonesian',
  nl: 'Dutch',
  pl: 'Polish',
  uk: 'Ukrainian',
  vi: 'Vietnamese',
  th: 'Thai',
  sv: 'Swedish',
  bn: 'Bengali',
  he: 'Hebrew',
};

function resolveLocaleName(locale) {
  const code = String(locale || 'en').trim().toLowerCase();
  return LOCALE_NAMES[code] || 'English';
}

function localeInstruction(locale) {
  const name = resolveLocaleName(locale);
  return `Respond to the user in natural, clear ${name} unless the user explicitly writes or asks for another language.`;
}

function loadAtelierPartial(relPath) {
  const full = path.join(ROOT_DIR, 'apps', 'site', 'themes', 'asan-starter', relPath);
  if (fs.existsSync(full)) {
    return fs.readFileSync(full, 'utf8');
  }
  return null;
}

function buildThemeFiles({
  id,
  name,
  version = '1.0.0',
  description,
  categories,
  tokens,
  customCss,
  fontPair,
  headerLayout,
  heroEyebrow,
}) {
  const safeId = slugify(id, `theme-${Date.now().toString(36)}`);
  const bg = safeHex(tokens?.background, '#f5f2eb');
  const fg = safeHex(tokens?.foreground, '#222624');
  const accent = safeHex(tokens?.accent, '#9b4937');
  const surface = tokens?.surface && /^#[0-9a-fA-F]{6}$/.test(tokens.surface)
    ? tokens.surface
    : bg;

  const headingFont =
    fontPair === 'sans'
      ? "system-ui, -apple-system, 'Segoe UI', sans-serif"
      : fontPair === 'mono'
        ? "'SFMono-Regular', Consolas, 'Liberation Mono', monospace"
        : "Georgia, 'Times New Roman', serif";
  const bodyFont =
    fontPair === 'serif'
      ? "Georgia, 'Times New Roman', serif"
      : "system-ui, -apple-system, 'Segoe UI', Arial, sans-serif";

  const themeManifest = {
    id: safeId,
    name: String(name || 'Custom Studio Theme').trim(),
    version,
    studioContractVersion: '1',
    categories: Array.isArray(categories) && categories.length > 0 ? categories : ['custom'],
    description: String(description || 'AI-crafted Asan Studio Hugo theme').trim(),
    tokens: {
      background: bg,
      foreground: fg,
      accent,
    },
  };

  const hugoConfig = {
    baseURL: '/',
    disableKinds: ['taxonomy', 'term', 'RSS', 'sitemap', '404'],
    enableRobotsTXT: false,
  };

  const headerAlignmentCss =
    headerLayout === 'centered'
      ? 'header{flex-direction:column;text-align:center;gap:14px}nav{justify-content:center}'
      : headerLayout === 'stacked'
        ? 'header{flex-direction:column;align-items:flex-start;gap:14px}'
        : '';

  const baseCss = `
*{box-sizing:border-box}
:root{--bg:${bg};--fg:${fg};--accent:${accent};--surface:${surface};--border:color-mix(in srgb,${fg} 14%,transparent);--muted:color-mix(in srgb,${fg} 64%,transparent)}
body{margin:0;background:var(--bg);color:var(--fg);font-family:${bodyFont};line-height:1.75;font-size:16px}
a{color:inherit;text-decoration:none;transition:color .18s ease}
a:hover{color:var(--accent)}
header,footer{display:flex;justify-content:space-between;align-items:center;gap:24px;padding:22px 6vw;border-bottom:1px solid var(--border)}
${headerAlignmentCss}
nav{display:flex;gap:24px;flex-wrap:wrap;font-size:14px;font-weight:500}
.brand{font-family:${headingFont};font-size:24px;font-weight:700;letter-spacing:-0.01em}
main{max-width:1280px;margin:auto;padding:56px 6vw}
h1{font-family:${headingFont};font-size:clamp(36px,5.5vw,68px);font-weight:600;line-height:1.15;margin:18px 0}
h2,h3{font-family:${headingFont};font-weight:600}
.eyebrow{display:inline-block;letter-spacing:.14em;text-transform:uppercase;font-size:11px;font-weight:700;color:var(--accent);margin-bottom:8px}
.hero{max-width:960px;margin:16px 0 64px;padding-bottom:32px;border-bottom:1px solid var(--border)}
.hero p{max-width:620px;color:var(--muted);font-size:18px}
.grid,.v2-collection-items{display:grid;grid-template-columns:repeat(auto-fill,minmax(280px,1fr));gap:28px}
.card,.v2-item-card{display:block;border:1px solid var(--border);border-radius:14px;padding:16px;background:color-mix(in srgb,var(--fg) 3%,var(--bg));transition:transform .2s ease,border-color .2s ease}
.card:hover,.v2-item-card:hover{transform:translateY(-2px);border-color:var(--accent)}
.card[hidden],.v2-collection-items .v2-item-card[hidden]{display:none}
.card img,.v2-item-card>img{width:100%;height:240px;object-fit:cover;border-radius:10px;background:color-mix(in srgb,var(--fg) 6%,var(--bg))}
.v2-item-card h2,.v2-item-card h3{margin:12px 0 4px}
.muted,.v2-item-card p,.v2-item-card time,.v2-page-image figcaption{color:var(--muted)}
.category-list{font-size:12px;font-weight:600;letter-spacing:.08em;text-transform:uppercase;color:var(--accent);margin:8px 0}
.category-filters{display:flex;gap:10px;flex-wrap:wrap;margin:0 0 28px}
.category-filters button,.v2-pagination a,.v2-show-more{border:1px solid var(--border);background:transparent;color:var(--fg);border-radius:999px;padding:8px 18px;cursor:pointer;font:inherit;font-size:13px;min-height:42px}
.category-filters button.active,.category-filters button:hover,.v2-pagination a:hover,.v2-show-more:hover{background:var(--accent);color:#fff;border-color:var(--accent)}
.gallery,.v2-page-gallery{display:grid;grid-template-columns:repeat(auto-fill,minmax(260px,1fr));gap:20px;margin-top:28px}
figure{margin:0}figure img{width:100%;height:auto;display:block;border-radius:10px}figcaption{color:var(--muted);font-size:13px;margin-top:8px}
.prose,.v2-rich-block{line-height:1.9;white-space:pre-wrap}
.v2-collection-view{margin:40px 0}
.v2-collection-heading{display:flex;justify-content:space-between;align-items:center;gap:14px;margin-bottom:18px}
.v2-collection-heading a{color:var(--accent);font-weight:600}
.v2-collection-items.v2-view-list{grid-template-columns:1fr}
.v2-collection-items.v2-view-masonry,.v2-page-gallery.v2-gallery-masonry{display:block;columns:3 240px;column-gap:22px}
.v2-collection-items.v2-view-masonry .v2-item-card,.v2-page-gallery.v2-gallery-masonry figure{display:inline-block;width:100%;margin-bottom:22px;break-inside:avoid}
.v2-align-start{text-align:start}.v2-align-center{text-align:center}.v2-align-end{text-align:end}
.v2-size-small{font-size:.875em}.v2-size-normal{font-size:1em}.v2-size-large{font-size:1.25em}
.v2-page-image{max-width:100%;margin:2rem 0}.v2-page-image img{display:block;max-width:100%;height:auto;border-radius:12px}
.v2-image-align-start{margin-inline-start:0;margin-inline-end:auto}.v2-image-align-center{margin-inline:auto}.v2-image-align-end{margin-inline-start:auto;margin-inline-end:0}
.v2-page-image.v2-image-size-small{width:min(42%,360px)}.v2-page-image.v2-image-size-medium{width:min(68%,640px)}.v2-page-image.v2-image-size-large{width:100%}
.item-cover{display:block;width:100%;max-height:68vh;object-fit:contain;border-radius:14px;margin:24px auto}
.gallery-item-navigation{display:flex;justify-content:space-between;align-items:center;gap:16px;margin:14px 0}
footer{margin-top:64px;border-top:1px solid var(--border);border-bottom:0;flex-wrap:wrap;font-size:13px;color:var(--muted)}
a:focus-visible,button:focus-visible{outline:3px solid var(--accent);outline-offset:3px}
@media(max-width:650px){header{align-items:flex-start;flex-direction:column}nav{gap:14px}main{padding-top:32px}.v2-collection-items.v2-view-masonry,.v2-page-gallery.v2-gallery-masonry{columns:1}}
${String(customCss || '').replace(/<\/style/gi, '')}
`.trim();

  const baseofHtml = `{{- $studio := partialCached "studio-data.html" . -}}
{{- $route := index $studio.routes .Params.routeKey -}}
{{- $title := $studio.site.name -}}
{{- $description := $studio.site.tagline -}}
{{- if $route -}}
  {{- if $route.title -}}{{- $title = $route.title -}}{{- end -}}
  {{- if $route.description -}}{{- $description = $route.description -}}{{- end -}}
{{- end -}}
<!doctype html>
<html lang="{{ $studio.site.language }}" dir="{{ $studio.site.direction }}">
<head>
  <meta charset="utf-8"/>
  <meta name="viewport" content="width=device-width, initial-scale=1"/>
  <meta name="description" content="{{ $description }}"/>
  <link rel="icon" type="image/svg+xml" href="/favicon.svg"/>
  <title>{{ if eq $title $studio.site.name }}{{ $studio.site.name }}{{ else }}{{ $title }} — {{ $studio.site.name }}{{ end }}</title>
  <style>${baseCss}</style>
</head>
<body>
  <header>
    <a class="brand" href="/">{{ $studio.site.name }}<span style="color:var(--accent)">.</span></a>
    <nav>
      <a href="/">{{ $studio.nav.homeTitle }}</a>
      {{ range $studio.nav.pages }}<a href="/{{ .slug }}/">{{ .title }}</a>{{ end }}
    </nav>
  </header>
  <main>{{ block "main" . }}{{ end }}</main>
  <footer>
    <span>{{ $studio.site.name }} · {{ $studio.year }}</span>
    {{ with $studio.site.phone }}<span>{{ . }}</span>{{ end }}
    {{ with $studio.site.email }}<a href="mailto:{{ . }}">{{ . }}</a>{{ end }}
  </footer>
</body>
</html>
`;

  const eyebrowLabel = String(heroEyebrow || '').trim();
  const indexHtml = `{{- define "main" -}}
{{- $studio := partialCached "studio-data.html" . -}}
{{- $route := index $studio.routes .Params.routeKey -}}
{{- if $route.hasHomePage -}}
  <section class="hero">
    <span class="eyebrow">${eyebrowLabel ? eyebrowLabel.replace(/\{\{|\}\}/g, '') : '{{ $studio.site.name }}'}</span>
    <h1>{{ $route.heroTitle }}</h1>
    {{- if $route.hasManualDescription -}}
      <p>{{ $route.manualDescription }}</p>
    {{- end -}}
  </section>
  {{- partial "v2-page-blocks.html" $route.blocks -}}
{{- else -}}
  <section class="hero">
    <span class="eyebrow">{{ $studio.site.name }}</span>
    <h1>{{ $route.heroTitle }}</h1>
  </section>
  {{- if $route.fallbackCollection -}}
    {{- partial "v2-collection-view.html" $route.fallbackCollection -}}
  {{- end -}}
{{- end -}}
{{- end -}}
`;

  const files = {
    'theme.json': `${JSON.stringify(themeManifest, null, 2)}\n`,
    'hugo.json': `${JSON.stringify(hugoConfig, null, 2)}\n`,
    'layouts/_default/baseof.html': baseofHtml,
    'layouts/index.html': indexHtml,
    'layouts/page/single.html':
      loadAtelierPartial('layouts/page/single.html') ||
      `{{- define "main" -}}{{- $studio := partialCached "studio-data.html" . -}}{{- $route := index $studio.routes .Params.routeKey -}}<h1>{{ $route.pageTitle }}</h1>{{- partial "v2-page-blocks.html" $route.blocks -}}{{- end -}}\n`,
    'layouts/collection/single.html':
      loadAtelierPartial('layouts/collection/single.html') ||
      `{{- define "main" -}}{{- $studio := partialCached "studio-data.html" . -}}{{- $isFa := eq $studio.site.language "fa" -}}{{- $route := index $studio.routes .Params.routeKey -}}<h1>{{ $route.heading }}</h1>{{- partial "v2-collection-listing.html" (dict "listing" $route.listing "isFa" $isFa) -}}{{- end -}}\n`,
    'layouts/item/single.html':
      loadAtelierPartial('layouts/item/single.html') ||
      `{{- define "main" -}}{{- $studio := partialCached "studio-data.html" . -}}{{- $route := index $studio.routes .Params.routeKey -}}<h1>{{ $route.heading }}</h1>{{- end -}}\n`,
    'layouts/partials/studio-data.html':
      '{{- return (resources.Get "studio.json" | transform.Unmarshal) -}}\n',
  };

  for (const partialName of [
    'layouts/partials/v2-page-blocks.html',
    'layouts/partials/v2-collection-view.html',
    'layouts/partials/v2-collection-listing.html',
    'layouts/partials/v2-image-block.html',
    'layouts/partials/v2-inline-node.html',
    'layouts/partials/v2-rich-text.html',
    'layouts/partials/v2-text-block.html',
  ]) {
    const content = loadAtelierPartial(partialName);
    if (content) {
      files[partialName] = content;
    }
  }

  return { themeManifest, files };
}

async function handleAiChat(req, res) {
  const ai = getAiClient();
  if (!ai) {
    return sendJson(res, 503, {
      error: 'GEMINI_API_KEY is not configured on the server.',
    });
  }
  const body = await readJsonBody(req);
  const messages = Array.isArray(body.messages) ? body.messages : [];
  const fieldContext = body.fieldContext || null;
  const helpContext = body.helpContext || null;
  const siteContext = body.siteContext || null;
  const locale = String(body.locale || 'en').trim().toLowerCase();
  const userEmail = String(body.userEmail || req.headers['x-studio-user'] || '').trim();

  const historyLines = messages
    .slice(-12)
    .map((m) => `${m.role === 'assistant' ? 'Assistant' : 'User'}: ${String(m.content || '')}`)
    .join('\n');

  const isFieldMode = Boolean(fieldContext);
  const systemInstruction = [
    'You are the built-in AI creative and editorial assistant inside Asan Studio (an offline-first static site builder & CMS).',
    localeInstruction(locale),
    userEmail ? `Signed-in user identity: ${userEmail}.` : '',
    siteContext ? `Current site context: ${JSON.stringify(siteContext)}` : '',
    fieldContext
      ? `The user clicked AI chat next to a CMS field: ${JSON.stringify(fieldContext)}. Help them write, translate, improve, or brainstorm content for this exact field. When appropriate, put the clean ready-to-paste field text inside "suggestedText" (without markdown fences or conversational fluff). If the user asks for an image/illustration, put a detailed visual prompt in "imagePrompt".`
      : helpContext
        ? `The user requested contextual help for screen/topic: ${JSON.stringify(helpContext)}. Provide practical, accurate step-by-step guidance specific to Asan Studio (pages, collections, themes, offline preview, ZIP export, Cloudflare/GitHub/Arvan/FTP publishing).`
        : 'Answer concisely and helpfully about Asan Studio.',
  ]
    .filter(Boolean)
    .join('\n');

  const response = await ai.models.generateContent({
    model: FREE_GEMINI_MODEL,
    contents: historyLines || 'Hello! How can I help with my website?',
    config: {
      systemInstruction,
      responseMimeType: 'application/json',
      responseSchema: isFieldMode
        ? {
            type: Type.OBJECT,
            properties: {
              reply: { type: Type.STRING },
              suggestedText: { type: Type.STRING },
              imagePrompt: { type: Type.STRING },
            },
            required: ['reply'],
          }
        : {
            type: Type.OBJECT,
            properties: {
              reply: { type: Type.STRING },
              steps: {
                type: Type.ARRAY,
                items: { type: Type.STRING },
              },
            },
            required: ['reply'],
          },
    },
  });

  const parsed = parseAiJson(response.text);
  return sendJson(res, 200, {
    reply: String(parsed.reply || ''),
    suggestedText: parsed.suggestedText ? String(parsed.suggestedText) : null,
    imagePrompt: parsed.imagePrompt ? String(parsed.imagePrompt) : null,
    steps: Array.isArray(parsed.steps) ? parsed.steps.map(String) : [],
  });
}

async function handleAiGenerateImage(req, res) {
  const ai = getAiClient();
  if (!ai) {
    return sendJson(res, 503, {
      error: 'GEMINI_API_KEY is not configured on the server.',
    });
  }
  const body = await readJsonBody(req);
  const prompt = String(body.prompt || '').trim();
  const style = String(body.style || 'editorial vector illustration').trim();
  const locale = resolveLocaleName(body.locale);
  if (!prompt) {
    return sendJson(res, 400, { error: 'Image prompt is required.' });
  }

  const response = await ai.models.generateContent({
    model: FREE_GEMINI_MODEL,
    contents: `Create a rich, layered, high-craft SVG artwork (viewBox="0 0 800 600", width="800", height="600") for: "${prompt}". Visual style: ${style}. Use refined harmonious gradients (<defs><linearGradient>...), geometric/organic vector shapes, crisp composition, depth, shadows, and zero external image/font URLs. Also return concise alt text and a short title in ${locale}.`,
    config: {
      systemInstruction:
        'You are an editorial illustrator and SVG designer. Return ONLY valid JSON matching the schema. The svg field must be a self-contained <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 800 600" width="800" height="600">...</svg> with rich artwork and NO <script> tags or external URLs.',
      responseMimeType: 'application/json',
      responseSchema: {
        type: Type.OBJECT,
        properties: {
          svg: { type: Type.STRING },
          alt: { type: Type.STRING },
          title: { type: Type.STRING },
        },
        required: ['svg', 'alt', 'title'],
      },
    },
  });

  const parsed = parseAiJson(response.text);
  const svg = sanitizeSvg(parsed.svg, parsed.title || prompt);
  if (!svg) {
    return sendJson(res, 502, {
      error: 'Generated artwork was not valid SVG. Please refine your prompt and try again.',
    });
  }
  return sendJson(res, 200, {
    svg,
    alt: String(parsed.alt || prompt).trim(),
    title: String(parsed.title || prompt).trim(),
    width: 800,
    height: 600,
  });
}

async function handleAiGenerateTheme(req, res) {
  const ai = getAiClient();
  if (!ai) {
    return sendJson(res, 503, {
      error: 'GEMINI_API_KEY is not configured on the server.',
    });
  }
  const body = await readJsonBody(req);
  const prompt = String(body.prompt || '').trim();
  const locale = resolveLocaleName(body.locale);
  if (!prompt) {
    return sendJson(res, 400, { error: 'Theme prompt is required.' });
  }

  const response = await ai.models.generateContent({
    model: FREE_GEMINI_MODEL,
    contents: `Design a new Asan Studio Theme Contract v1 website theme based on: "${prompt}". Provide valid 6-digit hex colors with accessible foreground/background contrast, a kebab-case slug id (lowercase a-z, digits, hyphens), display name, short description (${locale}), fontPair ("serif" | "sans" | "mono"), headerLayout ("classic" | "centered" | "stacked"), optional customCss rules (only standard CSS, no HTML tags), and an optional short heroEyebrow.`,
    config: {
      systemInstruction:
        'You are a senior web theme designer creating Asan Studio Theme Contract v1 themes. Always ensure strong WCAG contrast between background and foreground hex colors.',
      responseMimeType: 'application/json',
      responseSchema: {
        type: Type.OBJECT,
        properties: {
          id: { type: Type.STRING },
          name: { type: Type.STRING },
          description: { type: Type.STRING },
          categories: { type: Type.ARRAY, items: { type: Type.STRING } },
          tokens: {
            type: Type.OBJECT,
            properties: {
              background: { type: Type.STRING },
              foreground: { type: Type.STRING },
              accent: { type: Type.STRING },
              surface: { type: Type.STRING },
            },
            required: ['background', 'foreground', 'accent'],
          },
          fontPair: { type: Type.STRING },
          headerLayout: { type: Type.STRING },
          heroEyebrow: { type: Type.STRING },
          customCss: { type: Type.STRING },
        },
        required: ['id', 'name', 'description', 'tokens', 'fontPair', 'headerLayout'],
      },
    },
  });

  const parsed = parseAiJson(response.text);
  const { themeManifest, files } = buildThemeFiles(parsed);
  return sendJson(res, 200, {
    theme: {
      ...themeManifest,
      status: 'installed',
      compatible: true,
    },
    files,
  });
}

async function handleAiGeneratePage(req, res) {
  const ai = getAiClient();
  if (!ai) {
    return sendJson(res, 503, {
      error: 'GEMINI_API_KEY is not configured on the server.',
    });
  }
  const body = await readJsonBody(req);
  const prompt = String(body.prompt || '').trim();
  const locale = resolveLocaleName(body.locale);
  const existingCollections = Array.isArray(body.existingCollections)
    ? body.existingCollections
    : [];
  if (!prompt) {
    return sendJson(res, 400, { error: 'Page description prompt is required.' });
  }

  const response = await ai.models.generateContent({
    model: FREE_GEMINI_MODEL,
    contents: `Create a complete static web page for: "${prompt}". Available collections: ${JSON.stringify(existingCollections)}. Language for page title, SEO description, and text content: ${locale}. Slug must be lowercase ASCII kebab-case (e.g. "services", "about-studio").`,
    config: {
      systemInstruction:
        'You are an editorial web architect building ContentV2 pages for Asan Studio. Produce cohesive, realistic page sections (richText paragraphs/headings, optional image prompts, optional collectionView linking to an existing collectionSlug if relevant).',
      responseMimeType: 'application/json',
      responseSchema: {
        type: Type.OBJECT,
        properties: {
          title: { type: Type.STRING },
          slug: { type: Type.STRING },
          seoDescription: { type: Type.STRING },
          published: { type: Type.BOOLEAN },
          sections: {
            type: Type.ARRAY,
            items: {
              type: Type.OBJECT,
              properties: {
                kind: { type: Type.STRING }, // 'heading' | 'paragraph' | 'image' | 'collectionView'
                heading: { type: Type.STRING },
                body: { type: Type.STRING },
                imagePrompt: { type: Type.STRING },
                imageAlt: { type: Type.STRING },
                collectionSlug: { type: Type.STRING },
              },
              required: ['kind'],
            },
          },
        },
        required: ['title', 'slug', 'seoDescription', 'sections'],
      },
    },
  });

  const parsed = parseAiJson(response.text);
  return sendJson(res, 200, {
    title: String(parsed.title || 'New Page').trim(),
    slug: slugify(parsed.slug || parsed.title, 'new-page'),
    seoDescription: String(parsed.seoDescription || '').trim(),
    published: parsed.published !== false,
    sections: Array.isArray(parsed.sections) ? parsed.sections : [],
  });
}

async function handleAiGenerateCollections(req, res) {
  const ai = getAiClient();
  if (!ai) {
    return sendJson(res, 503, {
      error: 'GEMINI_API_KEY is not configured on the server.',
    });
  }
  const body = await readJsonBody(req);
  const mode = body.mode === 'import' ? 'import' : 'create';
  const prompt = String(body.prompt || '').trim();
  const rawInput = String(body.rawInput || '').trim();
  const locale = resolveLocaleName(body.locale);

  if (!prompt && !rawInput) {
    return sendJson(res, 400, {
      error: 'Please enter a prompt or paste data to import.',
    });
  }

  const contents =
    mode === 'import'
      ? `Parse and structure the following raw content (JSON, CSV, Markdown, or free text) into one or more Asan Studio ContentV2 collections and items. User note: "${prompt}". Raw input:\n${rawInput.slice(0, 30000)}`
      : `Create one or more rich Asan Studio ContentV2 collections with sample items for: "${prompt}". Write copy in ${locale} with ASCII lowercase kebab-case slugs.`;

  const response = await ai.models.generateContent({
    model: FREE_GEMINI_MODEL,
    contents,
    config: {
      systemInstruction:
        'You are a CMS data architect for Asan Studio. Rules: kind="content" supports listLayout "grid" or "list" (NOT "masonry"). kind="gallery" supports listLayout "grid" or "masonry" (NOT "list"). Slugs must strictly match ^[a-z0-9]+(?:-[a-z0-9]+)*$. Generate helpful tags and realistic items (3 to 8 items per collection unless importing more).',
      responseMimeType: 'application/json',
      responseSchema: {
        type: Type.OBJECT,
        properties: {
          collections: {
            type: Type.ARRAY,
            items: {
              type: Type.OBJECT,
              properties: {
                name: { type: Type.STRING },
                slug: { type: Type.STRING },
                kind: { type: Type.STRING },
                listLayout: { type: Type.STRING },
                tags: { type: Type.ARRAY, items: { type: Type.STRING } },
                items: {
                  type: Type.ARRAY,
                  items: {
                    type: Type.OBJECT,
                    properties: {
                      title: { type: Type.STRING },
                      slug: { type: Type.STRING },
                      description: { type: Type.STRING },
                      body: { type: Type.STRING },
                      date: { type: Type.STRING },
                      tags: { type: Type.ARRAY, items: { type: Type.STRING } },
                      imagePrompt: { type: Type.STRING },
                      published: { type: Type.BOOLEAN },
                    },
                    required: ['title', 'slug'],
                  },
                },
              },
              required: ['name', 'slug', 'kind', 'listLayout', 'items'],
            },
          },
        },
        required: ['collections'],
      },
    },
  });

  const parsed = parseAiJson(response.text);
  const rawCollections = Array.isArray(parsed.collections) ? parsed.collections : [];
  const normalized = rawCollections.map((col, idx) => {
    const kind = col.kind === 'gallery' ? 'gallery' : 'content';
    let listLayout = String(col.listLayout || 'grid');
    if (kind === 'content' && listLayout === 'masonry') listLayout = 'grid';
    if (kind === 'gallery' && listLayout === 'list') listLayout = 'grid';
    if (!['grid', 'list', 'masonry'].includes(listLayout)) listLayout = 'grid';
    const colSlug = slugify(col.slug || col.name, `collection-${idx + 1}`);
    return {
      name: String(col.name || `Collection ${idx + 1}`).trim(),
      slug: colSlug,
      kind,
      listLayout,
      tags: Array.isArray(col.tags) ? col.tags.map(String) : [],
      items: (Array.isArray(col.items) ? col.items : []).map((it, itemIdx) => ({
        title: String(it.title || `Item ${itemIdx + 1}`).trim(),
        slug: slugify(it.slug || it.title, `item-${itemIdx + 1}`),
        description: String(it.description || '').trim(),
        body: String(it.body || '').trim(),
        date: String(it.date || new Date().toISOString().slice(0, 10)).trim(),
        tags: Array.isArray(it.tags) ? it.tags.map(String) : [],
        imagePrompt: it.imagePrompt ? String(it.imagePrompt).trim() : '',
        published: it.published !== false,
      })),
    };
  });

  return sendJson(res, 200, { collections: normalized });
}

function deriveUserScopedSlug(googleEmail, siteName, suffixPrefix = '') {
  const email = String(googleEmail || '').trim().toLowerCase();
  const localPart = email.split('@')[0] || 'user';
  const cleanUser = slugify(localPart, 'user').slice(0, 16);
  const emailHash = crypto.createHash('sha256').update(email).digest('hex').slice(0, 6);
  const cleanSite = slugify(siteName, 'site').slice(0, 24);
  const combined = [suffixPrefix, cleanUser, cleanSite, emailHash].filter(Boolean).join('-');
  return combined.slice(0, 60).replace(/^-+|-+$/g, '');
}

async function handleFallbackCloudflarePublish(req, res) {
  const token = (process.env.CLOUDFLARE_FALLBACK_API_TOKEN || '').trim();
  const accountId = (process.env.CLOUDFLARE_FALLBACK_ACCOUNT_ID || '').trim();
  if (!token || !accountId) {
    return sendJson(res, 501, {
      code: 'FALLBACK_NOT_CONFIGURED',
      error:
        'Server-side managed Cloudflare Pages publishing is not configured (CLOUDFLARE_FALLBACK_API_TOKEN / CLOUDFLARE_FALLBACK_ACCOUNT_ID missing). Please connect your own Cloudflare account or ask the server administrator to configure fallback tokens.',
    });
  }

  const body = await readJsonBody(req);
  const googleEmail = String(body.googleEmail || '').trim();
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(googleEmail)) {
    return sendJson(res, 400, { error: 'A valid Google email address is required.' });
  }
  const files = Array.isArray(body.files) ? body.files : [];
  if (files.length === 0) {
    return sendJson(res, 400, { error: 'No static build files supplied.' });
  }
  const projectName = deriveUserScopedSlug(googleEmail, body.siteName || 'site', 'asan');

  const cfFetch = async (urlPath, opts = {}) => {
    const resp = await fetch(`https://api.cloudflare.com/client/v4${urlPath}`, {
      ...opts,
      headers: {
        Authorization: `Bearer ${token}`,
        Accept: 'application/json',
        ...(opts.headers || {}),
      },
    });
    const json = await resp.json().catch(() => ({}));
    if (!resp.ok || json.success === false) {
      const detail =
        (Array.isArray(json.errors) && json.errors[0]?.message) ||
        `HTTP ${resp.status}`;
      const err = new Error(`Cloudflare API error: ${detail}`);
      err.statusCode = resp.status;
      throw err;
    }
    return json;
  };

  // Ensure project exists
  try {
    await cfFetch(`/accounts/${accountId}/pages/projects/${encodeURIComponent(projectName)}`);
  } catch (err) {
    if (err.statusCode !== 404) throw err;
    await cfFetch(`/accounts/${accountId}/pages/projects`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name: projectName, production_branch: 'main' }),
    });
  }

  // Get upload token
  const tokenRes = await cfFetch(
    `/accounts/${accountId}/pages/projects/${encodeURIComponent(projectName)}/upload-token`,
  );
  const uploadJwt = tokenRes.result?.jwt;
  if (!uploadJwt) {
    throw new Error('Cloudflare did not return an upload token.');
  }

  const manifest = {};
  const assetMap = new Map();
  for (const f of files) {
    const filePath = String(f.path || '').replace(/^\/+/, '');
    const hash = String(f.hash || '').trim();
    const contentBase64 = String(f.contentBase64 || '');
    const contentType = String(f.contentType || 'application/octet-stream');
    if (!filePath || !hash || filePath.includes('..')) continue;
    manifest[`/${filePath}`] = hash;
    assetMap.set(hash, { key: hash, value: contentBase64, metadata: { contentType }, base64: true });
  }

  const checkRes = await fetch('https://api.cloudflare.com/client/v4/pages/assets/check-missing', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${uploadJwt}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ hashes: Array.from(assetMap.keys()) }),
  }).then((r) => r.json());
  const missing = new Set(Array.isArray(checkRes.result) ? checkRes.result : []);

  const toUpload = [];
  for (const hash of missing) {
    const item = assetMap.get(hash);
    if (item) toUpload.push(item);
  }
  const batchSize = 24;
  for (let i = 0; i < toUpload.length; i += batchSize) {
    const chunk = toUpload.slice(i, i + batchSize);
    const upRes = await fetch('https://api.cloudflare.com/client/v4/pages/assets/upload', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${uploadJwt}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(chunk),
    });
    if (!upRes.ok) {
      throw new Error(`Cloudflare asset upload failed (HTTP ${upRes.status}).`);
    }
  }

  await fetch('https://api.cloudflare.com/client/v4/pages/assets/upsert-hashes', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${uploadJwt}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ hashes: Array.from(assetMap.keys()) }),
  });

  const form = new FormData();
  form.append('manifest', JSON.stringify(manifest));
  form.append('branch', body.environment === 'preview' ? 'studio-preview' : 'main');
  const deployRes = await fetch(
    `https://api.cloudflare.com/client/v4/accounts/${accountId}/pages/projects/${encodeURIComponent(projectName)}/deployments`,
    {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}` },
      body: form,
    },
  );
  const deployJson = await deployRes.json();
  if (!deployRes.ok || deployJson.success === false) {
    throw new Error(deployJson.errors?.[0]?.message || `Deployment failed (${deployRes.status})`);
  }
  const url = deployJson.result?.url || `https://${projectName}.pages.dev`;
  return sendJson(res, 200, {
    url,
    projectName,
    totalFiles: files.length,
    uploadedFiles: toUpload.length,
    verified: true,
    providerId: 'cloudflare-pages',
    message: `Published via Google account (${googleEmail}) to ${url}`,
  });
}

async function handleFallbackGitHubPublish(req, res) {
  const token = (process.env.GITHUB_FALLBACK_TOKEN || '').trim();
  if (!token) {
    return sendJson(res, 501, {
      code: 'FALLBACK_NOT_CONFIGURED',
      error:
        'Server-side managed GitHub Pages publishing is not configured (GITHUB_FALLBACK_TOKEN missing). Please connect your own GitHub token or ask the server administrator to configure GITHUB_FALLBACK_TOKEN.',
    });
  }

  const body = await readJsonBody(req);
  const googleEmail = String(body.googleEmail || '').trim();
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(googleEmail)) {
    return sendJson(res, 400, { error: 'A valid Google email address is required.' });
  }
  const files = Array.isArray(body.files) ? body.files : [];
  if (files.length === 0) {
    return sendJson(res, 400, { error: 'No static build files supplied.' });
  }
  const repoName = deriveUserScopedSlug(googleEmail, body.siteName || 'site', 'asan');
  const branch = String(body.branch || 'gh-pages').trim() || 'gh-pages';

  const ghFetch = async (urlPath, opts = {}) => {
    const resp = await fetch(`https://api.github.com${urlPath}`, {
      ...opts,
      headers: {
        Authorization: `Bearer ${token}`,
        Accept: 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        ...(opts.headers || {}),
      },
    });
    const text = await resp.text();
    const json = text ? JSON.parse(text) : {};
    if (!resp.ok) {
      const err = new Error(`GitHub API error (${resp.status}): ${json.message || resp.statusText}`);
      err.statusCode = resp.status;
      throw err;
    }
    return json;
  };

  const user = await ghFetch('/user');
  const owner = user.login;

  try {
    await ghFetch(`/repos/${owner}/${repoName}`);
  } catch (err) {
    if (err.statusCode !== 404) throw err;
    await ghFetch('/user/repos', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        name: repoName,
        private: false,
        auto_init: true,
        description: `Asan Studio static site for ${googleEmail}`,
      }),
    });
  }

  // Create blobs & commit tree on branch
  const treeItems = [];
  for (const f of files) {
    const filePath = String(f.path || '').replace(/^\/+/, '');
    if (!filePath || filePath.includes('..')) continue;
    let contentBase64 = String(f.contentBase64 || '');
    // Rewrite root-relative links for project subpath /<repoName> on html/css
    if (filePath.endsWith('.html') || filePath.endsWith('.css')) {
      const rawText = Buffer.from(contentBase64, 'base64').toString('utf8');
      const rewritten = rawText.replace(/(href|src|action)="\/(?!\/)/g, `$1="/${repoName}/`);
      contentBase64 = Buffer.from(rewritten, 'utf8').toString('base64');
    }
    const blob = await ghFetch(`/repos/${owner}/${repoName}/git/blobs`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ content: contentBase64, encoding: 'base64' }),
    });
    treeItems.push({ path: filePath, mode: '100644', type: 'blob', sha: blob.sha });
  }
  const nojekyllBlob = await ghFetch(`/repos/${owner}/${repoName}/git/blobs`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ content: '', encoding: 'utf-8' }),
  });
  treeItems.push({ path: '.nojekyll', mode: '100644', type: 'blob', sha: nojekyllBlob.sha });

  let parentSha = null;
  try {
    const ref = await ghFetch(`/repos/${owner}/${repoName}/git/ref/heads/${encodeURIComponent(branch)}`);
    parentSha = ref.object?.sha || null;
  } catch {
    parentSha = null;
  }

  const tree = await ghFetch(`/repos/${owner}/${repoName}/git/trees`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ tree: treeItems }),
  });
  const commit = await ghFetch(`/repos/${owner}/${repoName}/git/commits`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      message: `Deploy Asan Studio site (${googleEmail})`,
      tree: tree.sha,
      ...(parentSha ? { parents: [parentSha] } : {}),
    }),
  });
  if (parentSha) {
    await ghFetch(`/repos/${owner}/${repoName}/git/refs/heads/${encodeURIComponent(branch)}`, {
      method: 'PATCH',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ sha: commit.sha, force: true }),
    });
  } else {
    await ghFetch(`/repos/${owner}/${repoName}/git/refs`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ ref: `refs/heads/${branch}`, sha: commit.sha }),
    });
  }

  try {
    await ghFetch(`/repos/${owner}/${repoName}/pages`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ source: { branch, path: '/' } }),
    });
  } catch {
    // Pages may already be enabled
  }

  const url = `https://${owner.toLowerCase()}.github.io/${repoName}/`;
  return sendJson(res, 200, {
    url,
    projectName: repoName,
    totalFiles: files.length,
    uploadedFiles: treeItems.length,
    verified: true,
    providerId: 'github-pages',
    message: `Published via Google account (${googleEmail}) to ${url}`,
  });
}

function proxyToGo(req, res, goPort) {
  const headers = { ...req.headers };
  if (!headers['x-forwarded-host'] && headers.host) {
    headers['x-forwarded-host'] = headers.host;
  }
  const proxyReq = http.request(
    {
      hostname: '127.0.0.1',
      port: Number(goPort),
      path: req.url,
      method: req.method,
      headers,
    },
    (proxyRes) => {
      res.writeHead(proxyRes.statusCode || 502, proxyRes.headers);
      proxyRes.pipe(res, { end: true });
    },
  );
  proxyReq.on('error', (err) => {
    if (!res.headersSent) {
      sendJson(res, 502, { error: `Upstream Go relay unavailable: ${err.message}` });
    } else {
      res.end();
    }
  });
  req.pipe(proxyReq, { end: true });
}

export function createAiGatewayHandler({ goPort }) {
  return async (req, res) => {
    const pathname = new URL(req.url || '/', 'http://127.0.0.1').pathname;
    const isNodeRoute =
      pathname.startsWith('/api/ai/') || pathname.startsWith('/api/fallback-publish/');

    if (!isNodeRoute) {
      return proxyToGo(req, res, goPort);
    }

    if (!isOriginAllowed(req)) {
      return sendJson(res, 403, { error: 'Request origin is not allowed.' });
    }

    try {
      if (req.method === 'GET' && pathname === '/api/ai/status') {
        return sendJson(res, 200, {
          available: Boolean((process.env.GEMINI_API_KEY || '').trim()),
          model: FREE_GEMINI_MODEL,
          fallbackPublish: {
            cloudflare: Boolean(
              (process.env.CLOUDFLARE_FALLBACK_API_TOKEN || '').trim() &&
                (process.env.CLOUDFLARE_FALLBACK_ACCOUNT_ID || '').trim(),
            ),
            github: Boolean((process.env.GITHUB_FALLBACK_TOKEN || '').trim()),
          },
        });
      }
      if (req.method === 'POST' && pathname === '/api/ai/chat') {
        return await handleAiChat(req, res);
      }
      if (req.method === 'POST' && pathname === '/api/ai/generate-image') {
        return await handleAiGenerateImage(req, res);
      }
      if (req.method === 'POST' && pathname === '/api/ai/generate-theme') {
        return await handleAiGenerateTheme(req, res);
      }
      if (req.method === 'POST' && pathname === '/api/ai/generate-page') {
        return await handleAiGeneratePage(req, res);
      }
      if (req.method === 'POST' && pathname === '/api/ai/generate-collections') {
        return await handleAiGenerateCollections(req, res);
      }
      if (req.method === 'POST' && pathname === '/api/fallback-publish/cloudflare') {
        return await handleFallbackCloudflarePublish(req, res);
      }
      if (req.method === 'POST' && pathname === '/api/fallback-publish/github') {
        return await handleFallbackGitHubPublish(req, res);
      }
      return sendJson(res, 404, { error: 'Requested API route not found.' });
    } catch (err) {
      const status = err?.statusCode || 500;
      return sendJson(res, status, { error: formatAiError(err) });
    }
  };
}

export function createAiGatewayServer({ goPort }) {
  return http.createServer(createAiGatewayHandler({ goPort }));
}
