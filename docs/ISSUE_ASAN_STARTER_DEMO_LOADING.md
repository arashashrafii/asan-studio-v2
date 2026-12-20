# Issue: AsanStarter demo does not load faithfully in Asan Studio

**Status:** ✅ Closed by lead (2026-12-15) — implemented and independently
verified (Go engine tests incl. TestLocalHugoBuildStarterDemo, flutter
analyze clean, targeted Dart 30/30, full flutter test 156/156). Verdict:
criteria 1, 2, 4 met-with-gap; 3, 5, 6 met. Residual gap: demo home
hero-frame image absent from Studio home because the sample has no
`heroImage` field (contract supports it end-to-end; fix belongs in the
asan-starter-theme repo's studio.json/template). GitHub: #23 (closed).
**Reporter expectation:** Choosing the AsanStarter theme from GitHub
(`arashashrafii/asan-starter-theme`) in Asan Studio must load exactly the
public demo at <https://arashashrafii.github.io/asan-starter-theme/> —
same pages/data and same images — in dashboard preview, ZIP export, and
publishing. Today the preview differs from the demo, images are missing,
and the loaded data differs.

## Demo reference (verified by lead, 2026-12-15)

Fetched <https://arashashrafii.github.io/asan-starter-theme/> (HTTP 200).
Demo home: brand/logo (`/images/logo.svg`), nav Home/About/Projects/Contact,
hero "Official Starter Theme for Fast, Offline-Ready Sites", hero image
`/images/sample-hero.jpg`, "Sample Projects" heading with 3 cards
(`/images/sample-1.jpg` … `sample-3.jpg`, titles/dates 2026/excerpts),
footer with phone/email. Source of truth in the theme repo:
`assets/studio.json` / `assets/studio.fa.json` (lead verified the bundled
copy in `apps/site/themes/asan-starter/assets/` is currently byte-equal
to `raw.githubusercontent.com/arashashrafii/asan-starter-theme/main`).

Demo routes (EN): `/` (hero + `fallbackCollection`, `hasHomePage: false`),
`/about/` (image block `/images/sample-hero.jpg` + rich text),
`/contact/` (rich text), `/projects/` (listing, categories Layout /
Tokens & Typography), 3 item pages with `coverImage` `/images/sample-*.jpg`.

## Lead investigation — evidence

1. **Home route is dropped by the sample parser.**
   `ThemeSampleService._parseContractV1Routes`
   (`apps/admin_flutter/lib/services/theme_sample_service.dart:351-431`)
   computes slug `home` for `/` and then
   `if (isHome && val['hasHomePage'] == false) continue;` (line 364) —
   the demo home (heroTitle + fallbackCollection) never becomes a page.
   Home is later *synthesized* in projection only via a hard-coded
   site-name check: Go `projectHomeRoute`
   (`apps/server_go/engine/localhugo/projection.go:130-170`) and Dart
   `StaticSiteGenerator` (`static_site_generator.dart:844-869`) both
   special-case `site.name == 'AsanStarter'`. Setup lets the user rename
   the site (`initializeSite` name override,
   `studio_controller.dart:814-822`), which silently defeats that check.

2. **Logo/favicon (and any other site extras) are dropped end-to-end.**
   `studio.json` site has `logo: /images/logo.svg`, `favicon: /favicon.svg`.
   `SiteConfig` has no such fields (`models/content_v2.dart:813-866`);
   `_parseContractV1Routes` does not read them (theme_sample_service.dart:218-225);
   Go projection site map omits them (projection.go:110-117). Demo header/
   favicon therefore cannot be reproduced from imported data.

3. **Demo images are theme-static (`/images/...`), not CMS media (`/media/...`),
   and the media pipeline only resolves `/media/...`:**
   - `OfflineMediaService.bundledAssetForSrc` returns null unless src starts
     with `/media/` (`offline_media_service.dart:66-77`), so
     `_resolveStaticSiteMedia` (`studio_controller.dart:1418-1428`) finds no
     bytes for `/images/sample-*.jpg` / `sample-hero.jpg`.
   - Native Hugo bridge drops non-`/media/` media keys when staging
     (`local_hugo_engine_native.dart:13,63-72`); the Hugo path can still emit
     theme `static/` files via `StageHugoWorkspace` (projection.go:405-409),
     but only when the embedded Hugo engine + the correct theme bundle are
     actually used.
   - The pure-Dart fallback generator never emits theme static files; it only
     emits generated HTML/CSS + resolved `mediaBytes`
     (`static_site_generator.dart:776-801`). Whenever Hugo is unavailable
     (missing native lib / wasm not registered), preview and ZIP contain
     `<img src="/images/...">` with no backing file — broken images.

4. **Importing the theme from GitHub never loads demo data.**
   `importThemeFromGitHub` (`studio_controller.dart:523-566`) installs the
   theme files and selects the theme; it does not import sample content.
   Sample loading exists only in setup (`initializeSite` mode `sample`,
   lines 762-812, bilingual via `fetchAsanStarterSamples`) and in the
   separate Settings action `importThemeExampleData` (lines 2847-2927),
   which — unlike setup — uses single-language `fetchSampleFromGitHub`,
   not the bilingual `fetchAsanStarterSamples` merge. A user who picks the
   theme from GitHub inside the dashboard keeps whatever content the site
   already had (or the personal fallback sample), then sees a preview that
   cannot match the demo.

5. **Minor fidelity losses in parser/projection** (fix or explicitly accept):
   item `link` fields dropped by parser (theme_sample_service.dart:315-333);
   item eyebrow in demo is "Sample Projects" but Go projection uses the
   collection name (projection.go:305); fallback-collection heading in demo
   is "Sample Projects" (`fallbackCollection.collectionName`) but projection
   uses `col.Name` (projection.go:764); image-block media `title` handling
   to be verified.

## Acceptance criteria

1. Fresh site from AsanStarter (setup "Start with Theme", GitHub reachable):
   dashboard preview home matches the demo home — hero title, Sample
   Projects heading, all 3 cards (image, title, 2026, excerpt, readable
   links), nav Home/About/Projects/Contact, logo and favicon present.
   Renaming the site during setup must not break the home/hero.
2. All demo images render in preview **and** exist in ZIP/publish output:
   `/images/sample-hero.jpg`, `/images/sample-1.jpg`, `sample-2.jpg`,
   `sample-3.jpg`, `/images/logo.svg`, favicon — via the embedded Hugo
   engine path **and** the pure-Dart fallback path (preview/zip/publish
   consume the same file map; keep it 100% offline).
3. About page (image block + rich text), Projects listing (cards,
   categories, dates, filters), and the 3 item pages (cover, description,
   fields) match the demo content.
4. Choosing/importing `arashashrafii/asan-starter-theme` from GitHub in the
   dashboard loads its demo data through the same parser path as setup
   (bilingual merge for the official starter), behind the existing
   confirmation UX — never silently overwriting user content. Settings
   "Import Theme Example Data" for AsanStarter must produce the same
   content as setup.
5. Regression tests added/updated: Contract-v1 parser (home/hero, site
   logo/favicon handling, blocks, categories), Hugo build output contains
   the demo images (Go test), pure-Dart fallback output contains them
   (Dart test). Existing `/media/` user-media behavior unchanged.
6. `flutter analyze --no-fatal-infos`, relevant `flutter test`, and
   `go test ./...` (in `apps/server_go`) pass; docs updated if behavior
   contracts change (see CONTRIBUTING.md).

## Out of scope

- Full bilingual routing redesign (`docs/ISSUE_3_MULTILINGUAL_CONTENT_DESIGN.md`):
  do not redesign translation groups/prefixes here; primary-language demo
  fidelity + shared `/images/` assets are this issue. Do not break the
  existing merged EN+FA import.
- Changing the demo/theme repo itself; no new server; Hugo stays embedded
  and preview/ZIP stay offline (AGENTS.md / CONTRIBUTING.md rules).

## Reproduction (executor, 2026-12-15)

Temporary probes (run, captured, then replaced by permanent regression tests):

1. **Dart parser + fallback generator** — parsed
   `apps/site/themes/asan-starter/assets/studio.json` via
   `ThemeSampleService.parseSample`, generated via `StaticSiteGenerator`:
   - `pages=[about:About This Starter Site, contact:Contact]` — **no home
     page** (heroTitle only reappears via the hard-coded
     `site.name == 'AsanStarter'` fallback, which setup renaming defeats).
   - `collections=[projects:Sample Projects]` — collection name is the
     listing *heading*, so nav would read "Sample Projects", not "Projects".
   - Item `values` contain no link entry (demo `link` fields dropped).
   - Emitted files: `index.html` (no `/images/*` at all),
     `projects/{page-structure,collection-layout,offline-assets}/index.html`,
     `about/`, `contact/`, `favicon.svg` (generated letter icon, not the
     theme favicon). **Missing:** `images/sample-hero.jpg`,
     `images/sample-1.jpg..3.jpg`, `images/logo.svg`.
2. **Go embedded-Hugo build** — built the parser-equivalent `ContentV2`
   (renamed site, `/images/sample-1.jpg` cover) via `localhugo.Build`:
   **build fails outright** with `items.0.coverImage.src is invalid`.
   The Go validator (`mediaSrcRegExp`, content.go) only accepts
   `/media/<uuid>.<ext>` covers, while the Dart validator already accepts
   `/images/...` + svg. So the Hugo path cannot build starter-demo content
   at all today; the native bridge surfaces this as a build error rather
   than falling back.
3. Bundled theme zip (`assets/themes/asan-starter-1.0.0.zip`, git-ignored
   build artifact staged by `scripts/prepare-theme-assets.sh`) does contain
   `static/images/{logo.svg,sample-1.jpg,sample-2.jpg,sample-3.jpg,sample-hero.jpg}`
   and `static/favicon.svg` — the bytes exist locally; no pipeline resolves
   them into the build file map on the fallback path.

Root causes confirmed: all five lead findings, plus Go/Dart validator
drift on cover-image sources (finding 3b). Fix design: preserve
home/hero (+ nav titles), site logo/favicon, collection heading, item
eyebrow and link fields through parser → `ContentV2` → both projections;
resolve theme-static `/images/...` (and favicon/logo) from the selected
theme's `static/` files into the shared build file map on every platform
(fallback generator, native bridge, web worker); align Go media-src
validation with Dart; unify GitHub-import example loading with setup's
bilingual path behind the existing confirmation UX.

## Implementation (executor, 2026-12-15)

Design: preserve demo data in the canonical model, then project it
identically everywhere. Parser → `ContentV2` additions (all optional,
JSON-round-tripped, backward compatible): `SiteConfig.logo/favicon`,
`PageV2.navTitle` + `PageV2.heroImage`, `CollectionV2.navTitle` +
`CollectionV2.heading` (collection `name` now comes from the route
`title`, e.g. "Projects"; the listing `heading` "Sample Projects" is
preserved separately), `CollectionItemV2.eyebrow`,
`CollectionViewPageBlock.heading` (from `fallbackCollection.collectionName`),
plus item `link` fields (`fld-link`) and cover-image `title`. The demo
home route is always imported as a real `home` page (hero title on the
page, short nav title separate), for both EN and FA samples. Both
projections (Go `projection.go`, Dart `static_site_generator.dart`) now
consume those fields and the hard-coded `site.name == 'AsanStarter'`
hero synthesis was deleted from both, so setup renames cannot lose the
hero. Theme-static `/images/...` + logo/favicon bytes are resolved from
the selected theme's `static/` files (bundled zip or GitHub-installed
bundle) in `StudioController._resolveStaticSiteMedia` into the one
shared build file map; the fallback generator emits them (SVG-aware
extension handling, theme favicon wins over the generated letter icon),
the native bridge and Web worker stage them (previously `/media/`-only
regexes), and the Go engine seeds `public/` with theme `static/` files
(the embedded build never synced `source/static/` into the output —
found during implementation; this also fixes missing `/fonts/*`).
`OfflineMediaService` gained a theme-static registry so dashboard media
widgets resolve `/images/...` too. Go cover validation was aligned with
Dart (`/media/` + `/images|assets/` incl. `.svg`, `..` rejected) and
site logo/favicon are validated. GitHub import of the official starter
now prompts (theme-only vs. theme + demo data, replacing content) in
`theme_import_dialog.dart` and loads demo data via
`importThemeFromGitHub(loadExampleData:)` → `importThemeExampleData`,
which for AsanStarter uses setup's bilingual
`fetchAsanStarterSamples` (installed-files bilingual fallback when
GitHub is unreachable) instead of the single-language fetch. Existing
`/media/` user-media behavior, merged EN+FA import, offline builds, and
the single shared preview/ZIP/publish file map are unchanged.

