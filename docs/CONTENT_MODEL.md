# Content Model and Simple Dashboard

**Status:** Asan Studio uses a **single unified content schema** across the Flutter/Dart app (`apps/admin_flutter/lib/models/content_v2.dart`), the pure-Dart static site generator (`apps/admin_flutter/lib/services/static_site_generator.dart`), the Go backend (`apps/server_go/internal/domain/content.go`), and Hugo rendering (`apps/server_go/internal/infrastructure/hugo_builder.go`). There is no V1/V2 schema split or versioned migration gate.

## 1. Current Implementation Baseline

- **Client App (`apps/admin_flutter`):** Offline-first Flutter & Dart dashboard with RTL-first Persian UI, `flutter_quill` rich-text editing, `OfflineStore` (`SharedPreferences`), `OfflineMediaService`, interactive live preview, and pure-Dart static `.zip` export (`StaticSiteGenerator` + `PureDartZip`).
- **Optional Desktop Server (`apps/server_go`):** Native Go `1.23` HTTP server on port `3000` reading/writing `content/content.json`, serving `/media/*`, `/preview/*`, `/api/*`, and `/api/export/zip`, and running `hugo` over `apps/site/layouts/`.
- **Single Content File (`content/content.json`):** Stores site metadata, pages, collections, and collection items without a top-level `version` discriminator.
- **Hugo & Pure-Dart Parity:** Both the pure-Dart `StaticSiteGenerator` (used on Android, iOS, Desktop, and Web) and the Go + Hugo builder (`hugo_builder.go` + `apps/site/layouts/`) render the same pages, collection routes, paginated views, item details, galleries, rich text, and `<html lang dir>` directionality.

## 2. Owner Workflow

1. **Select the theme:** The bundled **Atelier v1.0.0** theme is available for offline builds.
2. **Set up site identity:** Configure site name, tagline, contact email/phone, language code, and reading direction (`rtl` or `ltr`), with live preview.
3. **Edit Pages:** Manage Home, About, Contact, or custom pages by adding, editing, and reordering structured blocks (`richText`, `image`, `gallery`, `collectionView`).
4. **Manage Collections:** Choose between two guided collection kinds:
   - **Image gallery (`gallery`):** Image-centric items with optional title, date, and categories/tags.
   - **Content (`content`):** Articles, projects, or entries with required title, rich text, optional cover image, date, categories/tags, link, and attached gallery.
5. **Configure collection presentation:** Each collection defines one canonical list page (`/<slug>/`), detail path prefix (`/<routeBase>/<itemSlug>/`), list layout (`grid`, `list`, or `masonry` for galleries), and loading behavior (`show-more`, `pagination`, or `all`).
6. **Preview, save, export `.zip`, or publish:** Save offline or via local server, inspect the full interactive preview, export a standalone static `.zip` bundle directly in Dart, or publish to a connected host.

## 3. Domain Model

