# Issue: Fix AI guidance — own API key only (no "sign in and you won't need an API key")

**Status:** ✅ Closed — implemented 2026-12-15 and verified by lead
(diff scoped to en/fa, help guide, CONTRIBUTING; stale sentences and the 4
dead keys confirmed gone; executor's analyze + full flutter test green).
World-locale reconciliation (retranslate changed keys, drop removed keys)
is tracked in `ISSUE_FULL_UI_TRANSLATION.md`'s integration step — see
"Executor record" below.
**Maintainer direction:** The guidance claiming that signing in removes
the need for an API key is wrong: that sign-in path has been removed and
users can only use AI with **their own** API key. Fix the guidance and
include a short how-to: create a key in Google AI Studio, copy it, paste
it into the app.

## Evidence (lead investigation)

- The AI dialog is already API-key-only: `showAiApiKeyDialog`
  (`account_signin_dialog.dart:31-34`) documents "API-key-only login
  dialog for AI features … with no Google sign-in", titled
  `account.aiKeyOnlyTitle` ("Use AI with Your API Key") with prompt
  `account.aiKeyOnlyPrompt` ("… no Google sign-in needed").
- The stale claim lives in the shared key form's guide text:
  - `settings.geminiKeyGuide` (EN): *"No key yet? Create one in Google AI
    Studio, copy it, then paste it here and save. **If you sign in with
    Google and your deployment provides a key, no personal key is
    needed.**"* — shown by `GeminiApiKeyField` used in Settings and every
    AI dialog (`gemini_api_key_field.dart:144`). FA translation carries the
    same stale sentence.
  - `account.dialogSubtitle` (EN, used at `account_signin_dialog.dart:163`):
    *"Enter your Google email to unlock AI writing, design, and one-click
    publishing."* — also implies email sign-in unlocks AI.
  - Dead keys from the removed sign-in-for-AI flow still sit in `en`/`fa`:
    `account.aiLoginTitle`, `account.aiLoginPrompt`,
    `account.signedInBanner`, `account.anonymousBanner` (verified unused
    in code; executor to re-verify before touching).
- The AI Studio destination already exists: the create-key button opens
  `https://aistudio.google.com/apikey` (`gemini_api_key_field.dart:153-154`,
  label `settings.geminiKeyCreateBtn`).

## Acceptance criteria

1. `settings.geminiKeyGuide` (en + fa) no longer claims signing in removes
   the need for a personal key. New short guidance: you need your own
   Gemini API key for AI features; create one in Google AI Studio
   (aistudio.google.com/apikey — the existing button), copy it, paste it
   here and save. Keep register/tone consistent with surrounding copy.
2. Audit all *active* user-visible AI guidance (locales en/fa, help guide
   `core/help/asan_studio_guide.dart`, setup/settings/dialog copy) for the
   same stale claim — including `account.dialogSubtitle` — and correct
   every instance so AI is described as own-API-key-only. Google sign-in
   copy unrelated to AI (Cloudflare/GitHub connection help) is out of
   scope unless it promises AI access.
3. Dead sign-in-for-AI keys listed above: remove from `en`/`fa` only if
   re-verified unused; record every removed/changed key in this file for
   the translation integrator (world-locale maps currently contain
   translations of the old wording and of these keys; the integrator
   reconciles after this lands). Do not edit `world_*.dart` locale files.
4. `CONTRIBUTING.md` AI paragraph: remove/correct any sentence asserting
   Google sign-in enables AI without a personal key (server-side optional
   `GEMINI_API_KEY` fallback for shared deployments may stay described as
   a *deployment* option only if code still supports it — verify in
   `ai_assistant_service.dart`; do not change that behavior).
5. No behavior change to key storage, AI requests, or dialog flow beyond
   wording. `flutter analyze --no-fatal-infos` and relevant widget tests
   pass (update tests that assert the old wording).
6. Before editing `en.dart`/`fa.dart`, check `git status`/diff — other
   agents work concurrently in this tree; touch only the keys above.

## Out of scope

- Removing the Google account sign-in feature itself (used for
  Cloudflare/GitHub shortcuts) or the server-side deployment key fallback.
- Retranslating world locales (translation integrator's step; it must
  retranslate changed keys and drop removed ones).

## Executor record (2026-12-15)

Files touched (only): `lib/core/i18n/locales/en.dart`,
`lib/core/i18n/locales/fa.dart`, `lib/core/help/asan_studio_guide.dart`,
`CONTRIBUTING.md`, this doc. No test file needed editing (no test asserted
the old wording — verified by grep for the old sentences in `test/`).
`gemini_api_key_field.dart` / `account_signin_dialog.dart` needed no change
(no hardcoded stale copy; all text comes from the keys below). No behavior
change to key storage, AI requests, or dialog flow (`ensureAiAccess`
signed-in shortcut untouched, per out-of-scope).

### Changed keys (en + fa)

1. `settings.geminiKeyGuide`
   - EN before: "No key yet? Create one in Google AI Studio, copy it, then
     paste it here and save. If you sign in with Google and your deployment
     provides a key, no personal key is needed."
   - EN after: "AI features need your own Gemini API key. No key yet? Create
     one in Google AI Studio, copy it, then paste it here and save."
   - FA before: "هنوز کلید ندارید؟ در Google AI Studio یک کلید بسازید، آن را
     کپی کنید و اینجا بچسبانید و ذخیره کنید. اگر با Google وارد شوید و محیط
     استقرارتان کلید ارائه کند، نیازی به کلید شخصی نیست."
   - FA after: "برای امکانات هوش مصنوعی به کلید API جمینای خودتان نیاز است.
     هنوز کلید ندارید؟ در Google AI Studio یک کلید بسازید، آن را کپی کنید و
     اینجا بچسبانید و ذخیره کنید."
2. `account.dialogSubtitle` (default subtitle of
   `showGoogleAccountSignInDialog`, used by the publish screens with no
   `subtitleOverride`)
   - EN before: "Enter your Google email to unlock AI writing, design, and
     one-click publishing."
   - EN after: "Enter your Google email to connect your account for one-click
     publishing. AI features use your own saved Gemini API key."
   - FA before: "ایمیل گوگل خود را وارد کنید تا امکانات هوش مصنوعی و انتشار
     سریع فعال شود."
   - FA after: "ایمیل گوگل خود را وارد کنید تا حسابتان برای انتشار سریع متصل
     شود. امکانات هوش مصنوعی از کلید API جمینای ذخیره‌شدهٔ خودتان استفاده
     می‌کنند."

### Removed keys (en + fa) — dead-key verdict: unused, removed

`account.aiLoginTitle`, `account.aiLoginPrompt`, `account.signedInBanner`,
`account.anonymousBanner`. Evidence: `grep -rn` for all four keys (and for
`account.ai` partial/dynamic construction) over `apps/admin_flutter/lib` +
`test` returned no reference outside the locale definition files
(`en.dart`/`fa.dart`/`world/*.dart`); exit 1 (no matches) with locale files
excluded. Integrator: drop these four keys from every `world_*.dart` and
retranslate `settings.geminiKeyGuide` + `account.dialogSubtitle` there.

### Other active instance found and fixed

`lib/core/help/asan_studio_guide.dart`, AI section (EN line 47, FA line 89):
"Signing in with your Google email is requested only when you tap an AI
feature or quick publish." (+ FA equivalent) → now instructs to save your
own Gemini API key (create in Google AI Studio, copy, paste, save) and
states Google sign-in is requested only for quick publishing.

Audit otherwise clean: all remaining Google/sign-in copy in en/fa is
publishing/backup-related (`account.requiredForPublish`,
`publish.fallback*`, `setup.signInGoogleBtn`); no hardcoded stale AI
sign-in copy in widgets/screens. `README.md` checked: no stale claim.

### CONTRIBUTING.md

AI paragraph (lines 45-52): fallback sentence clarified — the server-side
`GEMINI_API_KEY` is a deployment option configured on the server, not
enabled by Google sign-in — plus the own-key how-to (create at
`https://aistudio.google.com/apikey`, copy, paste into Settings). Server
fallback verified still present: `scripts/ai_server.mjs:15-29`
(`resolveGeminiApiKey`: per-request `x-gemini-api-key` header first, else
server env `GEMINI_API_KEY`/`GOOGLE_API_KEY`/`API_KEY`); the Dart client
(`ai_assistant_service.dart:284-293`) only sends the personal key header
when one is saved. No behavior changed there.

### Checks

- `flutter analyze --no-fatal-infos`: exit 0 (70 pre-existing info-level
  deprecation notices, none in edited files).
- Full `flutter test`: 156 passed (includes
  `onboarding_i18n_backup_test.dart` + `widget_test.dart` AI-key dialog /
  `GeminiApiKeyField` / help-guide tests). Nothing committed.
