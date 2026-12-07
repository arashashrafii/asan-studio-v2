# Studio Theme Contract v1

## Scope

The theme contract defines the stable boundary between Asan Studio's content model (`ContentV2`) and standard Hugo themes (**Atelier v1.0.0** and compatible community themes). It applies consistently across:

- The embedded Hugo engine (`apps/server_go/engine/localhugo`)
- The Flutter admin & discovery client (`apps/admin_flutter`)
- The pure-Dart offline fallback renderer (`apps/admin_flutter/lib/services/static_site_generator.dart`)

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
5. **Directionality (`rtl` / `ltr`):** Both renderers emit `<html lang="..." dir="...">` from `content.site.language` and `content.site.direction`, using logical CSS rules for navigation, text alignment, inline floated images, and gallery arrows.

## Supported Route Roles

Atelier and Studio-compatible Hugo themes implement four static route roles:

- **`home` (`/index.html`):** Renders the published page with slug `home` (or first published page / site overview).
- **`page` (`/<slug>/index.html`):** Renders each published page's ordered `richText`, `image`, `gallery`, and `collectionView` blocks.
- **`collectionList` (`/<collection.slug>/index.html` and `/page/<n>/index.html`):** Renders collection items with configured `listLayout` (`grid`, `list`, `masonry`), category filters, and either `show-more`, `pagination`, or `all` loading.
- **`collectionItem` (`/<collection.routeBase>/<item.slug>/index.html`):** Renders item details, cover/galleries, fields, and previous/next item navigation.

## Security & Trust Boundaries

- **Escaped Output Only:** All text fields, titles, descriptions, alt text, and attributes are HTML-escaped in Dart (`_escapeHtml`) and Go `html/template`.
- **Safe Links & Media:** Only validated `/media/<id>.webp` asset paths and safe URI schemes (`http`, `https`, `mailto`, `tel`, `/...`) are rendered.
- **Verified Packages Only:** Remote theme bundles must pass SHA-256 verification, ZIP path-traversal checks, Hugo directory structure checks, and an isolated embedded Hugo build before activation.
