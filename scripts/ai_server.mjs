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

function getGeminiApiKey() {
  return (
    process.env.GEMINI_API_KEY ||
    process.env.GOOGLE_API_KEY ||
    process.env.API_KEY ||
    ''
  ).trim();
}

function getAiClient() {
  const apiKey = getGeminiApiKey();
  if (!apiKey) return null;
  return new GoogleGenAI({
    apiKey,
    httpOptions: { headers: { 'User-Agent': 'aistudio-build' } },
  });
}

function sendMissingGeminiKey(res) {
  return sendJson(res, 422, {
    code: 'GEMINI_KEY_MISSING',
    error:
      'GEMINI_API_KEY is not configured on the server. Add GEMINI_API_KEY in Settings > Secrets and restart the server.',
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

const ASAN_STUDIO_STANDARD_SPEC = `
Asan Studio Strict Architecture & Data Standards (NEVER violate or invent unsupported features):
1. Pages (PageV2):
   - Top-level navigation pages have: title, ASCII lowercase kebab-case slug (^[a-z0-9]+(?:-[a-z0-9]+)*$), published (boolean), seoDescription (meta description), and blocks[].
   - Allowed PageBlockV2 types ONLY:
     a) richText: formatted prose with H2–H4 headings, small/normal/large paragraph sizes, start/center/end alignment, bold/italic spans, and inline image/gallery embeds.
     b) image: single local image (/media/<uuid>.<ext>) with align ("start"|"center"|"end"), size ("small"|"medium"|"large"), alt, and title/caption.
     c) gallery: multiple local images with layout ("grid"|"list"|"masonry").
     d) collectionView: embeds items from an existing CollectionV2 (all items or 1 item; view "grid"|"list"|"masonry", sort "manual"|"newest"|"title", limit 1..100).
   - NEVER invent unsupported block types (no HTML forms, iframes, embeds, videos, sliders, pricing tables, or external scripts) and NEVER invent external URLs like unsplash.com; media is stored offline under /media/.
2. Collections (CollectionV2):
   - kind="content" supports listLayout "grid" or "list" ONLY (NOT "masonry"). Ideal for blog posts, projects, case studies; includes cover image, auto/manual excerpt, and custom fields (text, rich text, gallery, category tags, link).
   - kind="gallery" supports listLayout "grid" or "masonry" ONLY (NOT "list"). Ideal for artwork/photo series.
   - All collection and item slugs MUST strictly match ^[a-z0-9]+(?:-[a-z0-9]+)*$.
3. Themes (Theme Contract v1):
   - Offline Hugo theme bundle with theme.json (studioContractVersion: "1", tokens.background/foreground/accent), hugo.json (baseURL: "/", disableKinds), and Hugo partials consuming resources.Get "studio.json". All CSS must be inline/local with no external CDN assets.
4. Publishing & Accounts:
   - Offline Hugo WASM/native preview & static .zip export require zero internet.
   - GitHub connection uses the user's GitHub username (never instruct non-technical users to generate Personal Access Tokens). Google email sign-in is only required when using AI or quick server publishing.
`.trim();

const ASAN_STUDIO_GUIDE_SUMMARY = `
Asan Studio User Workflow Guide:
- Welcome & Themes: Set Site Name, Email, UI Language, and pick a bundled, community (lazy-loaded), GitHub-imported (public repo), .zip-imported, or AI-generated Theme Contract v1 theme.
- Pages & Blocks: Create/edit pages under Pages, add Rich Text / Image / Gallery / Collection View blocks, configure URL slug & SEO description.
- Collections & Items: Create Content (grid/list) or Gallery (grid/masonry) collections, define tags/fields, add items manually or bulk-import via AI.
- Offline Preview & Export: Preview runs 100% offline via embedded Hugo; download static .zip or full backup .zip anytime.
- Publishing: Quick Google publish (Cloudflare Pages / GitHub Pages), or connect Cloudflare Pages, GitHub Pages (via username), ArvanCloud S3, or FTP/FTPS.
`.trim();

const FIELD_SKILL_GUIDANCE = {
  siteName:
    'Skill: Site Brand Namer. Craft a memorable, concise website name (1–4 words) aligned with Asan Studio SiteConfig. Put ONLY the final clean site name in "suggestedText" (no quotes or explanation).',
  siteTagline:
    'Skill: Site Tagline Writer. Craft a crisp, welcoming subtitle (under 12 words) aligned with Asan Studio SiteConfig. Put ONLY the tagline in "suggestedText".',
  pageTitle:
    'Skill: Navigation & Page Titler. Suggest a clear, scannable PageV2 navigation title (1–5 words). Put ONLY the page title in "suggestedText".',
  seoDescription:
    'Skill: SEO Meta Description Specialist. Write a compelling plain-text PageV2 meta summary (110–160 characters) for search engines and link previews. Put ONLY the clean summary in "suggestedText".',
  richText:
    'Skill: PageV2 RichText Copywriter. Write well-paced multi-paragraph editorial prose ready to insert directly into an Asan Studio RichText block. Use plain clean paragraphs separated by blank lines with NO Markdown tokens (#, **, ```) and NO raw HTML. If the user asks for visual artwork, set a detailed offline SVG illustration prompt in "imagePrompt".',
  imageAlt:
    'Skill: Accessibility Alt Text Specialist. Write concise, descriptive alternative text (5–15 words) clearly describing the visual scene for screen readers and static HTML. Put ONLY the alt text in "suggestedText".',
  imageCaption:
    'Skill: Editorial Caption Writer. Write a brief, fitting caption/title (3–12 words) for an Asan Studio media image. Put ONLY the caption in "suggestedText".',
  imageBlock:
    'Skill: Offline Media Art Director. Plan cohesive artwork for an Asan Studio PageV2 ImageBlock stored under /media/. Put a detailed offline editorial SVG artwork description in "imagePrompt" (and suggested alt text in "suggestedText" if helpful). Never cite external stock photo URLs.',
  coverImage:
    'Skill: Collection Cover Art Director. Plan a focal cover artwork for an Asan Studio CollectionItemV2 stored under /media/. Put a detailed offline SVG illustration description in "imagePrompt".',
  galleryBlock:
    'Skill: Gallery Art Director. Curate consistent visual style and subjects for an Asan Studio Gallery image stored under /media/. Put a detailed offline SVG artwork description in "imagePrompt".',
  collectionName:
    'Skill: Collection Architect. Suggest a clear, concise plural CollectionV2 name (1–3 words) and note whether kind="content" (grid/list) or kind="gallery" (grid/masonry) fits best. Put ONLY the clean collection name in "suggestedText".',
  itemTitle:
    'Skill: Collection Item Titler. Suggest a crisp headline (2–8 words) for an item in a CollectionV2. Put ONLY the clean title in "suggestedText".',
  itemExcerpt:
    'Skill: Collection Excerpt Writer. Write a 1–2 sentence preview summary for listing cards (plain text, ~100–160 characters). Put ONLY the clean excerpt in "suggestedText".',
  linkLabel:
    'Skill: Action Link Copywriter. Suggest a clear, inviting CTA button/link label (2–4 words). Put ONLY the label text in "suggestedText".',
  plainField:
    'Skill: Concise Field Copywriter. Provide a clean, plain-text value tailored to the field label with no Markdown or extra quotes. Put ONLY the value in "suggestedText".',
};

const WORKFLOW_SKILL_GUIDANCE = {
  themeBuilder: `
Role: Asan Studio Theme Architect (Theme Contract v1).
- Guide the user conversationally to design an offline Hugo theme compatible with Asan Studio Theme Contract v1.
- Respect Theme Contract v1 strictly: background/foreground/accent 6-digit hex palette with strong WCAG contrast, fontPair ("serif" | "sans" | "mono"), headerLayout ("classic" | "centered" | "stacked"), optional heroEyebrow, inline CSS only (zero external fonts/CDNs/@import), and Asan Studio Hugo data consumption (resources.Get "studio.json").
- In "reply", give helpful design recommendations (colors, typography mood, header style) tailored to the user's industry/goal and invite tweaks OR building now.
- Whenever the conversation contains a clear theme direction (even on the first message!), populate "suggestedPrompt" with a concise, complete self-contained prompt capturing all agreed visual tokens, fonts, and layout choices, and set "readyToBuild": true.
`.trim(),
  pageBuilder: `
Role: Asan Studio Page Architect (PageV2).
- Guide the user conversationally to structure a complete Asan Studio PageV2 page.
- Respect PageV2 strictly: ONLY supported PageBlockV2 types are richText, image (/media/ SVG/PNG), gallery (grid/list/masonry), and collectionView (referencing ONLY existing collections from siteContext). Never propose HTML forms, iframes, embeds, sliders, or external URLs.
- In "reply", propose the section outline, SEO focus, and how existing collections/visuals fit in.
- Whenever the conversation has enough clarity to build the page, populate "suggestedPrompt" with a complete actionable specification for /api/ai/generate-page and set "readyToBuild": true.
`.trim(),
  collectionBuilder: `
Role: Asan Studio Collection Architect (CollectionV2).
- Guide the user conversationally to design or structure one or more CollectionV2 collections and items.
- Respect CollectionV2 strictly: kind="content" supports listLayout "grid" or "list" ONLY (never "masonry"); kind="gallery" supports listLayout "grid" or "masonry" ONLY (never "list"); all slugs MUST be ASCII lowercase kebab-case; tags & custom fields follow Asan Studio schema.
- In "reply", recommend collection kind, layout, tags, and sample item structure (or confirm how raw pasted CSV/JSON/text will map cleanly).
- Whenever the user has described the topic or data, populate "suggestedPrompt" with the complete structured specification and set "readyToBuild": true.
`.trim(),
};

async function handleAiChat(req, res) {
  const ai = getAiClient();
  if (!ai) {
    return sendMissingGeminiKey(res);
  }
  const body = await readJsonBody(req);
  const messages = Array.isArray(body.messages) ? body.messages : [];
  const fieldContext = body.fieldContext || null;
  const workflowContext = body.workflowContext || null;
  const helpContext = body.helpContext || null;
  const siteContext = body.siteContext || null;
  const locale = String(body.locale || 'en').trim().toLowerCase();
  const userEmail = String(body.userEmail || req.headers['x-studio-user'] || '').trim();

  const historyLines = messages
    .slice(-14)
    .map((m) => `${m.role === 'assistant' ? 'Assistant' : 'User'}: ${String(m.content || '')}`)
    .join('\n');

  const isFieldMode = Boolean(fieldContext);
  const workflowSkill = String(workflowContext?.skill || '').trim();
  const workflowGuidance = WORKFLOW_SKILL_GUIDANCE[workflowSkill] || '';
  const fieldSkillKey = String(fieldContext?.fieldSkill || '').trim();
  const fieldGuidance =
    FIELD_SKILL_GUIDANCE[fieldSkillKey] ||
    'Follow the exact Asan Studio rules for this fieldKind ("text" | "richText" | "image" | "gallery"). Output clean ready-to-apply prose without markdown syntax or conversational wrapping in "suggestedText", and detailed offline vector prompt in "imagePrompt" when artwork is requested.';

  const helpGuideText = helpContext?.guideContext
    ? String(helpContext.guideContext).slice(0, 6000)
    : ASAN_STUDIO_GUIDE_SUMMARY;

  const systemInstruction = [
    'You are a specialized AI assistant built inside Asan Studio (an offline-first Hugo static site builder & CMS).',
    'STRICTLY adhere to Asan Studio standards and never suggest unsupported plugins, raw HTML injection, external CDNs, unsupported layouts, or GitHub Personal Access Tokens.',
    ASAN_STUDIO_STANDARD_SPEC,
    ASAN_STUDIO_GUIDE_SUMMARY,
    localeInstruction(locale),
    userEmail ? `Signed-in user: ${userEmail}.` : '',
    siteContext ? `Current site context: ${JSON.stringify(siteContext)}` : '',
    workflowGuidance
      ? `${workflowGuidance}\nWorkflow Context: ${JSON.stringify(workflowContext)}`
      : fieldContext
        ? `Target CMS Field Context: ${JSON.stringify(fieldContext)}\n${fieldGuidance}`
        : helpContext
          ? `The user opened Help for: ${JSON.stringify({ topic: helpContext.topic, route: helpContext.route, description: helpContext.description })}.\nComplete Studio Guide Reference:\n${helpGuideText}\nAnswer accurately using the guide and Asan Studio rules, returning practical numbered steps in "steps" when helpful.`
          : 'Answer concisely and accurately according to Asan Studio standards.',
  ]
    .filter(Boolean)
    .join('\n\n');

  const responseSchema = workflowGuidance
    ? {
        type: Type.OBJECT,
        properties: {
          reply: { type: Type.STRING },
          suggestedPrompt: { type: Type.STRING },
          readyToBuild: { type: Type.BOOLEAN },
        },
        required: ['reply'],
      }
    : isFieldMode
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
        };

  const response = await ai.models.generateContent({
    model: FREE_GEMINI_MODEL,
    contents: historyLines || 'Hello! How can I help with my website?',
    config: {
      systemInstruction,
      responseMimeType: 'application/json',
      responseSchema,
    },
  });

  const parsed = parseAiJson(response.text);
  return sendJson(res, 200, {
    reply: String(parsed.reply || ''),
    suggestedText: parsed.suggestedText ? String(parsed.suggestedText) : null,
    imagePrompt: parsed.imagePrompt ? String(parsed.imagePrompt) : null,
    suggestedPrompt: parsed.suggestedPrompt ? String(parsed.suggestedPrompt) : null,
    readyToBuild: typeof parsed.readyToBuild === 'boolean' ? parsed.readyToBuild : null,
    steps: Array.isArray(parsed.steps) ? parsed.steps.map(String) : [],
  });
}

async function handleAiGenerateImage(req, res) {
  const ai = getAiClient();
  if (!ai) {
    return sendMissingGeminiKey(res);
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
    contents: `Create a rich, layered, high-craft SVG artwork (viewBox="0 0 800 600", width="800", height="600") for: "${prompt}". Visual style: ${style}. Use refined harmonious gradients (<defs><linearGradient>...), geometric/organic vector shapes, crisp composition, depth, shadows, and ZERO external image or font URLs (Asan Studio renders 100% offline). Also return concise alt text and a short title in ${locale}.`,
    config: {
      systemInstruction:
        'You are an editorial illustrator and SVG designer for Asan Studio (an offline-first CMS where assets live locally in /media/). Return ONLY valid JSON matching the schema. The svg field must be a self-contained <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 800 600" width="800" height="600">...</svg> with rich artwork and NO <script> tags, <foreignObject>, or external URLs.',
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
    return sendJson(res, 500, {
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

function formatConversationTranscript(chatHistory) {
  if (!Array.isArray(chatHistory) || chatHistory.length === 0) return '';
  return chatHistory
    .slice(-12)
    .map((m) => `${m.role === 'assistant' ? 'Assistant' : 'User'}: ${String(m.content || '')}`)
    .join('\n');
}

async function handleAiGenerateTheme(req, res) {
  const ai = getAiClient();
  if (!ai) {
    return sendMissingGeminiKey(res);
  }
  const body = await readJsonBody(req);
  const prompt = String(body.prompt || '').trim();
  const transcript = formatConversationTranscript(body.chatHistory);
  const locale = resolveLocaleName(body.locale);
  if (!prompt && !transcript) {
    return sendJson(res, 400, { error: 'Theme prompt is required.' });
  }

  const response = await ai.models.generateContent({
    model: FREE_GEMINI_MODEL,
    contents: [
      prompt ? `Primary design brief: "${prompt}"` : '',
      transcript ? `Conversation context:\n${transcript}` : '',
      `Design a new Asan Studio Theme Contract v1 website theme fulfilling the brief and conversation above. Provide valid 6-digit hex colors with accessible foreground/background contrast, a kebab-case slug id (lowercase a-z, digits, hyphens), display name, short description (${locale}), fontPair ("serif" | "sans" | "mono"), headerLayout ("classic" | "centered" | "stacked"), optional customCss rules (only standard offline CSS — never use @import url(...) or external assets), and an optional short heroEyebrow.`,
    ]
      .filter(Boolean)
      .join('\n\n'),
    config: {
      systemInstruction:
        `You are a senior web theme designer creating Asan Studio Theme Contract v1 themes.\n${ASAN_STUDIO_STANDARD_SPEC}\nAlways ensure strong WCAG contrast between background and foreground hex colors, valid CSS tokens, and 100% offline compatibility.`,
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
    return sendMissingGeminiKey(res);
  }
  const body = await readJsonBody(req);
  const prompt = String(body.prompt || '').trim();
  const transcript = formatConversationTranscript(body.chatHistory);
  const locale = resolveLocaleName(body.locale);
  const existingCollections = Array.isArray(body.existingCollections)
    ? body.existingCollections
    : [];
  if (!prompt && !transcript) {
    return sendJson(res, 400, { error: 'Page description prompt is required.' });
  }

  const response = await ai.models.generateContent({
    model: FREE_GEMINI_MODEL,
    contents: [
      prompt ? `Page brief: "${prompt}"` : '',
      transcript ? `Conversation context:\n${transcript}` : '',
      `Create a complete static web page strictly following Asan Studio PageV2 standards. Available collections: ${JSON.stringify(existingCollections)}. Language for page title, SEO description, and text content: ${locale}. Slug must be lowercase ASCII kebab-case (e.g. "services", "about-studio"). Allowed section kinds ONLY: "heading", "paragraph", "image", "collectionView" (and collectionView may only reference an existing slug from Available collections).`,
    ]
      .filter(Boolean)
      .join('\n\n'),
    config: {
      systemInstruction:
        `You are an editorial web architect building ContentV2 pages strictly compliant with Asan Studio.\n${ASAN_STUDIO_STANDARD_SPEC}\nOnly emit sections with kind in {"heading", "paragraph", "image", "collectionView"}. Never output raw HTML or Markdown syntax in heading/body text.`,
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
  const validCollectionSlugs = new Set(
    existingCollections
      .map((c) => String(c?.slug || '').trim())
      .filter(Boolean),
  );
  const allowedKinds = new Set(['heading', 'paragraph', 'image', 'collectionView']);
  const sections = (Array.isArray(parsed.sections) ? parsed.sections : [])
    .filter((s) => s && allowedKinds.has(String(s.kind || '')))
    .filter((s) => {
      if (s.kind !== 'collectionView') return true;
      const slug = String(s.collectionSlug || '').trim();
      return slug.length > 0 && (validCollectionSlugs.size === 0 || validCollectionSlugs.has(slug));
    });

  return sendJson(res, 200, {
    title: String(parsed.title || 'New Page').trim(),
    slug: slugify(parsed.slug || parsed.title, 'new-page'),
    seoDescription: String(parsed.seoDescription || '').trim(),
    published: parsed.published !== false,
    sections,
  });
}

async function handleAiGenerateCollections(req, res) {
  const ai = getAiClient();
  if (!ai) {
    return sendMissingGeminiKey(res);
  }
  const body = await readJsonBody(req);
  const mode = body.mode === 'import' ? 'import' : 'create';
  const prompt = String(body.prompt || '').trim();
  const transcript = formatConversationTranscript(body.chatHistory);
  const rawInput = String(body.rawInput || '').trim();
  const locale = resolveLocaleName(body.locale);

  if (!prompt && !rawInput && !transcript) {
    return sendJson(res, 400, {
      error: 'Please enter a prompt or paste data to import.',
    });
  }

  const contents =
    mode === 'import'
      ? `Parse and structure the following raw content (JSON, CSV, Markdown, or free text) into one or more Asan Studio ContentV2 collections and items. User note: "${prompt}". ${transcript ? `Conversation:\n${transcript}\n` : ''}Raw input:\n${rawInput.slice(0, 30000)}`
      : `Create one or more rich Asan Studio ContentV2 collections with sample items for: "${prompt}". ${transcript ? `\nConversation context:\n${transcript}\n` : ''}Write copy in ${locale} with ASCII lowercase kebab-case slugs.`;

  const response = await ai.models.generateContent({
    model: FREE_GEMINI_MODEL,
    contents,
    config: {
      systemInstruction:
        `You are a CMS data architect strictly compliant with Asan Studio CollectionV2 standards.\n${ASAN_STUDIO_STANDARD_SPEC}\nRules: kind="content" supports listLayout "grid" or "list" ONLY (NOT "masonry"). kind="gallery" supports listLayout "grid" or "masonry" ONLY (NOT "list"). Slugs MUST strictly match ^[a-z0-9]+(?:-[a-z0-9]+)*$. Generate helpful tags and realistic items (3 to 8 items per collection unless importing more).`,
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

async function deployFilesToGitHubWithServerToken({
  token,
  identityLabel,
  repoName,
  branch,
  files,
  enablePages,
  rewriteRootLinks,
  description,
  commitMessage,
}) {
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
        description,
      }),
    });
  }

  const treeItems = [];
  for (const f of files) {
    const filePath = String(f.path || '').replace(/^\/+/, '');
    if (!filePath || filePath.includes('..')) continue;
    let contentBase64 = String(f.contentBase64 || '');
    if (rewriteRootLinks && (filePath.endsWith('.html') || filePath.endsWith('.css'))) {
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
  if (enablePages) {
    const nojekyllBlob = await ghFetch(`/repos/${owner}/${repoName}/git/blobs`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ content: '', encoding: 'utf-8' }),
    });
    treeItems.push({ path: '.nojekyll', mode: '100644', type: 'blob', sha: nojekyllBlob.sha });
  }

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
      message: commitMessage,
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

  if (enablePages) {
    try {
      await ghFetch(`/repos/${owner}/${repoName}/pages`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ source: { branch, path: '/' } }),
      });
    } catch {
      // Pages may already be enabled
    }
  }

  const url = enablePages
    ? `https://${owner.toLowerCase()}.github.io/${repoName}/`
    : `https://github.com/${owner}/${repoName}`;
  return {
    url,
    projectName: repoName,
    totalFiles: files.length,
    uploadedFiles: treeItems.length,
    verified: true,
    providerId: 'github-pages',
    message: enablePages
      ? `Published (${identityLabel}) to ${url}`
      : `Backed up (${identityLabel}) to ${url}`,
  };
}

async function handleFallbackGitHubPublish(req, res) {
  const token = (process.env.GITHUB_FALLBACK_TOKEN || '').trim();
  if (!token) {
    return sendJson(res, 501, {
      code: 'FALLBACK_NOT_CONFIGURED',
      error:
        'Automatic GitHub publishing is unavailable right now. You can export the static ZIP package anytime.',
    });
  }

  const body = await readJsonBody(req);
  const googleEmail = String(body.googleEmail || '').trim();
  const githubUsername = String(body.githubUsername || '').trim().replace(/^@+/, '');
  const hasEmail = /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(googleEmail);
  const hasUsername = /^[A-Za-z0-9](?:[A-Za-z0-9]|-(?=[A-Za-z0-9])){0,38}$/.test(githubUsername);
  if (!hasEmail && !hasUsername) {
    return sendJson(res, 400, { error: 'Please enter a GitHub username or sign in with Google first.' });
  }
  const files = Array.isArray(body.files) ? body.files : [];
  if (files.length === 0) {
    return sendJson(res, 400, { error: 'No static build files supplied.' });
  }
  const identity = hasUsername ? githubUsername : googleEmail;
  const customRepoRaw = String(body.repoName || '').trim();
  const customRepoPart = customRepoRaw.includes('/') ? customRepoRaw.split('/').pop() : customRepoRaw;
  const customRepo = customRepoPart.toLowerCase().replace(/[^a-z0-9._-]+/g, '-').replace(/^-+|-+$/g, '');
  const repoName = customRepo || deriveUserScopedSlug(identity, body.siteName || 'site', 'asan');
  const branch = String(body.branch || 'gh-pages').trim() || 'gh-pages';

  const result = await deployFilesToGitHubWithServerToken({
    token,
    identityLabel: hasUsername ? `@${githubUsername}` : googleEmail,
    repoName,
    branch,
    files,
    enablePages: true,
    rewriteRootLinks: true,
    description: `Asan Studio static site for ${identity}`,
    commitMessage: `Deploy Asan Studio site (${identity})`,
  });
  return sendJson(res, 200, result);
}

async function handleFallbackGitHubBackup(req, res) {
  const token = (process.env.GITHUB_FALLBACK_TOKEN || '').trim();
  if (!token) {
    return sendJson(res, 501, {
      code: 'FALLBACK_NOT_CONFIGURED',
      error:
        'Automatic GitHub backup is unavailable right now. You can download your theme source and site backup ZIP directly.',
    });
  }

  const body = await readJsonBody(req);
  const googleEmail = String(body.googleEmail || '').trim();
  const githubUsername = String(body.githubUsername || '').trim().replace(/^@+/, '');
  const hasEmail = /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(googleEmail);
  const hasUsername = /^[A-Za-z0-9](?:[A-Za-z0-9]|-(?=[A-Za-z0-9])){0,38}$/.test(githubUsername);
  if (!hasEmail && !hasUsername) {
    return sendJson(res, 400, { error: 'Please enter a GitHub username or sign in with Google first.' });
  }
  const files = Array.isArray(body.files) ? body.files : [];
  if (files.length === 0) {
    return sendJson(res, 400, { error: 'No backup files supplied.' });
  }
  const identity = hasUsername ? githubUsername : googleEmail;
  const customRepoRaw = String(body.repoName || '').trim();
  const customRepoPart = customRepoRaw.includes('/') ? customRepoRaw.split('/').pop() : customRepoRaw;
  const customRepo = customRepoPart.toLowerCase().replace(/[^a-z0-9._-]+/g, '-').replace(/^-+|-+$/g, '');
  const repoName = customRepo || deriveUserScopedSlug(identity, `${body.siteName || 'site'}-backup`, 'asan');
  const branch = String(body.branch || 'main').trim() || 'main';

  const result = await deployFilesToGitHubWithServerToken({
    token,
    identityLabel: hasUsername ? `@${githubUsername}` : googleEmail,
    repoName,
    branch,
    files,
    enablePages: false,
    rewriteRootLinks: false,
    description: `Asan Studio site, theme source & backup for ${identity}`,
    commitMessage: `Back up Asan Studio theme & content (${identity})`,
  });
  return sendJson(res, 200, result);
}

const githubOAuthStates = new Map();
const githubOAuthSessions = new Map();

function pruneExpiringMap(map, maxSize = 200) {
  const now = Date.now();
  for (const [k, v] of map.entries()) {
    if (!v || v.expiresAt <= now) {
      map.delete(k);
    }
  }
  while (map.size > maxSize) {
    const oldestKey = map.keys().next().value;
    if (oldestKey === undefined) break;
    map.delete(oldestKey);
  }
}

function escapeHtmlText(value) {
  return String(value || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function getGitHubOAuthConfig() {
  const clientId = (process.env.GITHUB_OAUTH_CLIENT_ID || '').trim();
  const clientSecret = (process.env.GITHUB_OAUTH_CLIENT_SECRET || '').trim();
  return {
    clientId,
    clientSecret,
    configured: Boolean(clientId && clientSecret),
  };
}

function getGitHubOAuthCallbackUrl(req) {
  const explicit = (process.env.GITHUB_OAUTH_REDIRECT_URI || '').trim();
  if (explicit) return explicit;
  const appUrl = (process.env.APP_URL || '').trim().replace(/\/+$/, '');
  if (appUrl) return `${appUrl}/api/github-oauth/callback`;
  const originHeader = String(req.headers.origin || '').trim().replace(/\/+$/, '');
  if (originHeader) return `${originHeader}/api/github-oauth/callback`;
  const fwdHost = String(req.headers['x-forwarded-host'] || '')
    .split(',')[0]
    .trim();
  const host = fwdHost || String(req.headers.host || '127.0.0.1:3000').trim();
  const proto = String(req.headers['x-forwarded-proto'] || '').split(',')[0].trim() || (host.startsWith('127.0.0.1') || host.startsWith('localhost') ? 'http' : 'https');
  return `${proto}://${host}/api/github-oauth/callback`;
}

function renderGitHubOAuthCallbackHtml({
  ok,
  title,
  message,
  payload,
  appCallbackUrl = '',
  isMobile = false,
}) {
  const safePayloadJson = JSON.stringify(payload || {}).replace(/</g, '\\u003c');
  const safeDeepLinkJson = JSON.stringify(String(appCallbackUrl || '')).replace(/</g, '\\u003c');
  const hasDeepLink = Boolean(appCallbackUrl);
  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${escapeHtmlText(title)}</title>
  <style>
    body { font-family: system-ui, -apple-system, sans-serif; padding: 1.5rem; max-width: 480px; margin: 2rem auto; color: #1f2328; background: #f6f8fa; line-height: 1.5; }
    .card { background: #fff; border: 1px solid #d0d7de; border-radius: 14px; padding: 1.5rem; box-shadow: 0 4px 16px rgba(31,35,40,0.06); }
    h1 { font-size: 1.125rem; margin: 0 0 0.5rem; color: ${ok ? '#1a7f37' : '#cf222e'}; }
    p { margin: 0; font-size: 0.95rem; color: #57606a; }
    .actions { margin-top: 1rem; display: flex; flex-direction: column; gap: 0.65rem; }
    .btn { display: inline-flex; align-items: center; justify-content: center; padding: 0.65rem 1rem; border-radius: 999px; font-size: 0.9rem; font-weight: 600; text-decoration: none; cursor: pointer; border: 1px solid #d0d7de; background: #1f2328; color: #fff; }
    .btn-secondary { background: #f6f8fa; color: #1f2328; }
    .code-box { margin-top: 0.85rem; padding: 0.6rem 0.75rem; background: #f6f8fa; border: 1px solid #d0d7de; border-radius: 8px; font-family: ui-monospace, SFMono-Regular, monospace; font-size: 0.78rem; word-break: break-all; color: #1f2328; }
  </style>
</head>
<body>
  <div class="card">
    <h1>${escapeHtmlText(title)}</h1>
    <p>${escapeHtmlText(message)}</p>${
      hasDeepLink
        ? `
    <div class="actions" id="mobile-return" style="display:${isMobile ? 'flex' : 'none'}">
      <a class="btn" href="${escapeHtmlText(appCallbackUrl)}">Return to Asan Studio</a>
      <button class="btn btn-secondary" type="button" id="copy-link-btn">Copy Callback Link</button>
      <div class="code-box" id="callback-link-box">${escapeHtmlText(appCallbackUrl)}</div>
    </div>`
        : ''
    }
  </div>
  <script>
    (function () {
      var payload = ${safePayloadJson};
      var deepLink = ${safeDeepLinkJson};
      var isMobile = ${isMobile ? 'true' : 'false'};
      var deliveredToWebOpener = false;
      try {
        if (window.opener && !window.opener.closed) {
          window.opener.postMessage(JSON.stringify(payload), window.location.origin);
          deliveredToWebOpener = true;
        }
      } catch (e) {}
      try {
        if (typeof BroadcastChannel !== 'undefined') {
          var ch = new BroadcastChannel('asan-github-oauth');
          ch.postMessage(JSON.stringify(payload));
          setTimeout(function () { ch.close(); }, 1000);
        }
      } catch (e) {}
      var copyBtn = document.getElementById('copy-link-btn');
      if (copyBtn && deepLink) {
        copyBtn.addEventListener('click', function () {
          if (navigator.clipboard && navigator.clipboard.writeText) {
            navigator.clipboard.writeText(deepLink).then(function () {
              copyBtn.textContent = 'Copied';
            }).catch(function () {});
          }
        });
      }
      if (deliveredToWebOpener) {
        setTimeout(function () { window.close(); }, 600);
      } else if (deepLink && (isMobile || /Android|iPhone|iPad|iPod/i.test(navigator.userAgent || ''))) {
        var box = document.getElementById('mobile-return');
        if (box) box.style.display = 'flex';
        setTimeout(function () {
          try { window.location.replace(deepLink); } catch (e) {}
        }, 120);
      } else {
        setTimeout(function () { window.close(); }, 600);
      }
    })();
  </script>
</body>
</html>`;
}

function buildGitHubAppDeepLink({ sessionCode, state, error }) {
  const params = new URLSearchParams();
  if (state) params.set('state', state);
  if (error) {
    params.set('error', error);
  } else if (sessionCode) {
    params.set('sessionCode', sessionCode);
  }
  return `asanstudio://github-oauth/callback?${params.toString()}`;
}

async function handleGitHubOAuthStatus(req, res) {
  const { configured } = getGitHubOAuthConfig();
  return sendJson(res, 200, {
    configured,
    callbackUrl: getGitHubOAuthCallbackUrl(req),
  });
}

async function handleGitHubOAuthUrl(req, res) {
  const { clientId, configured } = getGitHubOAuthConfig();
  const callbackUrl = getGitHubOAuthCallbackUrl(req);
  if (!configured) {
    return sendJson(res, 501, {
      code: 'GITHUB_OAUTH_NOT_CONFIGURED',
      callbackUrl,
      error:
        'GitHub OAuth is not configured on the server yet. Set GITHUB_OAUTH_CLIENT_ID and GITHUB_OAUTH_CLIENT_SECRET.',
    });
  }
  const parsedReqUrl = new URL(req.url || '/', 'http://127.0.0.1');
  const platform = (parsedReqUrl.searchParams.get('platform') || 'web').trim().toLowerCase() === 'mobile'
    ? 'mobile'
    : 'web';
  pruneExpiringMap(githubOAuthStates);
  const state = crypto.randomBytes(24).toString('base64url');
  githubOAuthStates.set(state, {
    redirectUri: callbackUrl,
    platform,
    expiresAt: Date.now() + 10 * 60 * 1000,
  });
  const params = new URLSearchParams({
    client_id: clientId,
    redirect_uri: callbackUrl,
    scope: 'repo read:user',
    state,
  });
  return sendJson(res, 200, {
    url: `https://github.com/login/oauth/authorize?${params.toString()}`,
    state,
    callbackUrl,
  });
}

async function handleGitHubOAuthCallback(req, res) {
  const parsedUrl = new URL(req.url || '/', 'http://127.0.0.1');
  const code = (parsedUrl.searchParams.get('code') || '').trim();
  const state = (parsedUrl.searchParams.get('state') || '').trim();
  const oauthError = (parsedUrl.searchParams.get('error_description') || parsedUrl.searchParams.get('error') || '').trim();

  const sendHtml = (statusCode, opts) => {
    res.writeHead(statusCode, {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-store',
    });
    res.end(renderGitHubOAuthCallbackHtml(opts));
  };

  pruneExpiringMap(githubOAuthStates);
  const savedState = state ? githubOAuthStates.get(state) : null;
  const isMobile = savedState?.platform === 'mobile';

  if (oauthError) {
    return sendHtml(400, {
      ok: false,
      title: 'GitHub sign-in cancelled',
      message: oauthError,
      isMobile,
      appCallbackUrl: buildGitHubAppDeepLink({ state, error: oauthError }),
      payload: { type: 'asan-github-oauth-callback', state, error: oauthError },
    });
  }

  if (!savedState || savedState.expiresAt <= Date.now()) {
    const msg = 'Invalid or expired GitHub OAuth state. Please try again.';
    return sendHtml(400, {
      ok: false,
      title: 'Invalid or expired OAuth state',
      message: 'Please close this window and click Sign in with GitHub again.',
      isMobile,
      appCallbackUrl: buildGitHubAppDeepLink({ state, error: msg }),
      payload: {
        type: 'asan-github-oauth-callback',
        state,
        error: msg,
      },
    });
  }
  githubOAuthStates.delete(state);

  if (!code) {
    const msg = 'Missing GitHub authorization code.';
    return sendHtml(400, {
      ok: false,
      title: 'Missing authorization code',
      message: 'GitHub did not return an authorization code.',
      isMobile,
      appCallbackUrl: buildGitHubAppDeepLink({ state, error: msg }),
      payload: {
        type: 'asan-github-oauth-callback',
        state,
        error: msg,
      },
    });
  }

  const { clientId, clientSecret, configured } = getGitHubOAuthConfig();
  if (!configured) {
    return sendHtml(500, {
      ok: false,
      title: 'GitHub OAuth not configured',
      message: 'Server OAuth credentials are missing.',
      payload: {
        type: 'asan-github-oauth-callback',
        state,
        error: 'GitHub OAuth is not configured on the server.',
      },
    });
  }

  try {
    const tokenResp = await fetch('https://github.com/login/oauth/access_token', {
      method: 'POST',
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        client_id: clientId,
        client_secret: clientSecret,
        code,
        redirect_uri: savedState.redirectUri,
      }),
    });
    const tokenJson = await tokenResp.json().catch(() => ({}));
    const accessToken = String(tokenJson.access_token || '').trim();
    if (!tokenResp.ok || !accessToken) {
      const msg = String(tokenJson.error_description || tokenJson.error || 'Token exchange failed');
      throw new Error(msg);
    }

    const userResp = await fetch('https://api.github.com/user', {
      headers: {
        Authorization: `Bearer ${accessToken}`,
        Accept: 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'User-Agent': 'asan-studio',
      },
    });
    const userJson = await userResp.json().catch(() => ({}));
    const username = String(userJson.login || '').trim();
    if (!userResp.ok || !username) {
      throw new Error('Could not verify GitHub user account.');
    }

    pruneExpiringMap(githubOAuthSessions);
    const sessionCode = crypto.randomBytes(24).toString('base64url');
    githubOAuthSessions.set(sessionCode, {
      accessToken,
      username,
      state,
      expiresAt: Date.now() + 2 * 60 * 1000,
    });

    return sendHtml(200, {
      ok: true,
      title: `Connected as @${username}`,
      message: 'You can close this window and return to Asan Studio.',
      isMobile,
      appCallbackUrl: buildGitHubAppDeepLink({ sessionCode, state }),
      payload: {
        type: 'asan-github-oauth-callback',
        sessionCode,
        state,
      },
    });
  } catch (err) {
    const errMsg = String(err?.message || err || 'Token exchange failed');
    return sendHtml(500, {
      ok: false,
      title: 'GitHub connection failed',
      message: errMsg,
      isMobile,
      appCallbackUrl: buildGitHubAppDeepLink({ state, error: errMsg }),
      payload: {
        type: 'asan-github-oauth-callback',
        state,
        error: String(err?.message || err || 'GitHub token exchange failed.'),
      },
    });
  }
}

async function handleGitHubOAuthExchange(req, res) {
  const body = await readJsonBody(req);
  const sessionCode = String(body.sessionCode || '').trim();
  const state = String(body.state || '').trim();
  pruneExpiringMap(githubOAuthSessions);
  const entry = sessionCode ? githubOAuthSessions.get(sessionCode) : null;
  if (!entry || entry.expiresAt <= Date.now() || !state || entry.state !== state) {
    return sendJson(res, 400, { error: 'Invalid or expired GitHub OAuth session.' });
  }
  githubOAuthSessions.delete(sessionCode);
  return sendJson(res, 200, {
    accessToken: entry.accessToken,
    username: entry.username,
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
      const code = proxyRes.statusCode || 500;
      const safeCode = [403, 502, 503, 504].includes(code) ? 500 : code;
      res.writeHead(safeCode, proxyRes.headers);
      proxyRes.pipe(res, { end: true });
    },
  );
  proxyReq.on('error', (err) => {
    if (!res.headersSent) {
      sendJson(res, 500, { error: `Upstream Go relay unavailable: ${err.message}` });
    } else {
      res.end();
    }
  });
  req.pipe(proxyReq, { end: true });
}

function serveFirebaseConfig(res) {
  const cfgPath = path.join(ROOT_DIR, 'firebase-applet-config.json');
  if (!fs.existsSync(cfgPath)) {
    return sendJson(res, 404, { error: 'Firebase client config not found.' });
  }
  const raw = fs.readFileSync(cfgPath, 'utf8');
  res.writeHead(200, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
  });
  res.end(raw);
}

export function createAiGatewayHandler({ goPort }) {
  return async (req, res) => {
    const pathname = new URL(req.url || '/', 'http://127.0.0.1').pathname;
    if (
      (req.method === 'GET' || req.method === 'HEAD') &&
      (pathname === '/firebase-applet-config.json' || pathname === '/api/auth/config')
    ) {
      return serveFirebaseConfig(res);
    }
    const isNodeRoute =
      pathname.startsWith('/api/ai/') ||
      pathname.startsWith('/api/fallback-publish/') ||
      pathname.startsWith('/api/github-oauth/');

    if (!isNodeRoute) {
      return proxyToGo(req, res, goPort);
    }

    if (!isOriginAllowed(req)) {
      return sendJson(res, 400, { error: 'Request origin is not allowed.' });
    }

    try {
      if (req.method === 'GET' && pathname === '/api/github-oauth/status') {
        return await handleGitHubOAuthStatus(req, res);
      }
      if (req.method === 'GET' && pathname === '/api/github-oauth/url') {
        return await handleGitHubOAuthUrl(req, res);
      }
      if (
        req.method === 'GET' &&
        (pathname === '/api/github-oauth/callback' ||
          pathname === '/api/github-oauth/callback/')
      ) {
        return await handleGitHubOAuthCallback(req, res);
      }
      if (req.method === 'POST' && pathname === '/api/github-oauth/exchange') {
        return await handleGitHubOAuthExchange(req, res);
      }
      if (req.method === 'GET' && pathname === '/api/ai/status') {
        return sendJson(res, 200, {
          available: Boolean(getGeminiApiKey()),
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
      if (req.method === 'POST' && pathname === '/api/fallback-publish/github-backup') {
        return await handleFallbackGitHubBackup(req, res);
      }
      return sendJson(res, 404, { error: 'Requested API route not found.' });
    } catch (err) {
      const rawStatus = err?.statusCode || 500;
      const status = [403, 502, 503, 504].includes(rawStatus) ? 500 : rawStatus;
      return sendJson(res, status, { error: formatAiError(err) });
    }
  };
}

export function createAiGatewayServer({ goPort }) {
  return http.createServer(createAiGatewayHandler({ goPort }));
}
