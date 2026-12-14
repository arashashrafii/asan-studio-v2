# Contributing to Asan Studio

## One application across platforms

Flutter owns all CMS state, local storage, setup, rich editing, media resizing, site builds, preview, `.zip` export, and remote publishing workflows across Android, iOS, Desktop, and Web. Every authoring workflow works 100% offline with zero developer backend server.

Keep platform-specific code strictly at integration boundaries such as encrypted credential storage, file pickers, browser popups, OAuth callbacks, S3/FTP browser transport relays, and native FFI libraries. Record differences in capability in the relevant documentation and share the workflow above that boundary.

## Embedded Hugo builds

Static generation runs embedded inside the app across supported platforms using Go templates shared from `apps/site` through `apps/server_go/engine/localhugo`:

- **Android & Desktop:** Compiles `localhugo` via cgo (`libasan_hugo.so`) using `bash tool/build_hugo_engine.sh android|desktop` so Hugo executes in-process through Dart FFI, with `StaticSiteGenerator` as fallback.
- **Flutter Web:** Compiles `localhugo` into Go WebAssembly (`engine.wasm`) executed inside a Web Worker with an in-memory filesystem (`browserfs`), cached for offline use alongside bundled sample assets. Build with `npm ci` at the repository root and `bash tool/build_hugo_engine.sh web` inside `apps/admin_flutter`. Run `npm run test:web-offline` with Chrome installed to verify offline preview navigation, images, and `.zip` export.

On Settings reset, Asan Studio prunes non-bundled entries from its `asan-hugo-sample-v1` Cache Storage cache and preserves URLs in the current asset manifest. It does not touch other cache names. The current Flutter Web service worker unregisters itself, so the release bundle is not stored in a separate app cache. Bundled entries are cached during offline-media service hydration on app load; root-bundle reads remain available if Cache Storage is unavailable.

Preview, `.zip` export, and remote publishing consume the same in-memory/on-device static file map for the current content snapshot. Building, previewing, and exporting work completely offline; internet connectivity is used only when publishing to the user's chosen host.

## Thin Web Host & Stateless Browser Relay

There is no independent Go CMS database, server-side `content/content.json`, or `hugo` CLI backend.

- Native builds (Android APK, iOS IPA, Desktop) require **no Go HTTP server** at all and talk directly to Cloudflare, GitHub, ArvanCloud, and FTP/FTPS endpoints.
- For **Flutter Web** (`npm start` / `npm run dev` on port `46219` / `3000`), `apps/server_go/cmd/studio` serves only the static `apps/admin_flutter/build/web` bundle alongside stateless same-origin CORS/TCP relays (`/api/cloudflare-oauth/`, `/api/cloudflare-pages/`, `/api/arvan-s3/`, `/api/publish/ftp`) guarded by `Origin` checks. The relay never stores or logs credentials. Loopback Web builds automatically remember host connections in browser storage for the same origin. Hosted Web builds keep credentials in tab memory. In-progress OAuth state and PKCE verifiers remain in tab memory.

See [Publishing](docs/PUBLISHING.md) for host-specific details, incremental sync manifests, and OAuth PKCE settings.

GitHub sign-in in native and locally served Web builds uses GitHub Device Flow.
Enable Device Flow in a maintainer-owned GitHub OAuth App and build Flutter with
`--dart-define=GITHUB_OAUTH_CLIENT_ID=<public-client-id>`. Users explicitly
approve the displayed code on GitHub. Native builds contact GitHub directly.
Web builds need the local Go host on a loopback origin. The host forwards only
device authorization and token polling to fixed GitHub HTTPS endpoints, without
a callback or client secret. A static Web deployment can author, preview, and
export offline, but this sign-in flow requires the local host.

The current OAuth App requests `repo read:user` for existing private repository
and account operations. The `repo` scope is broad and is not limited to a single
repository. Organization policies can restrict access. A GitHub App can limit
access to selected repositories through installation permissions, but requires
validating repository creation and existing private import and publishing
workflows before switching. Use dedicated test repositories for acceptance.

AI theme and content generation normally needs no server-side key: the user can
save their own Gemini API key in Settings, where it is kept only in the local
secret store (encrypted on native platforms, browser storage on loopback Web,
tab memory on hosted Web) and sent per request to the local gateway in the
`X-Gemini-Api-Key` header. The gateway uses that key only for the current
request and never stores or logs it. A server-side `GEMINI_API_KEY` remains an
optional fallback for shared deployments. With a personal key saved, AI
features do not require Google sign-in.

## Sample content

**Start with Theme** fetches both AsanStarter sample files from its GitHub repository before saving a new site. When GitHub cannot be reached, setup uses the available local AsanStarter sample and tells the user. A missing or invalid file returned by GitHub stops the import and shows an error.

Each online sample import re-fetches the current file from the selected repository and ref. Requests use a unique URL and remove the matching sample URL from the app's sample Cache Storage first, so repeated imports do not reuse stale browser or app cache entries. Settings reports repository failures and preserves current content. Private repository reads use the existing locally stored GitHub token, which is sent only to `raw.githubusercontent.com` and `api.github.com` and is never forwarded across a redirect to another host; a redirect outside the GitHub content hosts is refused instead of being followed.

Run `bash scripts/prepare-theme-assets.sh` from the repository root before building the engine or running Flutter. The script stages the AsanStarter bundle and the canonical sample and media from the private Artist repository into ignored build input directories. Git must have read access to Artist, or set `ASAN_ARTIST_CHECKOUT` to an authorized local clone. Missing inputs stop the build preparation.
Public Web builds and unpublished Web verification both exclude Artist. For local Web verification from a clean checkout, run `bash scripts/prepare-theme-assets.sh --public-ci`. This stages only public AsanStarter assets and never fetches Artist. Use `flutter test --dart-define=ASAN_PUBLIC_CI=true` to skip only the test that requires the private sample. After `flutter build web --release --no-web-resources-cdn`, run `CHROME_BIN=/path/to/chrome node --test scripts/test/web-bilingual-import.test.mjs` from the root to verify live bilingual AsanStarter imports in clean browser profiles and persistence after reload. Distribute builds containing the private sample only to authorized recipients.

## Changes and checks

Keep product behavior in shared Flutter code behind clean interfaces (`StudioLocalStorage`, `StudioApiGateway`, `HostSecretStore`). When updating platform integrations or architecture rules, update implementation, tests (`go test ./...`, `flutter analyze --no-fatal-infos`, `flutter test`), and documentation together.
