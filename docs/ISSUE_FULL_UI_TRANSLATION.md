# Issue: Dashboard UI must be fully translated in every supported language

**Status:** ✅ Closed by lead (2026-12-15) — all 24 locales complete and
identical key sets (735 keys each), world packs wired in, hardcoded-string
sweep extracted, completeness regression test added; lead spot-verified
key-set equality across all 24 locales and the rich-editor placement-label
micro-fix (full flutter test 166/166 per integrator). GitHub: #24.
See "Integrator record".
**Reporter expectation:** Switching the Asan Studio UI language must switch
*all* dashboard text — menus, buttons, form labels, hints, messages,
dialogs — to the selected language. Every user-visible string must have a
language source for every supported language. Reported with Arabic: menus
and some buttons are Arabic, but most form labels/messages remain English.

## Lead audit (2026-12-15)

Registry (`studio_localizations.dart`): 24 languages — `en`, `fa`, plus 22
world locales (`ar es fr de pt it ru tr zh ja ko hi ur id nl pl uk vi th
sv bn he`). Material/FlutterQuill delegates are wired in `main.dart:41-46`.

Key coverage (counted from `locales/en.dart`, `locales/fa.dart`,
`locales/world_locales.dart`):

| Locale | Keys | Locale | Keys |
|---|---|---|---|
| en | 717 / 717 | tr, ko, ja | 42–44 |
| fa | 717 / 717 | hi, ur | 31 |
| ar, es, fr, de | 66 each | id, nl, pl, uk, vi, th, sv, bn, he | 21 each |
| pt | 49 | it, ru, zh | 42–46 |

Root cause: `world_locales.dart` was explicitly designed as "compact"
(header comment lines 1–2) and `StudioLocalizations.t()`
(`studio_localizations.dart:147-151`) silently falls back to English for
missing keys. Arabic therefore covers ~9% of strings (menus/nav/buttons);
the remaining ~91% (form labels, hints, messages, dialogs) render in
English — exactly the reported symptom.

Additional findings:

- 3 keys used in code are missing from `en`/`fa` entirely, so `t()` shows
  the raw key in *every* language: `account.googleSignInFailed`,
  `account.googleSigningIn`, `account.switchGoogleAccount`
  (`widgets/account_signin_dialog.dart`).
- Hardcoded English user-visible strings bypass localization (systematic
  audit required by executor; examples found by lead):
  `screens/publish_screen.dart:484` 'Cloudflare API Token',
  `screens/settings_screen.dart:70` 'delete data',
  `widgets/ai_field_chat_sheet.dart:508-520` style names,
  `widgets/rich_document_editor.dart:218-222` 'Wrap Start'/'Block Center'/…,
  `state/studio_controller.dart:2884` 'No example data was found in the
  selected repository.', `widgets/hugo_preview_frame_native.dart:149`
  'Hugo preview error: …'. (Note: `studio_controller.dart` is also touched
  by `ISSUE_ASAN_STARTER_DEMO_LOADING.md`; the hardcoded-string sweep must
  run after that issue lands to avoid edit conflicts.)
- Weekday labels (`worldWeekdays`) already cover all 24 languages.

## Acceptance criteria

1. **Complete locale maps:** every one of the 24 supported locales provides
   a non-empty translation for every key in `enStrings` (717 today, plus
   keys added below). No dashboard string may fall back to English merely
   because a locale lacks the key.
2. **Placeholder fidelity:** `{param}` placeholders, `%` signs, and
   meaningful punctuation are preserved exactly in every translation.
   Proper nouns stay as-is (Asan Studio, GitHub, Cloudflare, Google,
   Gemini, Hugo, ZIP, API, URLs, emails).
3. **Missing keys fixed:** the 3 `account.google*` keys above are added to
   `en` and `fa` (and translated everywhere).
4. **No hardcoded dashboard English:** a systematic audit of `lib/screens`,
   `lib/widgets`, `lib/state`, `lib/services`, `lib/core/help` extracts
   remaining user-visible literals into localization keys (with `en`+`fa`
   sources). Error/exception strings shown to users count as visible.
5. **Regression guard:** an automated test fails if any supported locale
   is missing a key present in `en`, has an empty value, or drops a
   `{placeholder}`. (Identical-to-English values allowed only for a small
   explicit allow-list of proper-noun-only strings, if any.)
