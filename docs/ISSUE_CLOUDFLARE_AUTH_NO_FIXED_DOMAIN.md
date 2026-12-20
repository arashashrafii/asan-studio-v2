# Issue: Cloudflare connection must not require a fixed domain / registered OAuth app

**Status:** ✅ Closed by lead (2026-12-15) — implemented and verified:
OAuth surface gone (files deleted, proof greps clean), 727 identical keys
× 24 locales, AGENTS.md token-only rule, executor full flutter test
170/170 + Go host tests pass. Known follow-up cleanups (inert
CLOUDFLARE_OAUTH_REDIRECT_HOST env, AASA /oauth/callback paths, OAuth
mentions in MVP/ARCHITECTURE docs) recorded in the implementation record.
GitHub: #27.
**Maintainer direction:** Cloudflare sign-in should work like GitHub
(device flow) if possible; otherwise implement the API-token capability.
A fixed domain / pre-registered application for the Cloudflare section is
no longer acceptable.

## Research (Cloudflare official docs, fetched 2026-12-15)

Sources:
- Create your OAuth client — <https://developers.cloudflare.com/fundamentals/oauth/create-an-oauth-client/>
- Create API token — <https://developers.cloudflare.com/fundamentals/api/get-started/create-token/>

Findings:

1. **Device flow is not available to third-party apps.** The OAuth client
   documentation states: *"Cloudflare does not support Client Credentials,
   Implicit, Resource Owner Password Credentials, Device Authorization, or
   other OAuth grant types for self-managed third-party clients. Some
   Cloudflare-owned clients, such as Wrangler and CF CLI, may use additional
   flows."* Self-managed clients support **only the Authorization Code
   flow** (with PKCE for public clients). Wrangler's login therefore cannot
   be replicated: its extra flows belong to Cloudflare's own first-party
   client, and borrowing that client ID would be impersonating Cloudflare.
2. **Authorization Code requires pre-registered redirect URIs.** Creating
   an OAuth client (Manage Account → OAuth clients) requires entering
   Redirect URLs up front, plus scopes; the client (and its fixed callback
   URLs) lives in the account that registers it. There is no dynamic
   loopback/port-flexible registration for third-party clients in the docs.
   This is exactly the current pain: the app ships
   `defaultRedirectUri = 'https://asan-studio.raynab.ir/oauth/callback'`
   and a maintainer-registered public client ID
   (`cloudflare_oauth.dart:251-259`), overridable only via build-time
   dart-defines.
3. **API tokens need no domain and no app registration.** A user creates a
   scoped token in the dashboard (`profile/api-tokens`, from a template or
   scratch), pastes it into the app, and the app calls the API with it.
   Permissions are granular (e.g. Account → Cloudflare Pages: Edit).
   This is the documented alternative for third-party tooling that cannot
   use OAuth flows — and the fallback the maintainer asked for.

## Current implementation (verified by lead)

- Primary path today: OAuth PKCE Authorization Code (`connectCloudflare`
  button + `publish.oauthChip`), requiring the fixed redirect above;
  `configured` gate demands an https `/oauth/callback` URI
  (`cloudflare_oauth.dart:297-308`).
- **Token capability already exists as a secondary path:**
  `setApiToken()` stores `cloudflare.api.token` via the host secret store
  (encrypted on native, browser storage on loopback web, tab memory on
  hosted web — same rules as GitHub token); `accessToken()` prefers the API
  token over OAuth session; publish UI already has the token chip, field,
  and guided steps with a link to `dash.cloudflare.com/profile/api-tokens`
  (`publish_screen.dart:460-510`, `connectCloudflareWithToken`).
- Hardcoded hint `'Cloudflare API Token'` (`publish_screen.dart:484`) is
  swept up by the full-translation issue.
- Go web host relays `/api/cloudflare-oauth/token|revoke` exist only to
  support the OAuth exchange from browsers (CORS); token calls go directly
  to `api.cloudflare.com`.

