# Proposal: multilingual content management in Asan Studio

**Status:** Approved by maintainer (2026-12-15) — Option C (hybrid)
selected. **Implementation complete (2026-12-15):** P1+P2+P4 (Appendix
A), P3 (Appendix B) and P5 (Appendix C) are implemented and verified in
the working tree (uncommitted at time of writing, per the phase tasks'
no-commit constraint). See "Decision record" at the end.
**Request:** `asan-starter-theme` is a bilingual theme (EN/FA, declared in
its `theme.json: languages: ["en", "fa"]`; demo serves FA under `/fa/` with
an EN/فارسی switcher), but the dashboard cannot manage multilingual
content: there is no per-language editing, so English and Persian pages
cannot be maintained as translations of each other. The maintainer
proposes managing content in the dashboard language itself (edit EN
content in an English dashboard, FA content in a Persian dashboard, Arabic
content if added) and asks for investigation + a design proposal aligned
with Asan Studio. This document supersedes the editor-selection part of
`ISSUE_3_MULTILINGUAL_CONTENT_DESIGN.md` once approved; it adopts that
document's schema/routing/migration analysis.

## Current behavior (verified by lead)

- **Schema:** one site-wide `SiteConfig.language` (free-text field in
  Settings, `settings_screen.dart:492-507`) + site-wide `direction`.
  `PageV2` / `CollectionV2` / `CollectionItemV2` carry no language and no
  translation relationship (`content_v2.dart:813-866` and record classes).
- **Import:** EN and FA samples are merged as unrelated duplicate records;
  non-primary copies get `-fa` suffixes on IDs/slugs
  (`theme_sample_service.dart` `_mergeLanguageSamples`), producing routes
  like `/about-fa/` — not the demo's `/fa/about/`. No pairing is retained.
- **Editing:** pages/collections/items lists and editors show and edit
  every record regardless of origin language. There is no language
  filter, badge, or selector anywhere in the editors. Switching the UI
  locale (`setLocale`, `studio_controller.dart:298-307`) changes only
  dashboard chrome strings; it does not change `site.language` (seeded
  from UI locale once, at setup) and has no effect on editing context.
- **Generation:** the Go projection emits all records in one language
  context (`lang`/`dir` from the single site config, slugs as-is) and
  writes identical bytes to `studio.json` and `studio.fa.json`
  (`projection.go` `StageHugoWorkspace`). The theme's language switcher
  (Hugo `.Translations` in `baseof.html`) therefore never activates in
  Studio builds; it only works on the demo, which is built as a true Hugo
  multilingual site. Demo parity for FA (`/fa/...`, per-language nav,
  `lang="fa" dir="rtl"` on FA routes, root = EN) is currently impossible.

## Options considered

### A. Independent content-language picker (ISSUE_3 doc as written)

Schema/routing below, plus a picker that is fully independent of UI locale.
Correct long-term semantics, but the most new UI (picker, statuses,
create-translation flow on every list/editor), and the picker ignores the
strong signal of which dashboard language the user is currently working in.

### B. Content language bound to dashboard UI locale (maintainer suggestion)

Editors filter/edit records of the current UI language; switching the
dashboard to فارسی shows/edits Persian content, English dashboard shows
English content, etc. No picker UI.

Problems found in investigation:

1. **UI locales ≠ site content languages.** After the full-translation
   issue, the dashboard offers 24 UI languages, while a site typically has
   1–2 content languages (AsanStarter: en+fa). The reporter's own current
   setup — Arabic dashboard, EN/FA site — would show *no editable content*
   under a strict binding, forcing a full chrome switch to فارسی just to
   fix a Persian typo (and switching every menu/label away from Arabic).
2. **Different intents conflated:** choosing the language you read menus in
   is not the same decision as choosing which translation you are editing.
3. **It saves little:** B still requires the entire schema change
   (per-record language + group identity, enabled languages in Settings),
   import pairing, migration, and `/fa/` generation routing. The picker
   is a small part of the total work.
4. A site could legitimately need a content language outside the
   dashboard registry (any BCP 47 tag); binding to UI locale forbids it.

### C. Hybrid (recommended)

Adopt A's schema, settings, import pairing, migration, and generation
routing in full, but make the editor's **initial** content-language
selection follow the UI locale **when that locale is one of the site's
enabled content languages** (otherwise fall back to the site default
language). A visible picker in the pages/collections/items lists lets the
user override the editing language for the session without changing the
dashboard chrome. This gives the simple behavior the maintainer wants
(open Persian dashboard → edit Persian pages) while surviving the
Arabic-dashboard/EN+FA-site case, and keeps content language a site
property rather than a UI property.

## Recommended design (Option C), phased

