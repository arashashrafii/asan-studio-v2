# Contributing to Asan Studio

## One application across platforms

Flutter owns all CMS state, local storage, setup, rich editing, media resizing, site builds, preview, `.zip` export, and remote publishing workflows across Android, iOS, Desktop, and Web. Every authoring workflow works 100% offline with zero developer backend server.

Keep platform-specific code strictly at integration boundaries such as encrypted credential storage, file pickers, browser popups, OAuth callbacks, S3/FTP browser transport relays, and native FFI libraries. Record differences in capability in the relevant documentation and share the workflow above that boundary.

## Embedded Hugo builds

Static generation runs embedded inside the app across supported platforms using Go templates shared from `apps/site` through `apps/server_go/engine/localhugo`:

- **Android & Desktop:** Compiles `localhugo` via cgo (`libasan_hugo.so`) using `bash tool/build_hugo_engine.sh android|desktop` so Hugo executes in-process through Dart FFI, with `StaticSiteGenerator` as fallback.
- **Flutter Web:** Compiles `localhugo` into Go WebAssembly (`engine.wasm`) executed inside a Web Worker with an in-memory filesystem (`browserfs`), cached for offline use alongside bundled sample assets. Build with `npm ci` at the repository root and `bash tool/build_hugo_engine.sh web` inside `apps/admin_flutter`. Run `npm run test:web-offline` with Chrome installed to verify offline preview navigation, images, and `.zip` export.

Preview, `.zip` export, and remote publishing consume the same in-memory/on-device static file map for the current content snapshot. Building, previewing, and exporting work completely offline; internet connectivity is used only when publishing to the user's chosen host.

## Thin Web Host & Stateless Browser Relay

There is no independent Go CMS database, server-side `content/content.json`, or `hugo` CLI backend.

- Native builds (Android APK, iOS IPA, Desktop) require **no Go HTTP server** at all and talk directly to Cloudflare, GitHub, ArvanCloud, and FTP/FTPS endpoints.
- For **Flutter Web** (`npm start` / `npm run dev` on port `46219` / `3000`), `apps/server_go/cmd/studio` serves only the static `apps/admin_flutter/build/web` bundle alongside stateless same-origin CORS/TCP relays (`/api/cloudflare-oauth/`, `/api/cloudflare-pages/`, `/api/arvan-s3/`, `/api/publish/ftp`) guarded by `Origin` checks. The relay never stores or logs credentials. Loopback Web builds automatically remember host connections in browser storage for the same origin. Hosted Web builds keep credentials in tab memory. In-progress OAuth state and PKCE verifiers remain in tab memory.

See [Publishing](docs/PUBLISHING.md) for host-specific details, incremental sync manifests, and OAuth PKCE settings.

GitHub Pages sign-in uses a GitHub OAuth App configured on the Web host. Set
`GITHUB_OAUTH_CLIENT_ID` and `GITHUB_OAUTH_CLIENT_SECRET` in the host environment.
Register `https://<public-host>/api/github-oauth/callback` as the OAuth app's
authorization callback URL; set `GITHUB_OAUTH_REDIRECT_URI` to that exact URL, or
set `APP_URL` to the public origin and let the host derive the path. OAuth tokens
are exchanged through short-lived, one-time in-memory sessions (two minutes) and
are returned directly to Flutter, which stores them via `HostSecretStore`. The Web
gateway does not persist or log OAuth tokens.

For local Web verification, register `http://127.0.0.1/api/github-oauth/callback`
and set `GITHUB_OAUTH_REDIRECT_URI` to
`http://127.0.0.1:46219/api/github-oauth/callback`. GitHub supports a loopback
redirect port for local apps; use `127.0.0.1` instead of `localhost`.

Native Android and iOS builds use GitHub's Device Flow directly, so they do not
need a gateway or embedded client secret. Enable **Device Flow** in the same
GitHub OAuth App settings and build with
`--dart-define=GITHUB_OAUTH_CLIENT_ID=<client-id>`. This public client ID is
included in the app binary; never put the OAuth client secret in a native build.
Users approve access on GitHub with the displayed one-time code. The resulting
token is kept in the platform's encrypted local credential store.

## Sample content

**Start with Theme** fetches both AsanStarter sample files from its GitHub repository before saving a new site. When GitHub cannot be reached, setup uses the available local AsanStarter sample and tells the user. A missing or invalid file returned by GitHub stops the import and shows an error.

Run `bash scripts/prepare-theme-assets.sh` from the repository root before building the engine or running Flutter. The script stages the AsanStarter bundle and the canonical sample and media from the private Artist repository into ignored build input directories. Git must have read access to Artist, or set `ASAN_ARTIST_CHECKOUT` to an authorized local clone. Missing inputs stop the build preparation.
Public Web builds and unpublished Web verification both exclude Artist. For local Web verification from a clean checkout, run `bash scripts/prepare-theme-assets.sh --public-ci`. This stages only public AsanStarter assets and never fetches Artist. Use `flutter test --dart-define=ASAN_PUBLIC_CI=true` to skip only the test that requires the private sample. After `flutter build web --release --no-web-resources-cdn`, run `CHROME_BIN=/path/to/chrome node --test scripts/test/web-bilingual-import.test.mjs` from the root to verify live bilingual AsanStarter imports in clean browser profiles and persistence after reload. Distribute builds containing the private sample only to authorized recipients.

## Changes and checks

Keep product behavior in shared Flutter code behind clean interfaces (`StudioLocalStorage`, `StudioApiGateway`, `HostSecretStore`). When updating platform integrations or architecture rules, update implementation, tests (`go test ./...`, `flutter analyze --no-fatal-infos`, `flutter test`), and documentation together.