## Decision record (2026-12-15)

Maintainer approved: **API Token as the only connection method**; remove
the fixed-domain OAuth flow entirely (not kept as an advanced option).

## Recommendation (approved)

**Make scoped API Token the only Cloudflare connection method; remove the
fixed-domain OAuth flow.**

Implementation sketch (for the executor, after approval):

1. Publish UI: remove OAuth chip/button and mode toggle; token field +
   guided steps (with deep link) become the sole connect path. Keep token
   verification against Cloudflare (accounts listing already proves it).
2. Remove OAuth session machinery: authorization/token/revoke endpoints,
   pending-callback handling, `defaultPublicClientId`/`defaultRedirectUri`
   and dart-defines, method-channel/web OAuth bridges that exist only for
   callbacks. Token storage/verification and secret-store rules unchanged.
3. Remove the Go host's `/api/cloudflare-oauth/*` relays (and their tests)
   if no longer referenced; keep other relays untouched.
4. Update the project rule that this changes: `AGENTS.md` currently mandates
   "zero-config PKCE OAuth connection" for Cloudflare — maintainer-requested
   change; update AGENTS.md, CONTRIBUTING.md, and `docs/PUBLISHING.md` in
   the same change (automatic destination derivation from site name and
   incremental publishing stay as-is — they do not depend on OAuth).
5. Tests: token connect/verify/disconnect covered; OAuth-specific tests
   removed/replaced. New/changed UI strings localized in `en`+`fa` and all
   world locales (sequence after the translation-integration step, or
   coordinate keys with it).

## Alternatives considered

- **Keep OAuth but let users bring their own client ID/redirect:** still
  requires a fixed HTTPS redirect URI per registration — contradicts the
  maintainer's no-fixed-domain requirement.
- **Loopback redirect for native/desktop (Wrangler-style):** not offered
  for self-managed clients (docs above); Wrangler's flow is first-party
  only. Not a supported path.
- **GitHub-style device flow:** unavailable from Cloudflare for
  third parties (finding 1). The token paste + guided creation is the
  closest supported equivalent.

## Sequencing

Implement after the full-translation integration (shared strings/files in
`publish_screen.dart`) and independently of the demo issue; the publish
screen is also touched by the translation hardcoded-string sweep, so this
issue should land after that sweep to avoid conflicts.

## Implementation record (2026-12-15)

Implemented per the approved recommendation; scoped API Token is now the
only Cloudflare connection method.

- **Auth core:** `cloudflare_oauth.dart` plus the web/method-channel OAuth
  bridges (`cloudflare_oauth_web.dart`, `cloudflare_oauth_web_stub.dart`)
  deleted and replaced by token-only `cloudflare_auth.dart`
  (`CloudflareTokenSession` over `HostSecretStore`). Authorization/token/
  revoke endpoints, PKCE/pending state, `defaultPublicClientId`,
  `defaultRedirectUri`, and the `CLOUDFLARE_OAUTH_CLIENT_ID` /
  `CLOUDFLARE_OAUTH_REDIRECT_URI` dart-defines are gone;
  `accessToken()` returns the stored API token only. Storage keys and
  per-platform semantics are unchanged (`cloudflare.api.token`,
  `cloudflare.preference.*`; encrypted Keystore/Keychain on mobile via
  the existing secure method channel, browser storage on loopback Web,
  tab memory on hosted Web) because the session now talks to
  `HostSecretStore` directly on every platform. Disconnect also deletes
  the legacy `cloudflare.oauth.session` / `cloudflare.oauth.pending`
  keys. The native secret-store channel keeps its historical name
  (`com.asanstudio/cloudflare_oauth`) so existing encrypted storage
  keeps working; its `oauth.launch/cancel/takeCallback/onCallback`
  handlers were removed on Android and iOS (GitHub's separate OAuth
  channel is untouched), along with the Android App Link /
  `oauth/callback` intent filter, the iOS redirect-host plist key and
  associated-domain entitlement, the Gradle redirect-host placeholder,
  and the Web `/oauth/callback/index.html` bridge page.