Files changed (executor):

- `apps/admin_flutter/lib/models/content_v2.dart` — new optional fields.
- `apps/admin_flutter/lib/services/theme_sample_service.dart` — parser
  preservation + `isAsanStarterRepository`.
- `apps/admin_flutter/lib/services/static_site_generator.dart` —
  fallback: referenced-media incl. logo/favicon/hero, SVG ext, shell
  logo/favicon + nav titles, card dates, headings/eyebrow, generic hero.
- `apps/admin_flutter/lib/services/offline_media_service.dart` —
  theme-static registry.
- `apps/admin_flutter/lib/state/studio_controller.dart` — theme-static
  resolution in `_resolveStaticSiteMedia`; bilingual example loading;
  `loadExampleData` GitHub import.
- `apps/admin_flutter/lib/services/local_hugo_engine_native.dart`,
  `apps/admin_flutter/web/hugo/worker.js` — staging regexes include
  theme-static paths.
- `apps/admin_flutter/lib/widgets/theme_import_dialog.dart`,
  `lib/core/i18n/locales/en.dart`, `lib/core/i18n/locales/fa.dart` —
  confirmed demo-data prompt (+ locales).
- `apps/server_go/engine/localhugo/content.go` — mirrored fields,
  validator alignment, logo/favicon validation.
