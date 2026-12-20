# Issue: Theme-import GitHub sign-in shows raw developer error in unconfigured builds; public import should not need sign-in

**Status:** ✅ Closed by lead (2026-12-15) — implemented and spot-verified
by lead (new keys in en/fa, dialog gating on configured status, 4 new
widget tests in test/theme_import_dialog_test.dart; executor: analyze
clean, full flutter test 160/160). World-locale translations for the new
keys are pending the #24 integration step. GitHub: #30.
**Screenshot:** Theme import dialog (GitHub tab, Persian UI) shows a red
banner: *"Exception: GitHub sign-in requires a configured local build.
Enable Device Flow for the GitHub OAuth App and build with --dart-…"* —
raw English developer instruction shown to an end user.

## Root cause (verified in code)

1. **This build has no Device Flow client configured.**
   `_githubDeviceClientId = String.fromEnvironment('GITHUB_OAUTH_CLIENT_ID')`
   (`github_oauth_service.dart:89`); `_deviceFlowConfigured` is false when
   the build was not compiled with
   `--dart-define=GITHUB_OAUTH_CLIENT_ID=<id>` (documented maintainer setup
   in CONTRIBUTING.md). `_connectWithDeviceFlow` then throws an
   `ApiException` whose text is build instructions for developers
   (`github_oauth_service.dart:458-462`).
2. **The dialog surfaces the raw exception.** `_connectGitHubOAuth`
   catches the error and displays `e.toString()` verbatim in the danger
   banner (`theme_import_dialog.dart:148-154`), including the `Exception:`
   prefix — unlocalized English in a Persian (or any non-English) UI.
3. **Sign-in is presented as required even for public repositories.**
   When not connected, the dialog shows the sign-in card with button
   `github.signInContinueBtn` = "Sign in to GitHub to continue"
   (`theme_import_dialog.dart:339-404`), although the import path itself
   does not require auth for public repos:
   `fetchGitHubRepoThemeFiles(..., requireAuth: false)`
   (`publishing_controller.dart:920-931`) → tree/blob fetch works
   unauthenticated for public repositories (e.g. the public
   `arashashrafii/asan-starter-theme`). The dialog already loads OAuth
   status at startup (`loadGitHubOAuthStatus`, line 85) but never uses the
   `configured` flag to adapt the UI.

Net effect for the reporter: trying to import a **public** theme from
GitHub pushed them into a sign-in flow that can never succeed in this
build, ending in a truncated developer-only error — while simply typing
`owner/repo` and importing (or using the ZIP tab) would have worked.

## Fix plan (acceptance criteria)

1. **Unconfigured build → no dead-end button.** When OAuth status reports
   not configured, the sign-in card must not offer a sign-in button that
   cannot work. Show a localized explanation instead (en+fa; world-locale
   reconciliation by the translation integrator): GitHub sign-in isn't
   available in this build; public repositories can be imported by typing
   `owner/repo` below without signing in; for private repositories, sign
   in from a configured build, paste a GitHub token in Settings, or use
   the ZIP tab.
2. **Public import without sign-in stays first-class:** hint text
   (`themeImport.privateGitHubHint` usage) must not claim sign-in is
   required to continue. Verify unauthenticated public import end-to-end
   in tests (mocked GitHub API): repo meta + tree + blobs without token.
3. **No raw exceptions in the banner:** map the known not-configured
   failure (and keep other errors readable) to a localized message in
   this dialog; strip `Exception:`-style prefixes from user-facing text.
   The developer-facing build instruction may remain in logs/comments,
   not in the UI.
4. **Private repo without access** produces a localized, actionable
   error (sign in / add token / check repo name), not a raw HTTP/API dump.
5. Tests: widget tests for (a) unconfigured status → explanation shown,
   sign-in button absent/disabled, public import still enabled;
   (b) public import without connection succeeds via mocked API.
   Existing GitHub/theme tests keep passing; `flutter analyze` clean.
6. Coordinate new/changed keys with the translation integrator (add to
   en+fa now; world locales reconciled in the integration step).

## Out of scope