- **Publish UI/API:** OAuth chip/button, mode toggle (`_cfUseTokenAuth`),
  manual-callback block, incoming-callback subscription/lifecycle
  resume, and `connectCloudflare()` / `completeCloudflareCallback()` /
  `cancelPendingCloudflareAuth()` / `hasPendingCloudflareAuth()` /
  `cloudflareOAuthConfigured` removed from `publish_screen.dart`,
  `publishing_controller.dart`, `studio_controller.dart`,
  `api_client.dart`, and `studio_interfaces.dart`. The token field with
  guided steps and the create-token link (under Advanced Options, as
  before) is the sole connect path; token verification by accounts
  listing, disconnect, account/project selection, automatic destination
  derivation from the site name, and incremental publishing are
  unchanged.
- **Go web host:** `/api/cloudflare-oauth/` relay handler and its test
  removed (`cloudflare_oauth.go`, route in `router.go`); Pages/Arvan/FTP
  and GitHub device relays untouched.
- **Workflows:** `CLOUDFLARE_OAUTH_CLIENT_ID` /
  `CLOUDFLARE_OAUTH_REDIRECT_URI` env defaults and every
  `--dart-define` pass removed from `.github/workflows/release.yml`
  (none existed in `ci.yml`); artifact packaging unchanged.
- **Locales:** OAuth-only keys removed from all 24 locales —
  `publish.connectOAuth`, `publish.oauthChip`, `publish.apiTokenChip`,
  `publish.cfCallbackRequired`, `publish.cfManualOAuthTitle`,
  `publish.cfManualOAuthDesc`, `publish.cfManualOAuthLabel`,
  `publish.cfManualOAuthBtn`, `msg.cfConnected` — taking every locale
  from 736 to **727 keys** with identical key sets. Existing token
  guidance keys (`publish.connectToken`, `publish.cfTokenGuideTitle`,
  `publish.cfTokenStep1–3`, `publish.cfCreateTokenLink`, …) already
  covered the token-only flow, so no new keys were needed.
- **Docs/rules:** `AGENTS.md` Cloudflare bullet, `CONTRIBUTING.md`
  relay/Cloudflare paragraphs, and `docs/PUBLISHING.md` Cloudflare
  sections updated to the token-only connection (maintainer-requested
  rule change); automatic destination derivation, incremental
  publishing, and credential-storage rules unchanged.
- **Tests:** `cloudflare_oauth_test.dart` replaced by
  `cloudflare_auth_test.dart` (token store/trim/empty-reject, disconnect
  clearing token+preferences+legacy keys, preference persistence,
  Android/iOS `secure.*` routing); `browser_host_secrets_test.dart`
  rewritten for token/preference persistence on the platform store;
  `cloudflare_api_test.dart`, `publishing_flow_test.dart`,
  `widget_test.dart`, and `multi_host_publishing_test.dart` updated to
  the token path (including connect-verify-failure and disconnect
  clearing coverage).
- **Verification (2026-12-15):** `flutter analyze --no-fatal-infos`
  exit 0 (71 pre-existing info-level SDK deprecation notices, none from
  this change); full `flutter test` — all 170 tests passed, including
  the locale completeness guard (727 identical keys in all 24 locales);
  `go test ./...` in `apps/server_go` passed (`internal/httpapi ok`).
  Known leftovers, intentionally untouched here: the
  `CLOUDFLARE_OAUTH_REDIRECT_HOST` workflow env var and the
  `tool/configure_runners.dart` plist writer are now inert (no code
  reads the redirect host) and belong to the release-tooling cleanup;
  the Go host still serves `/oauth/callback` entries in its dynamic
  Apple AASA payload, which no client consumes anymore.