- `apps/server_go/engine/localhugo/projection.go` — site branding, nav
  titles, heroImage, heading/eyebrow/collection-heading, generic hero.
- `apps/server_go/engine/localhugo/build.go` — seed `public/` with theme
  `static/` files.
- `apps/site/themes/asan-starter/layouts/index.html` (git-ignored staged
  theme copy) — optional `heroImage` in the `hasHomePage` branch; local
  bundled zip rebuilt to match (ignored artifact). Upstream theme-repo
  change remains out of scope.
- Tests: `test/theme_sample_service_test.dart`,
  `test/static_site_generator_test.dart`, `test/offline_preview_test.dart`,
  `apps/server_go/engine/localhugo/build_test.go`.
- Docs: this file, `CONTRIBUTING.md` (Sample content),
  `docs/THEME_CONTRACT_V1.md` (principles 6–7, safe media paths).

Tests run (2026-12-15): `go test ./...` in `apps/server_go` and in
`apps/server_go/engine` — pass (incl. new `TestLocalHugoBuildStarterDemo`
asserting renamed-site hero, branding, `/images/*` + favicon in Hugo
output, about/listing/item content). `flutter analyze --no-fatal-infos`
in `apps/admin_flutter` — pass (70 pre-existing info-level deprecations
from the local SDK, no warnings/errors). Targeted suites
(`theme_sample_service_test`, `static_site_generator_test`,
`offline_preview_test`, `content_v2_test`) — 30/30 pass. Full
`flutter test` — 156/156 pass. Note: this sandbox requires the Flutter
tool to be run via a writable symlink-farm SDK root with
`FLUTTER_ALREADY_LOCKED=true --no-version-check --no-pub`; results above
are from that invocation. `dart format` was not applied (baseline files
are already non-canonical under this SDK; reformatting would create
unrelated churn), `gofmt` clean, `node --check web/hugo/worker.js` ok.