- **Site (`SiteConfig`):** `name`, `tagline`, `email`, `phone`, default content language and enabled content languages (BCP 47 tags, e.g. `fa`, `en`, `en-US`), and `direction` (`rtl` or `ltr`) for the default language. JSON is backward compatible: the legacy `language` field is the default language and is still written alongside `defaultLanguage` + `enabledLanguages`, so older readers keep working. A config without `enabledLanguages` resolves to just the default language (single-language behavior and paths unchanged). Direction for any other language is inferred per tag (`directionForLanguage`: fa/ar/ur/he/ps/sd/ug/ckb/dv/prs/pnb primaries and Arab/Hebr/Thaa/Nkoo/Syrc script subtags are RTL).
- **Page (`PageV2`):** Unique `id` (UUID), per-language `slug`, `title`, `published` boolean, `description` (`manual` or `auto`), ordered `blocks` (up to 30 per page), `language` (BCP 47; empty = site default), and `translationGroupId` (empty = own `id`). Variants of one logical page share a group id and differ by language; a slug may repeat across languages but not within one (untagged legacy records load as default-language, own-group variants — migration-on-read).
- **Collection (`CollectionV2`):** Unique `id`, optional `presetId` (e.g. `project`), per-language list `slug`, detail `routeBase`, `kind` (`content` or `gallery`), `listLayout` (`grid`, `list`, `masonry`), `loading` (`show-more`, `pagination`, `all`), `pageSize`, optional `excerptSourceFieldId`, typed `fields`, plus `language`/`translationGroupId` as on pages. Field ids/types/layout are shared across variants of a group (v1 decision); labels, categories, name/heading/nav title localize per variant.
- **CollectionItem (`CollectionItemV2`):** Unique `id`, `collectionId` (the same-language collection variant), per-language internal `slug`, `published` boolean, optional/required `title` (required for `content` collections), optional `coverImage` (`MediaRef`), `description`, `values` keyed by (shared) field ID, plus `language`/`translationGroupId` as on pages. Media stays one shared library; variants keep localized alt/title on the same `/images/...` (or `/media/...`) references.
- **Validation (languages):** malformed BCP 47 tags (light shape check), a default language missing from the enabled list, duplicate `(translationGroupId, language)` variants, and record languages outside the enabled list are rejected; an item must match the resolved language of its collection (an empty tag resolves to the site default); duplicate-path checks are language-scoped (default language at the root, others under `/<tag>/`), and a page/collection slug equal to a non-default language tag is rejected (it would shadow that language's home route).
- **Category (`CollectionCategory`):** Scoped within a single `category` field on a collection (`id`, `slug`, `name`); one level deep. An item may reference multiple category IDs without duplicating media files.
- **PageBlock:**
  - `richText`: Structured `RichDocumentV2` (paragraphs, H2–H4 headings, bold/italic marks, small/normal/large presets, logical `start`/`center`/`end` alignment, inline images with placement options, and embedded `gallery` blocks). Rendered via fixed safe tags — never arbitrary raw HTML.
  - `image`: Standalone image block with `MediaRef` (`src`, `alt`, optional `title`, optional `placement`).
  - `gallery`: Ordered list of `MediaRef` items with layout selection (`grid`, `list`, `masonry`).
  - `collectionView`: Presentation block referencing a `collectionId` (and optional `itemId`, `categoryFieldId`, `categoryIds`, `sort`, `limit`, `view`) without duplicating collection items.
- **Description (`DescriptionV2`):**
  - `source: "auto"`: Computed automatically from the collection's `excerptSourceFieldId` text field by stripping inline images, collapsing whitespace, and truncating at 1,000 Unicode code points near a word boundary. Detail pages avoid repeating auto-generated excerpts immediately above the source body.
  - `source: "manual"`: Uses an explicit `value` string (up to 1,000 characters).
- **Reserved Routes & Collisions:** Root slugs `api`, `admin`, and `media` are reserved. Page `/<slug>/`, collection list `/<slug>/`, and item detail `/<routeBase>/<itemSlug>/` paths must not collide across the site.

### Unified JSON Shape

```json
{
  "site": {
    "name": "Example site",
    "tagline": "",
    "email": "",
    "phone": "",
    "language": "fa",
    "defaultLanguage": "fa",
    "enabledLanguages": ["fa", "en"],
    "direction": "rtl"
  },
  "pages": [
    {
      "id": "00000000-0000-4000-8000-000000000005",
      "slug": "home",
      "title": "Home",
      "published": true,
      "language": "fa",
      "translationGroupId": "00000000-0000-4000-8000-000000000005",
      "description": { "source": "manual", "value": "" },
      "blocks": [
        {
          "type": "collectionView",
          "placementId": "00000000-0000-4000-8000-000000000009",
          "collectionId": "00000000-0000-4000-8000-000000000001",
          "view": "grid",
          "categoryFieldId": "00000000-0000-4000-8000-000000000002",
          "categoryIds": [],
          "sort": "manual",
          "limit": 12
        }
      ]
    }
  ],
  "collections": [
    {
      "id": "00000000-0000-4000-8000-000000000001",
      "slug": "projects",
      "routeBase": "portfolio",
      "name": "Projects",
      "kind": "content",
      "listLayout": "grid",
      "loading": "show-more",
      "pageSize": 12,
      "presetId": "project",
      "excerptSourceFieldId": "00000000-0000-4000-8000-000000000007",
      "fields": [
        { "id": "00000000-0000-4000-8000-000000000002", "type": "category", "label": "Category", "categories": [] },
        { "id": "00000000-0000-4000-8000-000000000003", "type": "category", "label": "Tags", "categories": [] },
        { "id": "00000000-0000-4000-8000-000000000006", "type": "gallery", "label": "Gallery", "maxItems": 20 },
        { "id": "00000000-0000-4000-8000-000000000007", "type": "text", "label": "Project details", "format": "rich" },
        { "id": "00000000-0000-4000-8000-000000000008", "type": "text", "label": "Release date", "format": "plain" }
      ]
    }
  ],
  "items": [
    {
      "id": "00000000-0000-4000-8000-000000000004",
      "collectionId": "00000000-0000-4000-8000-000000000001",
      "slug": "intro",
      "title": "Introduction",
      "published": false,
      "description": { "source": "auto" },
      "values": {}
    }
  ]
}
```

## 4. Static Rendering Pipeline (Dart & Hugo)

- **Mobile / Standalone Web / Desktop App (`StaticSiteGenerator`):**
  - Accepts `ContentV2`, resolved media bytes (`OfflineMediaService` or HTTP media fetch), and `StaticSiteDesignTokens`.
  - Emits `/index.html`, `/<pageSlug>/index.html`, `/<collectionSlug>/index.html`, paginated `/<collectionSlug>/page/<n>/index.html` routes when `loading == "pagination"`, `/<routeBase>/<itemSlug>/index.html` detail routes (with previous/next navigation), `/assets/atelier.css`, `/sitemap.xml`, `/robots.txt`, `/favicon.svg`, and normalized `/media/...` files.
  - Packaged in memory by `PureDartZip.encode(...)` into a standard PKZIP archive.
- **Go Desktop Server (`HugoSiteBuilder` + `apps/site/layouts/`):**
  - Reads `content/content.json`, transforms pages, collections, items, and `collectionView` blocks into Hugo content & data files in a clean staging tree, runs `hugo`, and promotes output atomically to `apps/site/dist/`.
  - `GET /api/export/zip` streams `apps/site/dist/` as a ZIP archive directly from Go's `archive/zip`.

## 5. Product Scope Boundaries

- No arbitrary freeform HTML/CSS injection, arbitrary third-party theme execution, nested categories, or multi-user SaaS database in the core local product.
- All site data stays portable inside a single validated `content.json` structure and managed `/media/<uuid>.webp` assets.