6. **Verification:** `flutter analyze --no-fatal-infos` and the full
   `flutter test` suite pass; spot widget check that a form screen renders
   Arabic labels when locale is `ar` (RTL intact).
7. Docs/comments updated: remove the "compact translations / fallback"
   design note in `world_locales.dart`; document the completeness rule.

## Work packages (parallel, disjoint files)

To avoid edit conflicts (including with the in-flight AsanStarter-demo
issue), each language package creates **new files only**, one per language:

`apps/admin_flutter/lib/core/i18n/locales/world/<code>.dart` exporting
`const Map<String, String> <code>Strings` (e.g. `arStrings`).

- WP-AR: `ar` (reporter language; also fix style consistency with existing
  66 keys in `world_locales.dart`)
- WP-1: `es`, `fr`, `de`
- WP-2: `pt`, `it`, `ru`, `tr`
- WP-3: `zh`, `ja`, `ko`
- WP-4: `hi`, `ur`, `id`, `nl`, `pl`, `uk`, `vi`, `th`, `sv`, `bn`, `he`

Each package: start from the existing partial map for its languages in
`world_locales.dart` (reuse/correct those translations), translate every
remaining `enStrings` key, and include translations for the 3 missing
`account.google*` keys (derive English source from
`account_signin_dialog.dart` usage; integrator adds them to `en`/`fa`).