Remaining known gaps vs. the public demo:

- The demo home's split-hero image (`/images/sample-hero.jpg`
  hard-coded in the theme's `hasHomePage: false` template branch) is not
  shown on the Studio home page: the preserved home page renders the
  `hasHomePage: true` hero (title, description, blocks/cards). The
  contract now supports `heroImage` end-to-end if a theme/sample
  provides it; the starter `studio.json` carries no `heroImage` field.
  `sample-hero.jpg` still renders on About and exists in every output.
- The pure-Dart fallback does not emit theme fonts (`/fonts/*`) —
  pre-existing divergence; its own CSS does not reference them. Hugo
  outputs now include fonts/logo/favicon/images.
- Web-wasm end-to-end browser verification
  (`npm run test:web-offline`, `web-bilingual-import.test.mjs`) was not
  run in this sandbox (no built web bundle); Go engine tests cover the
  same `localhugo.Build` used by the worker.

## Executor notes

- Reproduce first: parse `apps/site/themes/asan-starter/assets/studio.json`
  through `ThemeSampleService.parseSample` and diff against demo routes;
  build once via Go engine test fixture and once via `StaticSiteGenerator`
  and list emitted files (expect `/images/*` missing in at least the
  fallback). Record reproduction in this file.
- Prefer the smallest coherent fix: preserve home/hero + logo/favicon
  through parser → `ContentV2` → both projections, resolve theme-static
  `/images/...` assets into the shared build file map on every platform
  (bundled theme zip and GitHub-installed theme alike), and unify the
  GitHub-import example-data path with setup's. Keep platform differences
  at integration boundaries.
