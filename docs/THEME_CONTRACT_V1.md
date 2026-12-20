# Studio Theme Contract v1

## Scope

The theme contract defines the stable boundary between Asan Studio's content model (`ContentV2`) and standard Hugo themes (**Atelier v1.0.0** and compatible community themes). It applies consistently across:

- The embedded Hugo engine (`apps/server_go/engine/localhugo`) — the only renderer
- The Flutter admin & discovery client (`apps/admin_flutter`)

Client theme metadata models live in `apps/admin_flutter/lib/models/theme_config.dart` and Go equivalents in `apps/server_go/engine/localhugo/themes.go`.

## Hugo Directory Structure Standard

Themes follow the official [Hugo Directory Structure](https://gohugo.io/getting-started/directory-structure/):

```text
my-theme/
├── theme.json            # Required Asan Studio v1 manifest (studioContractVersion: "1")
├── hugo.toml             # Hugo configuration (or hugo.yaml, hugo.json, config/, theme.toml)
├── archetypes/           # Optional content archetypes
├── assets/               # Optional Hugo Pipes assets (CSS, JS, images)
├── config/               # Optional configuration directory
├── content/              # Optional theme-supplied content
├── data/                 # Optional data templates
├── i18n/                 # Optional localization tables
├── layouts/              # Required Go/Hugo HTML templates (e.g. layouts/_default/baseof.html,
│                         # layouts/baseof.html, layouts/home.html, layouts/index.html, partials/)
└── static/               # Optional static files copied verbatim
```

### Manifest (`theme.json`) Discovery Fields

Public repositories on GitHub tagged with topic `asan-studio-theme` are discovered automatically by reading `theme.json` from each repository's `default_branch`:

- `id` (required): lowercase kebab-case slug (`^[a-z0-9]+(?:-[a-z0-9]+)*$`)
- `name` (required): display name
- `version` (required): semantic version string
- `studioContractVersion` (required): must be `"1"`
- `categories` / `category` (optional): array of category strings (multi-category supported) or comma-separated fallback
- `preview` / `previewUrl` (optional): HTTPS URL or repo-relative path resolved against `default_branch`
- `bundle` (optional): HTTPS `.zip` bundle URL (defaults to GitHub release `theme.zip` when omitted)
- `bundleSha256` (required for remote install): 64-character lowercase hex SHA-256 digest of the `.zip` archive
- `tokens` (optional): `background`, `foreground`, `accent` hex color tokens

## Core Principles

1. **Content-Theme Separation:** Customer content (`site`, `pages`, `collections`, `items`) is theme-independent. Themes read validated content models and never mutate canonical records.
2. **Bundled Theme Registry:** `bundledAtelierTheme` (`id: "atelier"`, `name: "Atelier"`, `version: "1.0.0"`) is bundled with the app for immediate offline use on first launch.
3. **Stable `placementId` References:** Each block on a page carries a UUID `placementId` so layout mappings and view configurations reference blocks by stable identity rather than array position.
4. **Bounded Design Tokens:** Visual customization uses validated finite tokens rather than arbitrary user CSS:
   - `background` (default `#f5f2eb`)
   - `foreground` (default `#272b27`)
   - `accent` (default `#9b4937`)
   Invalid hex strings fall back safely to the Atelier defaults.
5. **Directionality (`rtl` / `ltr`):** The embedded Hugo renderer emits `<html lang="..." dir="...">` from `content.site.language` and `content.site.direction`, using logical CSS rules for navigation, text alignment, inline floated images, and gallery arrows. With multiple enabled content languages (issue #26 P4), each language's routes carry that language's `lang`/`dir` (direction inferred from the tag unless the site direction overrides the default language).
8. **Multilingual content (issue #26 P1/P2/P4):** `ContentV2` records (`pages`, `collections`, `items`) may carry `language` (BCP 47; absent = site `defaultLanguage`, legacy `language`) and `translationGroupId` (absent = own `id`); `site.enabledLanguages` lists the site's content languages. The Hugo projection serves the default language at the root (`/about/`) and every other language under `/<tag>/` (`/fa/about/`), including collection listings, pagination, and item detail routes. The projected studio data is per-language (`site.language`/`site.direction`, `nav`, and `routes` are that language's); non-default nav slugs carry the prefix (e.g. `fa/about`, matching the demo) so template `/%s/` hrefs stay in-language. Routes with a published paired variant expose `translations: [{language, url}]` alternates; unpaired routes do not. Single-language sites render exactly as before. Themes must not assume a `-fa`-style slug suffix: stored variant slugs are suffix-free and prefixing is the projection's job.
6. **Demo/Sample Fidelity:** A contract sample's home route is preserved as the `home` page even when it declares `hasHomePage: false` — `heroTitle` becomes the home page title (optional `heroImage` is carried on the page) and `fallbackCollection` becomes a `collectionView` block whose `collectionName` is kept as the block heading. Site `logo`/`favicon`, contract nav titles (`nav.homeTitle`, `nav.pages[].title`), collection listing `heading`, item `eyebrow`, and item `link` fields likewise survive parsing into `ContentV2` and the Hugo projection. Optional `ContentV2` fields: `site.logo`, `site.favicon`, `page.navTitle`, `page.heroImage`, `collection.navTitle`, `collection.heading`, `item.eyebrow`, `collectionView.heading`. Themes may read `site.logo`/`site.favicon` and route `heroImage` from the projected studio data; when absent, templates fall back to their defaults.
7. **Theme-Static Assets:** Content may reference theme-static files (`/images/...`, `/assets/...`, `/favicon.svg`, ...) shipped in the theme's `static/` directory. Builds resolve those bytes from the selected theme bundle (bundled or GitHub-installed) into the shared file map on every platform — embedded Hugo (native FFI and Web worker) is the only renderer — alongside CMS user media under `/media/...`.

## Supported Route Roles

Atelier and Studio-compatible Hugo themes implement four static route roles:

- **`home` (`/index.html`):** Renders the published page with slug `home` (or first published page / site overview). Multilingual: also `/<tag>/index.html` per enabled language.
- **`page` (`/<slug>/index.html`):** Renders each published page's ordered `richText`, `image`, `gallery`, and `collectionView` blocks. Multilingual: `/<tag>/<slug>/index.html` for non-default languages.
- **`collectionList` (`/<collection.slug>/index.html` and `/page/<n>/index.html`):** Renders collection items with configured `listLayout` (`grid`, `list`, `masonry`), category filters, and either `show-more`, `pagination`, or `all` loading. Multilingual: listing and pagination routes exist per language under `/<tag>/...`.
- **`collectionItem` (`/<collection.routeBase>/<item.slug>/index.html`):** Renders item details, cover/galleries, fields, and previous/next item navigation. Multilingual: `/<tag>/<collection.routeBase>/<item.slug>/index.html` for non-default languages.

## Security & Trust Boundaries

- **Escaped Output Only:** All text fields, titles, descriptions, alt text, and attributes are HTML-escaped by Go `html/template` in the embedded Hugo renderer (the only renderer).
- **Safe Links & Media:** Only validated media asset paths (`/media/<id>.<ext>`, theme-static `/images/...` or `/assets/...`, including `.svg`) and safe URI schemes (`http`, `https`, `mailto`, `tel`, `/...`) are rendered; `..` segments are rejected.
- **Verified Packages Only:** Remote theme bundles must pass SHA-256 verification, ZIP path-traversal checks, Hugo directory structure checks, and an isolated embedded Hugo build before activation.
