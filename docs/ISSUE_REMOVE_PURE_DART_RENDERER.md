# Issue: Remove the Pure-Dart fallback renderer — embedded Hugo is the only renderer

**Status:** ✅ Closed by lead (2026-12-15) — verified: zero
StaticSiteGenerator/usingPureDartFallback references in lib/test, 736
identical keys × 24 locales, full flutter test 169/169. GitHub #25.
(implemented — decision
made by lead (maintainer request); implemented after
`ISSUE_ASAN_STARTER_DEMO_LOADING.md` landed (shared files:
`static_site_generator.dart`, `studio_controller.dart` build path).
**Maintainer direction:** Asan Studio's Hugo engine works on all supported
platforms; rendering, preview, and build must use it exclusively. The
Pure-Dart renderer should no longer be used.

## Why the fallback existed (lead investigation)

The Pure-Dart renderer (`StaticSiteGenerator.generate`,
`apps/admin_flutter/lib/services/static_site_generator.dart`) is a safety
net, not a second design target:

- `_buildStaticSiteFiles` (`studio_controller.dart:1444-1450`) uses Hugo
  files when `buildWithLocalHugo` returns non-null, otherwise silently
  substitutes `StaticSiteGenerator.generate(...)` and sets
  `_usingPureDartFallback`, which Settings surfaces as the warning banner
  «رندر جایگزین Pure Dart فعال است» (`preview.usingFallback`,
  `theme_settings_panel.dart:391-397`).
- `buildWithLocalHugo` returns null exactly when the engine binary is
  unavailable: native — `FLUTTER_TEST` env or `_openLibrary() == null`
  (dev `flutter run` desktop builds without the manually copied
  `libasan_hugo.so`/`.dll`/`.dylib` next to the executable); web — any
  wasm/worker load or build exception is swallowed to null
  (`local_hugo_engine_web.dart:51-53`); stub conditional-import platform —
  always null. Hugo *build errors* on native throw instead of falling back.
- It guaranteed preview/ZIP/publish kept working offline on every platform
  before per-platform engine packaging was complete, and it is the renderer
  exercised by widget tests (`FLUTTER_TEST` forces the null path).

## Why it must go (decision rationale)

1. **It is a second renderer with its own templates.** Contract-v1 themes
   are Hugo themes; only Hugo executes their layouts/partials faithfully.
   The Dart generator emits look-alike HTML that drifts from theme output —
   the same class of symptom as the demo-loading issue (preview ≠ demo,
   theme `/images/...` assets never emitted by the fallback).
2. **Duplicated projection logic** must be maintained twice (Dart
   `static_site_generator.dart` vs Go `projection.go`), doubling the cost
   of every contract change.
3. **Silent divergence is worst for non-technical users:** the app appears
   to work while producing a different site than the selected theme
   defines; a warning banner in Settings is not an adequate safeguard.
4. **The engine is buildable and bundled for every supported platform:**
   `tool/build_hugo_engine.sh` covers `web` (wasm), `android`
   (arm64-v8a/x86_64/armeabi-v7a), `desktop` (linux/macos/windows), and
   `ios` (iphoneos arm64 via macOS+Xcode); `.github/workflows/release.yml`
   already copies the library into release bundles on all desktop targets
   (lines 401-403, 473, 524-527) and Android jniLibs; Web ships
   `web/hugo/engine.wasm`.

## Decision

Embedded Hugo (Go) is the **sole** renderer for preview, ZIP export,
publishing, and AI theme validation. When the engine is unavailable the app
must fail loudly with a clear, localized error (engine missing/failed to
load + remediation hint), never render with a substitute template engine.

Kept (not renderers): `collectReferencedMedia` (media-bytes gathering for
Hugo staging — move/rename if the host class is deleted; it is used by
`_resolveStaticSiteMedia` and tests), `PureDartZip` (zip codec, unrelated),
native `_scanRepoHugoThemes` dev theme discovery (discovery ≠ rendering).

## Acceptance criteria

1. No production path calls `StaticSiteGenerator.generate` (or any Dart
   HTML renderer). `_buildStaticSiteFiles` uses Hugo files only; null/error
   from `buildWithLocalHugo` becomes a user-visible localized error via the
   existing busy/error plumbing, with no partial file map cached.
2. Settings banner `preview.usingFallback` and the `usingPureDartFallback`
   flag/plumbing are removed; replaced (where needed) by the engine-error
   message key(s) in `en`+`fa` (world locales handled by the full-translation
   issue's completeness rule — add keys consistently).
3. AI theme validation (`ai_assistant_service.dart:458-466`): a null engine
   result is a validation failure ("engine unavailable"), not a pass.
4. Tests: widget/preview tests no longer depend on the Dart renderer —
   inject a fake/stub Hugo builder (note `StudioApiClient` already accepts
   an injectable `hugoBuilder`) or assert the engine-unavailable error
   under `FLUTTER_TEST`; `static_site_generator_test.dart` is removed or
   repurposed for `collectReferencedMedia` only. Go Hugo tests remain the
   renderer source of truth and must pass.
5. Docs updated in the same change: `AGENTS.md` (remove "with pure-Dart
   fallback" rule — maintainer-requested rule change), `CONTRIBUTING.md`,
   `docs/PUBLISHING.md`, `docs/ARCHITECTURE.md`, and any other doc/photo
   claiming a Dart fallback renderer.
6. `flutter analyze --no-fatal-infos`, full `flutter test`, and
   `go test ./...` in `apps/server_go` pass. Release packaging unchanged
   (engine already bundled per platform); dev-run guidance (building the
   engine via `tool/build_hugo_engine.sh`) documented where the error
   points users/contributors.

## Sequencing / conflicts

- Implement **after** `ISSUE_ASAN_STARTER_DEMO_LOADING.md` (executor must
  rebase on its final state: that issue touches the same build path and may
  have modified `static_site_generator.dart`; do not resurrect fallback
  image-emission fixes — deletion supersedes them).
- Coordinate with `ISSUE_FULL_UI_TRANSLATION.md`: new error-message keys
  must land in `en`+`fa` and all world locales per that issue's rule
  (or land before its integration step so its completeness test covers them).
- Out of scope: changing Go projection/Hugo theming behavior, theme
  discovery scanning, zip codec, publisher transports.

## Implementation record

Implemented by executor (`executor-remove-fallback`), 2026-12-15, in the
working tree (not committed). Embedded Hugo is now the only renderer for
preview, ZIP export, publishing, and AI theme validation.

**Deleted**

- `apps/admin_flutter/lib/services/static_site_generator.dart` —
  `StaticSiteGenerator.generate`, `StaticSiteDesignTokens`, and all Dart
  HTML/CSS rendering. `grep -rn "StaticSiteGenerator|StaticSiteDesignTokens|usingPureDartFallback|preview.usingFallback|static_site_generator" lib/ test/` returns no references.
- `_usingPureDartFallback` flag/getter (`studio_controller.dart`), the
  `ThemeSettingsPanel.usingPureDartFallback` parameter and its
  `preview.usingFallback` warning banner, and the `settings_screen.dart`
  pass-through.

**Kept / moved**

- `collectReferencedMedia` moved verbatim to
  `MediaReferenceCollector.collectReferencedMedia` in the new
  `apps/admin_flutter/lib/services/media_reference_collector.dart`.
  Call sites: `StudioController._resolveStaticSiteMedia` (media staging —
  `/media/` behavior unchanged) and tests. `PureDartZip` untouched.

**Build path (`studio_controller.dart`)**

- `_buildStaticSiteFiles` uses the Hugo builder only. Null result →
  `ApiException(preview.engineUnavailable)`; thrown error →
  `ApiException(preview.engineFailed` with `{error}` detail). Nothing is
  cached on failure (cache assignment happens only after a successful
  build; `selectTheme` also restores the previous theme/build on error),
  so preview never silently renders substitute HTML. Errors surface
  through the existing plumbing: `_runBusy` → `showMessage(isError: true)`
  for build/ZIP/publish, and the theme panel's apply-error banner for
  `selectTheme`.
- Test seam: `StudioController({HugoSiteBuilder? hugoBuilder})` defaults
  to the API client's builder (new `StudioApiClient.hugoBuilder` getter;
  `StudioApiClient` itself defaults to `buildWithLocalHugo`), falling
  back to `buildWithLocalHugo` for non-`StudioApiClient` gateways.
  `AiAssistantService({HugoSiteBuilder? hugoBuilder})` defaults likewise
  to `buildWithLocalHugo`.

**Error UX per platform**

- Native with missing library (incl. `FLUTTER_TEST` and dev `flutter run`
  without the copied `libasan_hugo.so`/`.dll`/`.dylib`), stub platform,
  and Web wasm/worker load failure (swallowed to null by
  `local_hugo_engine_web.dart`): localized `preview.engineUnavailable`
  naming the missing built-in Hugo engine, with reinstall and
  `tool/build_hugo_engine.sh` remediation hint.
- Hugo build errors (native Go `StateError`, Web worker exceptions):
  localized `preview.engineFailed: {error}` preserving the engine's
  message.

**AI validation (`ai_assistant_service.dart`)**

- `buildAndRegisterThemeBundle`: a null builder result now throws
  "Hugo engine unavailable…" inside the existing try/catch (bundle
  unregistered, `ApiException` wrapping preserved) instead of passing.
  A non-null result without `index.html` still fails as before.

**Locales**

- Removed `preview.usingFallback` from all 24 locales; added
  `preview.engineUnavailable` and `preview.engineFailed` (`{error}`
  placeholder) to `en` + `fa` and translated into all 22 `world/` files.
- Final count: **736 keys per locale** (735 − 1 removed + 2 added),
  identical key sets in all 24 locales (script-verified;
  `locale_completeness_test.dart` green).

**Tests**

- `static_site_generator_test.dart`: `PureDartZip` coverage kept;
  renderer cases replaced with `MediaReferenceCollector` coverage
  (published `/media/` + hero refs collected; drafts, unpublished items,
  remote and backslash srcs excluded; starter-demo theme-static
  `/images/...`, logo, favicon coverage kept).
- `offline_preview_test.dart`: renderer case replaced with collector
  assertions plus seam tests — fake builder success caches files and
  stages `/media/` bytes; null result shows `preview.engineUnavailable`
  with nothing cached; throwing builder shows `preview.engineFailed`.
- Seam consumers given fake builders echoing content JSON as
  `index.html`: `widget_test.dart` (incl. `_WidgetPublishingApi`),
  `publishing_flow_test.dart` (`_ProductionApi`), `github_sync_test.dart`
  (`_StubCloudflareApi`), `theme_discovery_test.dart` (private-repo
  import controller), `onboarding_i18n_backup_test.dart` (AI service).
  `personal_site_sample_test.dart` updated to `MediaReferenceCollector`.

**Docs (updated together)**

- `AGENTS.md` (fallback rule removed — maintainer-requested rule change),
  `CONTRIBUTING.md`, `docs/PUBLISHING.md`, `docs/ARCHITECTURE.md`,
  `docs/THEME_CONTRACT_V1.md`, and this file.
- Noted gap (outside this issue's listed docs): `docs/CONTENT_MODEL.md`,
  `docs/CONTRACTS.md`, `docs/ROADMAP.md`, `docs/STAGED_DEVELOPMENT.md`,
  and `docs/ADR-0004-*.md` still describe a dual renderer; recommend a
  follow-up doc sweep. The `preview.usingHugo` key remains (pre-existing,
  unused by code). Theme-import validation in `api_client.dart`
  (`requireHugoEngine`) was left unchanged (separate scope).

**Verification**

- `flutter analyze --no-fatal-infos`: 71 info-level issues, identical set
  to the pre-change baseline (line-normalized diff empty; 0 errors,
  0 warnings).
- `flutter test --concurrency=1` (full suite): **169 passed, 0 failed**
  (run via writable `/tmp` Flutter SDK farm with `--no-version-check
  --no-pub`; farm removed afterwards).
- `go test ./...` in `apps/server_go/engine`: pass
  (`asan-studio/engine/localhugo ok`; root package has no test files).
  No Go changes made; a transient `/tmp` `GOCACHE` was used and deleted.

**Acceptance criteria:** 1 ✅ (Hugo-only build, loud localized errors, no
partial cache) · 2 ✅ (banner/flag/plumbing removed, new keys in all 24
locales) · 3 ✅ (AI null = failure) · 4 ✅ (tests on the seam; Go tests
pass) · 5 ✅ (listed docs updated) · 6 ✅ (analyze + full flutter test +
go test pass; release packaging unchanged).
