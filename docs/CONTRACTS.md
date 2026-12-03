# Content and Theme Contracts

The authoritative data and validation contracts live directly in **Dart** and **Go**:

- **Dart Models & Validator:** `apps/admin_flutter/lib/models/content_v2.dart` and `apps/admin_flutter/lib/models/theme_config.dart`
- **Go Domain Models & Validator:** `apps/server_go/internal/domain/content.go` and `apps/server_go/internal/domain/validation.go`
- **Static Renderers:** `apps/admin_flutter/lib/services/static_site_generator.dart` (pure Dart) and `apps/server_go/internal/infrastructure/hugo_builder.go` + `apps/site/layouts/` (Go + Hugo)

## Content Schema

Asan Studio uses a **single unified content schema** with no version field (`version`) and no separate legacy V1 schema:

- **Root document (`content/content.json`):**
  - `site`: `name`, `tagline`, `email`, `phone`, `language`, `direction` (`"rtl"` or `"ltr"`).
  - `pages`: ordered array of `PageV2` objects (`id`, `slug`, `title`, `published`, `description`, `blocks`).
  - `collections`: array of `CollectionV2` definitions (`id`, optional `presetId`, `slug`, `routeBase`, `name`, `kind`, `listLayout`, `loading`, `pageSize`, optional `excerptSourceFieldId`, `fields`).
  - `items`: array of `CollectionItemV2` entries (`id`, `collectionId`, `slug`, `published`, `title`, optional `coverImage`, `description`, `values`).

## Validation Rules (Dart & Go Parity)

Both the Dart model layer (`ContentV2.validate()`) and Go domain validator (`domain.ValidateContentV2()`) enforce:

- **Site validation:** non-empty `site.name`, valid `direction` (`rtl` or `ltr`), language tag of at least 2 characters, and valid email syntax when provided.
- **Scale limits:** up to `500` pages, `100` collections, `500` items, and `500` combined pages + items; up to `30` blocks per page and `30` fields per collection.
- **Unique identifiers & route collision checks:**
  - All page IDs, collection IDs, item IDs, and block `placementId` values must be non-empty and globally unique.
  - All slugs (`page.slug`, `collection.slug`, `collection.routeBase`, `item.slug`, `category.slug`) must match `^[a-z0-9]+(?:-[a-z0-9]+)*$`.
  - Root slugs `api`, `admin`, and `media` are reserved and rejected.
  - Route paths (`/<pageSlug>/`, `/<collectionSlug>/`, `/<routeBase>/<itemSlug>/`) cannot collide.
- **Media path safety:** All managed media references (`coverImage.src`, gallery images, standalone image blocks, inline rich-text image nodes) must match `^/media/[a-f0-9-]+\.webp$`. Traversal (`..`), external URLs, or unvalidated paths are rejected.
- **Link & text safety:**
  - Link fields allow root-relative paths starting with `/` (rejecting `//` and `\`) or `http:`, `https:`, `mailto:`, and `tel:` URIs. Active schemes such as `javascript:`, `data:`, and `vbscript:` are rejected.
  - Plain text fields are capped at `50,000` characters; manual descriptions at `1,000` characters; link labels at `200` characters.
  - `richText` documents only accept `paragraph`, `heading`, and `gallery` block nodes and text/image inline children — never arbitrary raw HTML.
- **Collection field & view integrity:**
  - `content` collections require a non-empty `title` and disallow `masonry` list layout.
  - `gallery` collections disallow `list` layout and require at least one gallery image before `published: true`.
  - Item `values` keys must match declared `collection.fields` IDs, and category selections must exist in the referenced category field.
  - `collectionView` blocks must reference an existing `collectionId` (and valid `itemId` belonging to that collection if specified).

## Theme Contract (`Atelier v1.0.0`)

- **Theme Metadata (`theme_config.dart` & Go `ThemeService`):** Tracks `selectedTheme` (`id: "atelier"`, `name: "Atelier"`, `version: "1.0.0"`), `installedThemes`, diagnostic `warnings`, and `configAvailable`.
- **Page Block `placementId`:** Each page block carries a stable UUID `placementId` so theme placements map deterministically without relying on block array order or mutable labels.
- **Design Tokens:** Supports bounded color tokens (`background`, `foreground`, `accent` validated against hex color patterns `#...`) passed into `StaticSiteGenerator` (`StaticSiteDesignTokens`) and Hugo layouts.
- **HTML & CSS Isolation:** The admin application branding (`asan_studio_logo.svg`, `asan_studio_icon.svg`, `studio_theme.dart`) is strictly separate from customer website themes.

## Media, Backups, and Static Export

- **Offline Media (`OfflineMediaService`):** Accepts valid JPEG, PNG, and WebP images, downscales oversized dimensions cleanly up to `2000px`, stores local preview/export data URLs mapped to `/media/<uuid>.webp`, and preserves upload filenames.
- **Local Persistence (`OfflineStore`):** Stores `studio-draft-v2`, `studio-offline-content-v2`, `studio-pending-sync-v2`, `studio-activity-v2`, `studio-theme-selection-v1`, `studio-theme-mode-v1`, `studio-server-url-v1`, and `studio-offline-media-v1`.
- **Static Archive Export (`PureDartZip` & `/api/export/zip`):**
  - `PureDartZip.validateEntryPath()` rejects empty paths, leading `/`, backslashes, null bytes, `.`, and `..` segments before encoding PKZIP entries.
  - On the desktop Go server, `GET /api/export/zip` streams the built `apps/site/dist/` directory as a ZIP download.