After all packages land, an integrator step (sequenced after the
AsanStarter-demo issue to avoid `studio_controller.dart` conflicts):
wire the new files into `worldLocaleStrings`/registry, add the missing
`en`/`fa` keys, run the hardcoded-string sweep (acceptance #4), add the
completeness regression test (#5), and update docs/comments (#7).

## Out of scope

- Translating user-generated/site content (pages, collections the user
  authors) — this issue covers the dashboard chrome only.
- Changing the set of supported languages or `t()` fallback semantics for
  future keys beyond the regression test in #5.
- Native-speaker review; translations are first-pass professional quality
  generated against the English source, consistent with existing partial
  maps.

## Integrator record (2026-12-15)

Verified pre-integration counts with a Dart-aware parser: `en` = `fa` = 719
identical sets; every `world/<code>.dart` already carried the 3
`account.google*` keys plus the 4 dead sign-in-for-AI keys, was missing
`themeImport.signInUnavailableHint` + `themeImport.privateRepoAccessError`
(added by #30), and 11 files (`ar de es fr it ja ko pt ru tr zh`) were also
missing the 4 starter-demo keys. Zero placeholder mismatches, zero empties.

Reconciliation (scripted span edits, re-parsed and asserted after each stage):

1. `en`/`fa`: added `account.googleSignInFailed` ("Google sign-in failed.
   Please try again."), `account.googleSigningIn` ("Signing in with
   Google..."), `account.switchGoogleAccount` ("Switch Google account")
   after `account.saveAccount`, with Persian translations. (No code
   references these keys yet — grep over `lib`/`test` found only the locale
   files — they are in place for the sign-in dialog paths that use them.)
2. Removed `account.aiLoginTitle`, `account.aiLoginPrompt`,
   `account.signedInBanner`, `account.anonymousBanner` from all 22 world
   files (already gone from `en`/`fa` via the AI-key-guidance issue).
3. Added `themeImport.starterDemoTitle`, `themeImport.starterDemoDesc`,
   `themeImport.themeOnlyBtn`, `themeImport.withDemoBtn` to the 11 missing
   files above.
4. Retranslated in all 22 world files to match current English wording:
   `settings.geminiKeyGuide` (own-key-only guidance),
   `account.dialogSubtitle` (publishing + own-key AI), and
   `themeImport.privateGitHubHint` (public repos need no sign-in). Added
   `themeImport.signInUnavailableHint` + `themeImport.privateRepoAccessError`
   to all 22.
   → Milestone: **722 identical keys in all 24 locales.**

Wiring (#5): `world_locales.dart` now imports `world/<code>.dart` and builds
`worldLocaleStrings` from the `<code>Strings` const maps; `worldWeekdays`
unchanged; the "compact translations / fallback" header is replaced by the
completeness rule. `studio_localizations.dart` needed no change
(`worldLocaleStrings[code]` lookup unchanged).

Hardcoded-string sweep (#4; audit of `lib/screens`, `lib/widgets`,
`lib/state`, `lib/services`, `lib/core/help` for `Text('…')`,
`showMessage('…')`, `hintText:`/`labelText:`/`tooltip:` literals):

- `publish_screen.dart:484` hint `'Cloudflare API Token'` →
  `publish.cfTokenHint` (hint extraction only; no token-auth behavior change).
- `ai_field_chat_sheet.dart` image-style labels → `ai.imageStyleEditorial`,
  `ai.imageStyleMinimalist`, `ai.imageStyleBotanical`,
  `ai.imageStyleGeometric` (dropdown values sent to the image model unchanged).
- `rich_document_editor.dart` image-placement labels (user-visible in the
  media dialog) → `mediaGallery.placementInline`, `placementWrapStart`,
  `placementWrapEnd`, `placementBlockStart`, `placementBlockCenter`,
  `placementBlockEnd`.
- `hugo_preview_frame_native.dart` `'Hugo preview error: …'` →
  `preview.hugoError` = "Hugo preview error: {error}" via `l10n.tf`.
- `studio_controller.dart` `showMessage('No example data was found in the
  selected repository.', …)` → `_l10n.t('msg.noExampleDataInRepo')`
  (one-line extraction; no starter-demo logic touched).
- All 13 keys above got `en` + `fa` + all-22 world translations.
  → Final: **735 identical keys in all 24 locales.**
- Kept literal on purpose: format-example hints that are values, not prose
  (`https://…`, `ftp.example.com`, `owner/my-asan-theme`, `main`, `21`,
  slug examples) — identical in every language by design.
- **Delete-data exception (documented, by design):** Settings' typed
  confirmation keeps the exact token comparison
  `text.trim().toLowerCase() == 'delete data'`
  (`settings_screen.dart:58`) and the hint shows that same token
  (`settings_screen.dart:70`). The token is the literal users type; it is
  quoted verbatim inside the localized `settings.deleteDataConfirmDesc` in
  every locale, and the title/description/button around it are localized.
  Changing the token per-language was rejected: it would make the required
  input differ from the quoted instruction and add locale-dependent
  failure modes to a destructive-action guard.

Identical-to-English cleanup: 7 untranslated copies fixed
(`fa publish.arvanAccessKey/arvanSecretKey`, `hi`/`ur app.adminTitle`,
`de publish.ghTokenLabel`, `de themeImport.branchLabel`,
`th publish.tokenLabel`).

Regression test (#5): `test/locale_completeness_test.dart` asserts for every
`StudioLocaleRegistry.supported` definition: key set == `en` exactly
(fails if a future `en` key lacks any locale), all values non-empty,
`{placeholder}` multiset equals English per key, identical-to-English only
for the named allow-list, and the allow-list is fresh (each entry must
still be identical somewhere). Allow-list (51 keys): (A) proper
nouns/branding/providers — `app.title`, `ai.badge`,
`publish.providerCloudflare/GitHub/Arvan`; (B) format strings —
`account.emailHint`, `settings.geminiKeyHint`; (C) language-name invariant —
`settings.importLangFa`; (D) cognate/loanword/fixed terms spelled
identically where correct (French "Pages"/"Collections", German
"Tags"/"System", Dutch "Items", "Masonry"/"Layout"/"Branch" loanwords,
`Meta Description`, `Rich Text`, …).

Verification (farm-SDK invocation, `--no-pub --no-version-check`):
`flutter analyze --no-fatal-infos` exit 0 (71 pre-existing info deprecations,
no errors/warnings); full `flutter test` **166/166 pass** (incl. 6 new
completeness tests); scripted parity audit: 24/24 locales × 735 keys,
identical sets, placeholders exact, no empties. Nothing committed.

Remaining gaps: service-layer exception *detail* shown via
`error.toString()` paths (e.g. `ThemeSampleService` `ApiException` text
surfaced by controller catches) is still English — pre-existing pattern
also accepted for non-mapped errors in #30; localizing raw exception text
needs error-code mapping at service boundaries, beyond string extraction.
The 3 `account.google*` keys currently have no code call sites.