**P1 — Schema.** Site gains a default content language plus an enabled
languages list (BCP 47); today's single `site.language` maps to the default
(backward-compatible read/write; old files migrate transparently: untagged
records = default language, group key = own ID). Each page/collection/item
variant carries `language` and a stable `translationGroupId` independent of
slug/label. Collection *structure* (field IDs/types/layout) is shared
across variants; each variant localizes name, slug, field labels,
categories, and its items' titles/descriptions/values. Media bytes stay
one shared library; localized references keep per-language alt/title.
Direction is inferred per language (RTL set: fa, ar, ur, he, …) with the
existing site direction as the default-language value. Validation rejects
duplicate variants (same group + language) and invalid tags.

**P2 — Import pairing.** AsanStarter EN/FA samples are paired by source
route/item identity (`/about/` ↔ `/about/`, project items by slug +
collection), producing variants under one group key — no `-fa` manufactured
IDs/slugs. Shared `/images/...` media is seeded once. (Builds on the
demo-loading issue's importer fixes; sequences after it.)

**P3 — Settings + editors.** Settings replaces the free-text
"site content language" field with a content-languages section (default
language + enabled set). Lists/editors get the language picker described
above: defaulting rule = UI locale if enabled, else site default; manual
override persists for the session. A translation group row shows missing
translations; "create translation" starts an empty variant of that group
in the chosen language. All save/delete/validation paths resolve
`(group, language)` first. New strings go through localization per the
full-translation issue.

**P4 — Generation (Go/Hugo projection only).** Default language at root
(`/about/`), other languages under `/<tag>/` (`/fa/about/`) including
collection pagination; per-route `<html lang>`/`dir`; navigation built from
that language's published variants; alternate-language links only when a
paired published variant exists. This makes Studio output match the demo
structure (EN root, FA under `/fa/`, working EN/فارسی switcher) and keeps
preview/ZIP/publish on the same file map. Sequenced after the
Pure-Dart-renderer removal so routing is implemented once, in Go.

**P5 — Migration review.** For already-imported merged samples, propose
pairings from the deterministic `-en`/`-fa` ID/slug pattern (incl.
collection pairing) for user confirmation; never auto-link ambiguous
pairs. Old default-language URLs are preserved by construction in P4.

## Decisions requested from maintainer

1. **Direction:** approve Option C (hybrid), B (strict UI binding), or
   A (fully independent picker)?
2. **Default-language root rule:** default language served at `/`,
   non-default under `/<tag>/` (matches demo: EN root, FA at `/fa/`) —
   confirm, or should FA be root for a FA-default site (it is, under this
   rule: default = whatever the site chooses; a FA-default site serves FA
   at root and EN at `/en/`)?
3. **Collection schema sharing (v1):** one shared field structure per
   collection across languages (per ISSUE_3 recommendation) — confirm.

## Decision record (2026-12-15)

- **Direction:** Option C (hybrid) approved by the maintainer: full
  schema/settings/pairing/migration/routing per P1–P5, with the editor's
  initial content language following the UI locale when enabled (else the
  site default), plus an independent session picker that does not change
  dashboard chrome.
- **Root rule (§ Decisions #2):** site default language at `/`, other
  languages under `/<tag>/` (demo parity: FA-default site serves FA at root
  and EN at `/en/`).
- **Collection schema (§ Decisions #3):** shared field structure across
  language variants in v1; variants localize labels/categories/content.

## Out of scope for this proposal

- Per-language media libraries, machine translation of content, and
  per-field language divergence beyond P1's localization list.
- Changing the dashboard UI locale registry or the single-language Hugo
  output for single-language sites (must remain byte-stable in paths).

## Appendix A — Implementation record: #26-A (P1 + P2 + P4)

Implemented 2026-12-15 (executor task #26-A). P3 (settings/editors UI) and
P5 (legacy migration review) are **not** in this task; records continue to
list/edit as today.

### P1 schema (Dart `content_v2.dart`, mirrored in Go `content.go`)

- `SiteConfig`: legacy `language` remains the stored default-language
  field. Reads: `defaultLanguage` wins over legacy `language` when both
  exist. Writes: `language` (= default), `defaultLanguage`, and
  `enabledLanguages` (effective list) together, so pre-P4 readers (Go
  projection of older builds, backups, theme contract) keep working.
  Absent `enabledLanguages` resolves to `[default]` via
  `effectiveEnabledLanguages` — old single-language files load with
  unchanged behavior and paths. Tags are normalized on read
  (`EN_us` → `en-US`, `zh-hant-tw` → `zh-Hant-TW`).
- `PageV2` / `CollectionV2` / `CollectionItemV2`: new `language`
  (empty = site default) and `translationGroupId` (empty = own id),
  JSON round-trip (written only when non-empty), `copyWith` support,
  `resolvedTranslationGroupId` getter. Go structs mirror both fields
  (`omitempty`) so the engine round-trips/reads them without loss.
- Migration-on-read in `ContentV2.fromJson`: untagged records get
  `language = site default`, `translationGroupId = own id`. Standalone
  record `fromJson` keeps raw values; resolution helpers
  (`resolveLanguageTag`, `resolveTranslationGroup`) are shared.
- `directionForLanguage(tag)` (Dart) / `DirectionForLanguage` (Go):
  explicit 4-letter script subtag wins (Arab/Hebr/Thaa/Nkoo/Syrc = rtl,
  e.g. `az-Arab` rtl vs `az-Latn` ltr); otherwise primary subtag
  (ar/fa/ur/he/ps/sd/ug/ckb/dv/prs/pnb = rtl). Unknown/empty = ltr.
- `validateContentV2` / `ValidateContentV2`: light BCP 47 shape check
  (`^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$`); rejects malformed site/record
  tags, duplicate enabled tags, default not in enabled list, record
  language not enabled, and duplicate `(translationGroupId, language)`
  variants (per record type). Duplicate-path checks are language-scoped
  (default at root `/slug/`, others `/<tag>/slug/`); a page/collection
  slug equal to a non-default enabled tag is rejected (would shadow that
  language's home). New Dart validation messages are plain literals (no
  new locale keys in P1; localization belongs to P3).
- Collection field ids (`fld-categories`/`fld-date`/`fld-body`/…) stay
  stable across variants — untouched by P1/P2.

### P2 import pairing (`theme_sample_service.dart`)

`_mergeLanguageSamples` reworked. Primary sample = the one matching
`targetLang` (unchanged rule); it becomes the site default, and the
merged `enabledLanguages` = `[default, ...other sample languages]`.

- **Pairing keys:** pages by slug (incl. `home`); collections by listing
  route (`routeBase`, fallback slug); items by slug within the paired
  collection.
- **Groups:** paired variants share `translationGroupId` = primary
  variant's record id. A pre-set group on a native bilingual sample wins.
  Unpaired records keep their own group.
- **Ids:** stay unique. The `-<lang>` suffix is applied only when the
  non-primary record's id would collide with an existing one (parser
  ids are deterministic per sample, so demo imports still get
  `page-home-fa` / `col-projects-fa` style ids).
- **Slugs (decided rule):** stored variant slugs carry **no** language
  suffix (`routeBase` likewise unchanged). Generation prefixes (P4).
- **References rewritten at import:** non-primary items'
  `collectionId` → variant collection id; non-primary pages'
  `collectionView` block `collectionId`/`itemId` → variant ids.
- **Language tags:** from each sample's `site.language`
  (`defaultLanguage`), set on every merged record, primary included.
  The Contract-v1 parser also tags records at parse time, so
  single-sample imports (`fetchSampleFromGitHub`) are tagged too.
- **Media:** shared `/images/...` references stay per-variant with
  localized alt/title; no media records/bytes are duplicated (starter
  merge test asserts same src, different localized alt).

Slug-consumer audit (everything that assumed `-fa` suffixes or global
slug uniqueness):

- **Updated:** `theme_sample_service_test.dart` merge expectation
  (`home-fa` slug → paired `home` in fa, shared group);
  `validateContentV2` path uniqueness → language-scoped;
  `ContentMutations.createPage` uniqueness → same-language only (new
  pages are default-language until P3);
  `StudioController` AI page/collection slug-uniqueness checks →
  same-language only (AI-created records are default-language).
- **Verified unaffected:** publishers `rewriteSubpathLinks` (generic
  root-absolute href rewriting; `/fa/...` passes through);
  `ContentMutations.createItem` (already scoped by `collectionId`, and
  each language variant is its own collection record); category slug
  uniqueness (scoped within a field); analytics search (substring match
  only); backup/offline JSON (generic).
- **Left for P3 (documented):** editor/list slug editing and
  create-translation flows; `StudioController` AI *section* matching by
  collection slug (line ~2477 in the pre-P1 tree) still matches the
  first collection with that slug regardless of language — resolve
  `(group, language)` there when the picker lands. `createCollection`
  has no slug-uniqueness check today (validation catches collisions);
  language-scoped creation belongs to P3.

### P4 generation (Go `projection.go` staging; no Dart renderer)

Design: **true Hugo multilingual staging, gated on
`len(effectiveEnabledLanguages) > 1`.**

- **Single-language sites: staging and output byte-identical to today**
  (no `languages` config injected, same content filenames, same
  `studio.json`/`studio.fa.json` bytes, no `translationKey` front
  matter). All pre-existing Go tests pass unmodified, incl. the Sara
  sample and starter-demo path assertions.
- **Multilingual staging:**
  - Generated `hugo.json`: theme JSON config merged (theme settings
    preserved) + `languages` (weight-ordered, lower-cased tags),
    `defaultContentLanguage`, `defaultContentLanguageInSubdir: false`.
    Non-JSON theme configs can't be merged safely: the staged copy is
    removed and starter-equivalent defaults are generated (documented
    limitation; bundled themes ship JSON).
  - Content files get `.<tag>` filename suffixes (`about.fa.md`,
    `_index.fa.md`, `<slug>-page-2.fa.md`), prefixed `routeKey`/`url`
    front matter, and `translationKey` = translation group (collection
    listings: `group-page-<n>`), so Hugo links paired variants and the
    theme's `.Translations` switcher works unchanged.
  - Per-language studio data assets: `studio.<tag>.json` for every
    language, plus `studio.json` = default language and
    `studio.fa.json` = fa data (when fa is enabled). The fa asset is
    selected by the existing template via per-language
    `params.studioSampleLang = "fa"` in the generated config — with
    exactly two languages both slots are covered without template
    changes.
- **Projection:** per-language subset projection (records filtered by
  resolved language; items drop with a missing collection variant).
  Default language at root, others under `/<tag>/` — pages, home,
  collection listings + pagination, items, prev/next/back hrefs,
  collection-view cards, and item `link` fields (local hrefs prefixed
  unless already prefixed). Nav is built from that language's variants
  (`navTitle` respected); nav slugs carry the demo-style prefix
  (`fa/about`) so current `/%s/` template hrefs resolve in-language.
  `site.language`/`site.direction` are per-language (default language
  keeps the explicit site direction; others infer from tag). Routes
  with a published paired variant get `translations: [{language, url}]`;
  unpaired routes (missing variant) are omitted from that language's
  nav/output and advertise no alternates. A synthesized home/fallback
  is still produced per enabled language (site chrome, as single-lang).
- **Verified end-to-end** by `TestMultilingualBuild` with the current
  (staged, untracked) asan-starter templates: EN at `/` with
  `lang="en"`, FA at `/fa/` with `lang="fa" dir="rtl"`, localized nav
  hrefs, working EN/فارسی switcher links to the paired route, `/fa/`
  pagination, and no `/fa/contact/` for the unpaired page.

### Tracked-vs-upstream template findings

**No file under `apps/site/themes/` is git-tracked in this checkout**
(`git ls-files apps/site/` = `go.mod`, `templates.go` only; the whole
themes tree is git-ignored and regenerated from the separate theme
repositories). The task premise that `layouts/index.html` is tracked
does not hold here, so **no template files were edited** (per scope:
tracked files only; never staged assets). Everything above works with
the current templates for the en+fa two-language case. Precise upstream
(asan-starter-theme / atelier) changes needed beyond that:

1. `layouts/partials/studio-data.html`: select the data resource by
   `.Site.Language.Lang` (e.g. `resources.Get (printf "studio.%s.json"
   .Language.Lang)`, falling back to `studio.json`) instead of the
   `studioSampleLang == "fa"` two-slot logic. Required for sites with
   **>2 content languages**, or a non-fa second language (e.g. en+ar:
   ar pages would load the default `studio.json` slot today — routes
   still generate in-language, but nav/copy would be the default
   language's). Staging already writes `studio.<tag>.json` for every
   language, so this is a drop-in template change.
2. `layouts/_default/baseof.html`: `$isFa` hardcodes `"fa"` for chrome
   strings (menu labels, footer, theme-toggle text). Generalize to a
   per-language string table keyed by `.Site.Language.Lang` / `dir` for
   languages beyond en/fa. (Verified: `partialCached
   "studio-data.html"` already caches per language under Hugo
   multilingual — fa pages rendered fa data in tests — so no cache-key
   change is needed.)
3. Region-tagged languages (`en-US`): Hugo language keys/filename
   suffixes use the full lower-cased tag (`.<tag>.md`); verify Hugo's
   language-segment parsing for hyphenated tags upstream before
   marketing region variants, or normalize site languages to primary
   subtags in P3 settings.

### Tests (exact counts)

- Dart new/updated: `content_v2_test.dart` +5 (tag normalize/validity/
  direction, legacy migration-on-read, `defaultLanguage` read precedence,
  bilingual round-trip, duplicate-variant/bad-config validation);
  `theme_sample_service_test.dart` +1 fa-target pairing test and the
  rewritten bilingual-merge assertions (shared groups, suffix-free
  slugs, stable field ids, shared media src).
- Go new: `TestMultilingualProjection`, `TestMultilingualBuild`,
  `TestSingleLanguageProjectionUnchanged`, `TestMultilingualValidation`
  in `build_test.go`.
- Runs: targeted Dart files 27/27 pass; **full `flutter test`: 176/176
  pass**; `flutter analyze --no-fatal-infos`: no errors/warnings (72
  pre-existing info-level deprecation notices, none new after one
  `const` fix); **`go test ./...` in `apps/server_go/engine`: all pass**
  (existing + 4 new tests).

### Remaining gaps / hooks for P3 and P5

- **P3:** settings UI for default+enabled languages (replace free-text
  `site.language`); editor picker (initial selection = UI locale when
  enabled, else site default; session override); create-translation
  flow; missing-variant badges; resolve `(group, language)` in
  save/delete/validation paths, AI section matching, and slug-editing
  uniqueness; localize the new P1 validation messages (currently plain
  literals) and the Go-side equivalents lag behind Dart by design
  (first-error style).
- **P5:** legacy merged samples (records with `-fa` slugs/ids, all
  untagged → they load as default-language and keep today's paths until
  migration). Migration review can pair deterministically from the
  `-en`/`-fa` id/slug pattern + collection pairing; after pairing,
  slugs must drop the suffix (P4 then moves them under `/fa/` — old
  `/about-fa/` URLs will need the alias/redirect decision from ISSUE_3).
- **Known v1 limits:** collection *structure* shared across variants
  (labels/categories localize; field types don't diverge); items whose
  `collectionId` points at another language's collection variant are
  dropped from that language's projection (import pairing rewrites
  this; hand-edited records are P3's problem); >2 languages and
  non-fa second languages need upstream template change #1 above for
  correct per-language nav/copy in the starter theme.

## Appendix B — Implementation record: #26-B (P3 settings + editors)

Implemented 2026-12-15 (executor task #26-B). P5 (legacy migration
review) is **not** in this task. Generation/routing from phase A and
templates are untouched; no Go work.

### Editing-language resolution rule (Option C, as implemented)

`StudioController.editingLanguage` (pure helper
`resolveEditingLanguageFor` in `studio_controller.dart`):

1. **Manual picker override** (`setEditingLanguage(tag)`, session-only,
   never persisted to `OfflineStore`) when it is still in
   `enabledLanguages` — wins over everything and **persists across UI
   locale switches** until changed/cleared. Any picker selection sets
   the override (there is no "follow UI" picker item in v1; clearing
   is programmatic via `setEditingLanguage(null)`).
2. Otherwise the **UI locale** when enabled: exact tag match, else the
   enabled tag sharing its primary subtag (UI `en` → enabled `en-US`).
3. Otherwise the **site default language** (first enabled tag only if
   the stored default is not enabled, which validation rejects).

Switching the UI locale therefore re-resolves the editing language
only when no manual override is set. The override is pruned in
`updateSiteConfig` when the enabled set no longer contains it (and
ignored by the getter meanwhile). With no site loaded the getter falls
back to the UI locale code. The picker lives in the pages, collections,
and collection-items lists (`EditingLanguagePicker`, hidden for
single-language sites) and never changes dashboard chrome.

### Settings content-languages section

The free-text site-language field in `settings_screen.dart` is replaced
by a "Content Languages" card (direction dropdown stays in Site
Identity as the **default language's** per-site direction; changing
the default does not auto-change it):

- **Default language** dropdown over the currently enabled languages
  (enable a language via chips first, then make it default).
- **Enabled languages** filter chips: the 24 `StudioLocaleRegistry`
  codes plus any non-registry tags already on the site (preserved and
  manageable). **v1 is registry-based: creating new custom BCP 47 tags
  is deferred** (stated in the UI hint `settings.contentLangsHint`).
- Rules are enforced in `StudioController.updateContentLanguages`
  (returns a localized error or null): default ∈ enabled always;
  removing the default / enabling nothing is blocked
  (`settings.contentLangDisableBlockedDefault`); disabling a language
  that still has record variants is **blocked** with the language and
  variant count (`settings.contentLangDisableBlockedRecords`) — no
  silent data loss, and the settings UI also shows the message inline.
  Default/enabled changes never rename or re-slug any record.

### Lists, missing translations, create-translation flow

Pages and collections lists group records by
`resolvedTranslationGroupId` (one row per group): the editing-language
variant when present, else the default-language variant (else first)
flagged with `MissingTranslationBadge` ("Missing translation: {tag}")
and a "Create Translation" action (`create_page_translation_<group>` /
`create_collection_translation_<group>` keys). The items list resolves
the routed collection to its group's editing-language variant; when
missing it shows the badge + create action for the collection itself,
and once the variant exists it lists per-item missing rows
(`create_item_translation_<group>`) under the target collection.
"Add item" creates in the target (editing-language) collection variant.

`createPageTranslation` / `createCollectionTranslation` /
`createItemTranslation` on the controller create an **empty variant**
(same group, `language` = editing language, slug copied from the
source as an editable draft, unpublished; page title/content empty,
collection name/labels/category names empty with field ids/types kept
shared, item title/values empty via `defaultValuesForFields`) and the
UI opens its editor. They return null when the `(group, language)`
variant already exists (duplicates impossible via UI), the source is
missing, or (items) the target collection variant does not exist yet;
the source record is never modified. New records from the lists are
tagged with the editing language (`createPage`/`createCollection`) or
their collection variant's language (`createItem`); default-language
records keep the legacy empty tag. All save/delete/validation paths
stay ID-based on the exact variant (verified in
`content_mutations.dart` — unchanged).

### Editors and AI matching

Editors resolve through the group:
`resolvePageForEditing` / `resolveCollectionForEditing` /
`resolveItemForEditing` return the editing-language variant of the
opened record's group, falling back to the record itself. Title,
description/excerpt, plain-text, link-label, and collection-name
fields set `textDirection` from `directionForLanguage(resolved variant
language)`; `RichDocumentEditor` gained an optional `languageTag`
(same rule inside the Quill editor, site direction otherwise). Slug
fields stay LTR. The page editor's collection-view picker offers
page-language variants first (the currently referenced variant stays
selectable). AI: in `createPageWithAi` the existing-collections
context and the `collectionView` section slug/name match are now
scoped to `editingLanguage` (Appendix A audit hook); AI-created
records remain site-default language (phase A behavior, unchanged).

### Validation localization

The 8 plain-English P1 literals in `validateContentV2` now use
`val.*` keys via `l10n.tf`/`l10n.t` (`val.defaultLangInvalid`,
`val.contentLangInvalid`, `val.duplicateContentLang`,
`val.defaultLangNotEnabled`, `val.recordLangInvalid`,
`val.recordLangNotEnabled`, `val.duplicateVariant`,
`val.slugCollidesLangPrefix`). Total additions: **18 keys** (8
validation + 7 `settings.contentLangs*`/`defaultContentLang`/
`enabledContentLangs`/`contentLangDisableBlocked*` + 3
`contentLang.*`), translated in en + fa + all 22 world locales.
Runtime `enStrings.length` measured **727 before → 745 after**
(+18; the task brief's "current 736" figure does not match the
measured runtime count — the +18 delta and identical key sets ×24 are
what the completeness test enforces, and it stays green).

### Tests (exact counts)

New `test/multilingual_editing_test.dart` (**11 tests**): pure
resolver (UI fa + enabled[en,fa] → fa; UI ar + enabled[en,fa] →
default; primary-subtag and override cases); controller resolution +
override persistence across `setLocale`; settings rules (default
removal blocked, disable-with-records blocked with tag, change-default
keeps slugs/titles, default ∈ enabled invariant); create-translation
(page/collection/item: group/slug/empty content, field ids shared,
no-duplicate nulls, item-before-collection null, source untouched);
new-record language tagging; validation localization (en vs fa
message); widget tests for pages filtering + badge + create flow
(+ navigation to the new variant's editor), picker override without
chrome change, collections/items missing-collection → missing-item
flow, and settings chip-disable blocked in the UI. (A standalone
`PageEditorScreen` widget test was dropped: pumping it outside the
dashboard shell overflows the Quill toolbar in an unbounded scroll
view; editor resolution is covered by the `resolve*ForEditing` unit
assertions plus the navigation-target assertion.)

Runs: new file **11/11 pass**; **full `flutter test`: 187/187 pass**
(176 phase-A baseline + 11 new); `flutter analyze --no-fatal-infos`:
no errors/warnings (78 info-level deprecation notices — the
pre-existing per-file material-import pattern, incl. the new picker
and test files). No Go files touched.

### Remaining gaps for P5 / later

- **P5 legacy migration review** (unchanged, separate task): pairing
  `-fa`-suffixed merged samples, slug suffix removal, alias/redirect
  decision for old `/about-fa/` URLs.
- Picker has no "follow UI locale" item in v1 (override set on any
  selection; programmatic clear only).
- Slug uniqueness on list-create follows editing language only via
  validation (mutations still dedupe against the default language);
  a colliding slug surfaces as a validation error in the editor.
- Custom BCP 47 tag creation in Settings (deferred above); region-tag
  generation caveat from Appendix A still applies upstream.
- `settings.siteContentLang` / `langCodeHelp*` locale keys are now
  unused by the UI but retained in all locales (harmless; removal is a
  separate 24-file cleanup if desired).

## Appendix C — Implementation record: #26-C (P5 legacy migration review)

Implemented 2026-12-15 (executor task #26-C). With P5, issue #26's
P1–P5 are all implemented (proposal status updated above). No Go files
were touched; generation routing from phase A is unchanged, and nothing
is auto-applied on load.

### Detection (`lib/services/legacy_translation_migration.dart`)

Pure functions over `ContentV2` — no persistence, no `BuildContext`:
`detectLegacyTranslationPairs(content)` returns a deterministic proposal
list (pages, then collections, then items; each sorted by secondary id),
and `applyLegacyTranslationPairs(content, pairs, confirmedKeys)` returns
either the transformed content or the validation issues (nothing is
written by the caller on failure).

- **Secondary candidate:** a legacy-untagged record (resolved language
  == site default and resolved group == own id — exactly the
  migration-on-read shape of pre-phase-A records) whose id and/or slug
  (collections: also `routeBase`) ends with `-<tag>`. `<tag>` must be a
  *known* suffix: a `StudioLocaleRegistry` code, an enabled content
  language, or the primary subtag of an enabled tag. Matching tries the
  longest candidate first (`about-en-us` strips `en-US`, not `en`) and
  strips exactly one suffix. A primary-only suffix resolves to the
  unique enabled tag sharing that primary when there is exactly one
  (`-pt` on a `pt-BR` site detects `pt-BR`); several enabled tags
  sharing the primary mark the proposal ambiguous.
- **Base counterpart required:** the primary must be a legacy-untagged
  record whose id equals the id base or whose slug (collections: slug
  or `routeBase`) equals the slug base. No counterpart ⇒ no proposal —
  a bare language-like suffix (e.g. an unpaired `orphan-fa` page) is
  never suggested, and already-tagged/grouped records on either side
  exclude the pair entirely (phase-A/B content is never rewritten).
- **Items:** only proposed inside a paired collection group — the
  secondary item must sit in the secondary collection of a collection
  proposal and its counterpart in that proposal's primary collection.
  Item identity is `(collection, slug)`, so without the collection
  pairing an item match would be guesswork.
- **Primary choice:** the id-base match wins when present (ids are the
  stable identity), else the first candidate sorted by id;
  `candidatePrimaryIds` records every candidate considered.

### Ambiguity rules (never auto-selected)

A proposal is `isAmbiguous` with stable reason codes when any of these
hold: `multiplePrimaryCandidates` (more than one base counterpart);
`idBaseMismatch` / `slugBaseMismatch` / `routeBaseBaseMismatch` (id and
slug bases point at different or missing records);
`conflictingSuffixTags` (id/slug/routeBase suffixes disagree);
`detectedLanguageIsDefault` (suffix == default language, so linking
would duplicate the default variant); `multipleEnabledTagsForPrimary`;
`primaryIsLegacySecondary` (chain — the primary is itself a legacy
secondary, e.g. `about-fa-fa`); `duplicateSecondaryForPrimary` (two
secondaries claim the same primary in the same language). The review UI
shows one generic localized warning for all codes (`migration.
ambiguousBadge` / `migration.ambiguousHint`); confirming an ambiguous
pair is allowed but still goes through full validation at apply time.

### Review UI (Settings → Content Languages)

A "Review legacy translations ({count})" button (`legacy_migration_
review_btn`, plus an explanatory hint) appears in the Content Languages
card **only when proposals exist**; detection is recomputed read-only on
each Settings build (content is ≤500 records). The dialog
(`legacy_translation_migration_dialog.dart`) groups pairs by
pages/collections/items (reusing the existing `pages.title` /
`collections.title` / `collections.itemsTitle` keys), showing primary
label, secondary label, old → new address (`/about-fa/ → /fa/about/`),
and the detected language label. **Safe default:** unambiguous pairs
start checked, ambiguous pairs start unchecked and marked "Needs
review". Apply is disabled with nothing selected; on validation
failure the dialog stays open showing the localized error
(`migration.applyFailed` + the issue message) and the controller writes
nothing. `StudioController.legacyMigrationDetection` /
`applyLegacyMigration` are thin wrappers: detect, run the pure apply,
`_updateContent` only on success, record a `migrate` activity.

### Apply transformation

Per confirmed pair: secondary gets `language = detected tag`,
`translationGroupId = primary's resolved group` (chains follow to the
root primary), and slug/`routeBase` lose exactly the one detected
suffix. Primary gets its resolved language made explicit and
`translationGroupId = its own id`. **Record ids never change** (stable
references/backups; suffixed ids like `page-about-fa` remain as keys).
Rewiring, scoped to records in confirmed pairs: items' `collectionId`
resolves to the same-language variant inside the paired collection
group — a confirmed item with no same-language collection variant
fails the whole apply instead of silently vanishing from generated
output; pages' `collectionView` blocks resolve both `collectionId` and
`itemId` to the variant matching the **page's** language (dangling
references are left as-is). `enabledLanguages` gains every confirmed
detected tag (normalized). Titles, content, and non-`collectionView`
blocks are untouched; unselected pairs keep their exact stored form.
The transformed `ContentV2` must pass `validateContentV2` (duplicate
variants/paths, enabled languages) before the controller accepts it.

### URL change and the alias decision

Migrated non-default pages move `/about-fa/` → `/fa/about/` (collections
and items likewise under their language prefix). The dialog states this
plainly (`migration.dialogDesc`): old suffixed addresses stop working
and **no redirects are created**. No Go change was made, deliberately:
Hugo front-matter `aliases` in staging would be trivial to emit *if*
migration provenance were available at build time, but after apply the
stored content is indistinguishable from natively authored variants —
and ids cannot carry the signal, because phase-A pairing kept suffixed
ids only on collision while slugs were already suffix-free
(`page-home-fa` at `/fa/home/` never had a `/home-fa/` URL). Deriving
aliases from id suffixes in the Go projection would therefore emit
spurious redirects and could collide with real default-language slugs.
Proper aliases need new stored schema (e.g. a per-record legacy-alias
list mirrored Dart↔Go with validation), which this task explicitly
defers; that is the documented follow-up hook if old-URL redirects are
wanted later. Single-language output remains byte-stable because
nothing in staging changed.

### Localization (11 new keys × 24 locales)

`migration.reviewButton` / `reviewHint` / `dialogTitle` / `dialogDesc` /
`ambiguousBadge` / `ambiguousHint` / `applyButton` / `applyFailed` /
`appliedSuccess` / `collectionLangMismatch` / `logApplied`, translated
in en + fa + all 22 world locales (placeholders `{count}` / `{error}`
preserved). Runtime `enStrings.length` measured **745 before → 756
after** (+11); the completeness test stays green with identical key
sets.

### Tests (exact counts)

New `test/legacy_translation_migration_test.dart` (**19 tests**):
detection (paired page/collection/items with paths; unpaired suffix
ignored; already-tagged secondary and already-grouped primary ignored;
multiple-candidate and id/slug-disagreement ambiguity; detected ==
default; item without paired collection ignored; `-pt` → `pt-BR`
resolution; chain flagging; migration-on-read JSON fixture); apply
(full tags/groups/slugs/rewiring both directions/enabled languages,
id stability, input immutability; unselected pairs untouched; duplicate
-variant collision fails; item-without-collection-pair fails
atomically; empty confirmation is identity); controller (success
updates content, failure writes nothing, enabled set unchanged on
failure); widget flow (Settings entry visible → dialog with ambiguous
unchecked/unambiguous checked → apply → content migrated + success
message → editing-language picker lists `fa` and the pages list shows
the `fa` variant; entry hidden when no proposals). A standalone
dialog-error widget test is covered indirectly: the failure semantics
are asserted at controller level and the dialog renders the returned
error verbatim.

Runs: new file **19/19 pass**; **full `flutter test`: 206/206 pass**
(187 phase-B baseline + 19 new); `flutter analyze --no-fatal-infos`:
no errors/warnings (83 info-level deprecation notices — the
pre-existing per-file material-import pattern, including the two new
files). Runs used the farm SDK
(`HOME=/tmp/flutter-home PUB_CACHE=/home/arash/.pub-cache
/tmp/flutter-farm/bin/flutter test --no-pub`, after one offline
`pub get`). No Go files touched, so no engine tests were needed.

### Remaining gaps / hooks

- **Aliases for old suffixed URLs** (above): needs a stored-schema
  decision (per-record legacy aliases, Dart↔Go mirror, validation
  against path collisions) — the only P5 item consciously deferred.
- A confirmed item whose collection pair is left unchecked fails the
  whole apply with a localized explanation (link the collection pair
  too); page `collectionView` references with no same-language variant
  are left pointing at the referenced record rather than failing.
- Double-suffixed chain data (`about-fa-fa`) is flagged ambiguous;
  confirming both chain links normally fails validation safely
  (duplicate variant) and writes nothing.
- Detection re-runs on every Settings build while content is loaded;
  trivial at current record limits, but a cached detection would be
  needed if record caps grow.
- Upstream theme follow-ups from Appendix A (per-language studio data
  selection for >2 languages / non-fa second language, `baseof.html`
  chrome generalization, region-tag verification) remain upstream
  template work, outside #26's Dart/Go scope.
