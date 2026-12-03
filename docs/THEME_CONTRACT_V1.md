# Studio Theme Contract v1

## Scope

The theme contract defines the stable boundary between Asan Studio's content model (`ContentV2`) and the bundled static site renderer (**Atelier v1.0.0**). It applies consistently across both:

- The pure-Dart static site generator (`apps/admin_flutter/lib/services/static_site_generator.dart`)
- The Go + Hugo desktop renderer (`apps/server_go/internal/infrastructure/hugo_builder.go` and `apps/site/layouts/`)

Client theme metadata models live in `apps/admin_flutter/lib/models/theme_config.dart` and Go equivalents in `apps/server_go/internal/domain/content.go`.

## Core Principles

1. **Content-Theme Separation:** Customer content (`site`, `pages`, `collections`, `items`) is theme-independent. Themes read validated content models and never mutate canonical records.
2. **Bundled Theme Registry:** `bundledAtelierTheme` (`id: "atelier"`, `name: "Atelier"`, `version: "1.0.0"`) is the built-in verified theme returned by `GET /api/theme` and used for offline builds.
3. **Stable `placementId` References:** Each block on a page carries a UUID `placementId` so layout mappings and view configurations reference blocks by stable identity rather than array position.
4. **Bounded Design Tokens:** Visual customization uses validated finite tokens rather than arbitrary user CSS:
   - `background` (default `#f5f2eb`)
   - `foreground` (default `#272b27`)
   - `accent` (default `#9b4937`)
   Invalid hex strings fall back safely to the Atelier defaults (`_safeColor()` in `StaticSiteGenerator`).
5. **Directionality (`rtl` / `ltr`):** Both renderers emit `<html lang="..." dir="...">` from `content.site.language` and `content.site.direction`, using logical CSS rules for navigation, text alignment, inline floated images, and gallery arrows.

## Supported Route Roles

Atelier implements four static route roles in both Dart and Hugo:

- **`home` (`/index.html`):** Renders the published page with slug `home` (or first published page / site overview).
- **`page` (`/<slug>/index.html`):** Renders each published page's ordered `richText`, `image`, `gallery`, and `collectionView` blocks.
- **`collectionList` (`/<collection.slug>/index.html` and `/page/<n>/index.html`):** Renders collection items with configured `listLayout` (`grid`, `list`, `masonry`), category filters, and either `show-more`, `pagination`, or `all` loading.
- **`collectionItem` (`/<collection.routeBase>/<item.slug>/index.html`):** Renders item details, cover/galleries, fields, and previous/next item navigation.

## Security & Trust Boundaries

- **Escaped Output Only:** All text fields, titles, descriptions, alt text, and attributes are HTML-escaped in Dart (`_escapeHtml`) and Go `html/template`.
- **Safe Links & Media:** Only validated `/media/<id>.webp` asset paths and safe URI schemes (`http`, `https`, `mailto`, `tel`, `/...`) are rendered.
- **No Arbitrary Template Execution:** Third-party unverified template packages are not executed in the local app.