- Configuring a real `GITHUB_OAUTH_CLIENT_ID` for the reporter's build
  (maintainer build-time choice, documented in CONTRIBUTING.md).
- Changing GitHub Device Flow itself or token storage rules.
- The starter-demo prompt added by the demo-loading issue (keep intact).

## Executor result (2026-12-15, implemented, not committed)

Root cause confirmed as above (`_deviceFlowConfigured` false →
`_connectWithDeviceFlow` throws the `--dart-define` instruction →
dialog banner showed `e.toString()` verbatim; sign-in card ignored the
already-loaded `configured` flag).

### Behavior before → after (theme-import dialog, GitHub tab)

- **Not configured, not connected:** before — "Sign in to GitHub to
  continue" button that could only fail with the raw developer error.
  After — no sign-in button (`github_import_signin_unavailable` card)
  with a localized explanation: sign-in unavailable in this build;
  public repos import by typing `owner/repo` below with no sign-in;
  private repos need a configured-build sign-in, a Settings token, or
  the ZIP tab. Repo input + Import button stay enabled. The dialog now
  also listens to the controller so the card updates as soon as OAuth
  status loads, and `_connectGitHubOAuth` refuses to start (localized
  banner) if status is known-not-configured (covers the switch-account
  pill race).
- **Configured, not connected:** unchanged flow (hint + sign-in button +
  manual callback when pending), except the hint now states public
  repos need no sign-in and sign-in is only for browsing one's own
  (incl. private) repos.
- **Connected:** unchanged (account pill, repo dropdown, refresh).

### Error mapping (dialog-local; controllers/services unchanged)

- Not-configured sign-in failures (device-flow build instruction,
  `GITHUB_OAUTH_CLIENT_ID`, server "not configured", HTTP 501) → the
  localized `signInUnavailableHint`. Developer build text stays out of
  the UI (still in service code/logs).
- Private/inaccessible repo import (HTTP 404/401, 403 non-rate-limit,
  "Not Found") → localized `privateRepoAccessError` (sign in / Settings
  token / check name). Rate-limit and theme-validation errors stay
  readable.
- All dialog banner paths strip leading `Exception:` prefixes.
- `_confirmStarterDemoImport` untouched and still wired into
  `_importFromGitHub` (`loadExampleData`).

### Locale keys — for translation-integrator reconciliation

Added (en + fa only; `locales/world/*.dart` and `world_locales.dart`
NOT edited — world locales fall back to English until reconciled):

- `themeImport.signInUnavailableHint` (new)
- `themeImport.privateRepoAccessError` (new)

Changed value (en + fa only):

- `themeImport.privateGitHubHint` — now says public repos need no
  sign-in; sign-in is only to browse own/private repos.

### Tests

- New `apps/admin_flutter/test/theme_import_dialog_test.dart` (4):
  (a) unconfigured → explanation shown, `github_import_oauth_btn`
  absent, repo input + submit enabled, no dev-instruction text;
  configured → sign-in button present/enabled;
  (b) public import with no connection/token via mocked GitHub API
  (repo meta + tree + 3 blobs, asserts no `Authorization` header on any
  request) succeeds and applies `public-theme`;
  private repo 404 → localized banner, no `404`/`Not Found`/`Exception:`.
- `flutter analyze --no-fatal-infos` (farm snapshot invocation,
  `--no-version-check --no-pub`): pass (71 pre-existing info-level
  deprecations, no warnings/errors).
- Full `flutter test --no-pub`: **160/160 pass** (incl. existing
  `github_device_flow_test`, `github_sync_test`, `theme_discovery_test`).

### Remaining gaps / notes

- World-locale translations for the two new/changed keys are pending
  integrator reconciliation (English fallback meanwhile).
- While OAuth status is still `null` (loading) the configured card is
  shown briefly; it swaps to the explanation once status arrives.
- Settings/Publish GitHub panel (`github_sync_panel.dart`) intentionally
  unchanged per scope; its sign-in button in an unconfigured build can
  still surface the service error there — possible follow-up.
- No changes needed in `github_oauth_service.dart` /
  `publishing_controller.dart` / `studio_controller.dart`:
  `gitHubOAuthStatus.configured` was already exposed end-to-end.
