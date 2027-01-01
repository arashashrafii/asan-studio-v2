# Contributing to Asan Studio

## One application across platforms

Flutter owns all CMS state, local storage, setup, rich editing, media resizing, site builds, preview, `.zip` export, and remote publishing workflows across Android, iOS, Desktop, and Web. Every authoring workflow works 100% offline with zero developer backend server.

Keep platform-specific code strictly at integration boundaries such as encrypted credential storage, file pickers, browser popups, OAuth callbacks, S3/FTP browser transport relays, and native FFI libraries. Record differences in capability in the relevant documentation and share the workflow above that boundary.

## Embedded Hugo builds

Static generation runs embedded inside the app across supported platforms using Go templates shared from `apps/site` through `apps/server_go/engine/localhugo`:

- **Android & Desktop:** Compiles `localhugo` via cgo (`libasan_hugo.so`) using `bash tool/build_hugo_engine.sh android|desktop` so Hugo executes in-process through Dart FFI. Embedded Hugo is the only renderer on every platform — there is no Dart fallback renderer. If the engine is unavailable (for example, a local `flutter run` desktop build without the copied `libasan_hugo.so`/`.dll`/`.dylib` next to the executable) or the build fails, the app shows a localized engine error (`preview.engineUnavailable` / `preview.engineFailed`) and caches no substitute output; build the engine with `tool/build_hugo_engine.sh` for local runs.
- **Flutter Web:** Compiles `localhugo` into Go WebAssembly (`engine.wasm`) executed inside a Web Worker with an in-memory filesystem (`browserfs`), cached for offline use alongside bundled sample assets. Build with `npm ci` at the repository root and `bash tool/build_hugo_engine.sh web` inside `apps/admin_flutter`. Run `npm run test:web-offline` with Chrome installed to verify offline preview navigation, images, and `.zip` export.

On Settings reset, Asan Studio prunes non-bundled entries from its `asan-hugo-sample-v1` Cache Storage cache and preserves URLs in the current asset manifest. It does not touch other cache names. The current Flutter Web service worker unregisters itself, so the release bundle is not stored in a separate app cache. Bundled entries are cached during offline-media service hydration on app load; root-bundle reads remain available if Cache Storage is unavailable.

Preview, `.zip` export, and remote publishing consume the same in-memory/on-device static file map for the current content snapshot. Building, previewing, and exporting work completely offline; internet connectivity is used only when publishing to the user's chosen host.

## Offline Web storage and full-site repository imports

Web stores large theme bundles, custom theme metadata, editor content/drafts,
active theme and media in an origin-local IndexedDB object store. The platform
boundary uses bounded string chunks and transactional grouped writes. Legacy
SharedPreferences values migrate on first read only if no newer record exists;
legacy cleanup follows successful commit/readback, and tombstones prevent old
values from reappearing after deletion. Compare-and-write revisions prevent concurrent tabs from overwriting merged theme metadata or media. Native storage remains SharedPreferences: writes are serialized within the application process and reported failures attempt rollback, but native storage does not guarantee crash-atomicity or cross-process transactions.
Do not write credentials to this data store or log imported content.

Theme-only remains the default. A nonstarter repository site import requires
an explicit checkbox and replacement confirmation. Use the fetched repository
snapshot (including the exact selected ref and subdirectory), validate the
sample JSON, validate referenced media, run embedded Hugo, and atomically commit
theme, site content, media and active theme. Repository-native samples keep the
original recorded languages; the public AsanStarter bilingual demo still uses
its paired files. Prefer an explicit relative `sample` file in `theme.json`;
legacy repositories may resolve a unique valid native content file under
`data/`. Ambiguous, missing, invalid or conflicting samples fail without
substituting the private bundled Artist sample. Public catalog search does not
remove an installed local theme: a missing/404 remote may be private or simply
offline. The Web browser test uses generated data and never includes private
bundled sample material in CI or in a published preview.

## Thin Web Host & Stateless Browser Relay

There is no independent Go CMS database, server-side `content/content.json`, or `hugo` CLI backend.

- Native builds (Android APK, iOS IPA, Desktop) require **no Go HTTP server** at all and talk directly to Cloudflare, GitHub, ArvanCloud, and FTP/FTPS endpoints.
- For **Flutter Web** (`npm start` / `npm run dev` on port `46219` / `3000`), `apps/server_go/cmd/studio` serves only the static `apps/admin_flutter/build/web` bundle alongside stateless same-origin CORS/TCP relays (`/api/cloudflare-pages/`, `/api/arvan-s3/`, `/api/publish/ftp`) guarded by `Origin` checks. The relay never stores or logs credentials. Loopback Web builds automatically remember host connections in browser storage for the same origin. Hosted Web builds keep credentials in tab memory.

Cloudflare connects with a user-pasted scoped API token only — there is no Cloudflare OAuth app, fixed redirect URI, or PKCE state to configure or store (see `docs/ISSUE_CLOUDFLARE_AUTH_NO_FIXED_DOMAIN.md`). The publish screen links to Cloudflare's token-creation page and verifies the token by listing accounts before storing it through the same platform secret store as every other host credential.

See [Publishing](docs/PUBLISHING.md) for host-specific details and incremental sync manifests.

GitHub sign-in in native and locally served Web builds uses GitHub Device Flow
with the project-owned GitHub App client ID bundled into official builds, so
users do not need a build-time setting. Maintainers can override it with
`--dart-define=GITHUB_OAUTH_CLIENT_ID=<public-client-id>` when building a
different GitHub App. Users explicitly approve the displayed code on GitHub.
Native builds contact GitHub directly.
Web builds need the local Go host on a loopback origin. The host forwards only
device authorization (including Flutter's `offline_access` request), token
polling and renewal to fixed GitHub HTTPS endpoints, without
a callback or client secret. A static Web deployment can author, preview, and
export offline, but this sign-in flow requires the local host.

The current client ID belongs to the official GitHub App `asan-studio-app`
(`https://github.com/apps/asan-studio-app`). Its user tokens have no OAuth
`repo` scope. Repository access is granted by installing the App on the user
account or organization and selecting repositories (all repositories or only
selected repositories). The App needs Metadata read for repository listing,
Contents read/write for private theme import and Git pushes, Repository
creation write for creating repositories, and Pages plus Administration write
for automatic GitHub Pages setup.

Non-technical users can connect from the shared GitHub source selector:
sign in with the Device Flow code, then use **Grant access to repositories**
to open the official App installation page, choose the correct personal
account or organization, and approve either **All repositories** or
**Only select repositories**. On app resume, the selector refreshes
`GET /user/installations` and, for every active installation,
`GET /user/installations/{installation_id}/repositories` (paginated with
`per_page=100`) and removes duplicate repositories by repository id. Use
**Manage repository access** to change an existing installation selection in
GitHub. Search by owner or repository name. If the browser or device does not
signal a return, use the **Refresh** button to re-read access; login, window
focus, or selecting a UI option is never treated as proof of access.

After the App owner changes repository permissions, existing installations
may still show **No permissions** until their owner accepts **Review request**
on the installation settings page. Updating the App registration and signing
in again do not grant those permissions to an existing installation.

For the [Issue #40](https://github.com/arashashrafii/asan-studio-v2/issues/40)
live check, grant access to a dedicated private test repository containing a
known-good theme (`studioContractVersion: "1"` in `theme.json`). Confirm that
the selector lists it as private, then import it and verify that the theme
appears in Studio. Test Backup separately against a private repository approved
for test writes and verify the resulting commit in GitHub. Successful reads
alone prove neither theme compatibility nor write access.

Organization installs may require approval by an organization owner/admin.
Only an explicit approval response is shown as pending; an empty list alone
does not prove that an administrator received a request. Failure to verify
an App grant never falls back to the general user repository list. Users can
switch accounts without stale repository responses from a previous account
because repository loading is guarded by an account revision. Backup
destinations still require a private repository with verified write access;
viewing a repository and writing to it remain separate checks.

Setup, Publish, theme import, Settings backup, and sync share
`GitHubSourceSelector` for account controls, repository selection, refresh,
and creation. Configure context-specific hints, filters, and callbacks through
the shared widget. Update the cross-consumer widget tests in
`github_source_selector_test.dart` when reviewing changes to this form.
Backup destinations require a private repository and verified write access
before the app saves the selection.

AI theme and content generation normally needs no server-side key: the user can
save their own Gemini API key in Settings, where it is kept only in the local
secret store (encrypted on native platforms, browser storage on loopback Web,
tab memory on hosted Web) and sent per request to the local gateway in the
`X-Gemini-Api-Key` header. The gateway uses that key only for the current
request and never stores or logs it. A server-side `GEMINI_API_KEY` remains an
optional fallback for shared deployments, configured on the server; it is not
enabled by Google sign-in. AI features are own-API-key-only from the user's
point of view: create a key in Google AI Studio
(`https://aistudio.google.com/apikey`), copy it, and paste it into Settings to
save it. With a personal key saved, AI features do not require Google sign-in.

## Sample content

**Start with Theme** fetches both AsanStarter sample files from its GitHub repository before saving a new site. When GitHub cannot be reached, setup uses the available local AsanStarter sample and tells the user. A missing or invalid file returned by GitHub stops the import and shows an error. Importing `arashashrafii/asan-starter-theme` from GitHub in the dashboard offers the same demo content behind an explicit confirmation (theme-only or theme + demo data; demo data replaces current content), and Settings **Import Theme Example Data** for AsanStarter uses the same bilingual fetch as setup, falling back to the installed theme files when GitHub is unreachable.

Theme-static assets referenced by content (for example the AsanStarter demo's `/images/sample-*.jpg`, `/images/logo.svg`, and `/favicon.svg`) are resolved from the selected theme's `static/` files into the same build file map used for preview, ZIP export, and publishing on every platform — embedded Hugo (native FFI and the Web worker) is the only renderer. CMS user media under `/media/` keeps its existing behavior. Sample parsing preserves the demo home route (`heroTitle`, optional `heroImage`, and `fallbackCollection` heading), site `logo`/`favicon`, contract nav titles, listing headings, item eyebrows, and item `link` fields through `ContentV2` into both projections, so renaming the site during setup never loses the home page.

Each online sample import re-fetches the current file from the selected repository and ref. Requests use a unique URL and remove the matching sample URL from the app's sample Cache Storage first, so repeated imports do not reuse stale browser or app cache entries. Settings reports repository failures and preserves current content. Private repository reads use the existing locally stored GitHub token, which is sent only to `raw.githubusercontent.com` and `api.github.com` and is never forwarded across a redirect to another host; a redirect outside the GitHub content hosts is refused instead of being followed.

Run `bash scripts/prepare-theme-assets.sh` from the repository root before building the engine or running Flutter. The script stages the AsanStarter bundle and the canonical sample and media from the private Artist repository into ignored build input directories. Git must have read access to Artist, or set `ASAN_ARTIST_CHECKOUT` to an authorized local clone. Missing inputs stop the build preparation.
Public Web builds and unpublished Web verification both exclude Artist. For local Web verification from a clean checkout, run `bash scripts/prepare-theme-assets.sh --public-ci`. This stages only public AsanStarter assets and never fetches Artist. Use `flutter test --dart-define=ASAN_PUBLIC_CI=true` to skip only the test that requires the private sample. After `flutter build web --release --no-web-resources-cdn`, run `CHROME_BIN=/path/to/chrome node --test scripts/test/web-bilingual-import.test.mjs` from the root to verify live bilingual AsanStarter imports in clean browser profiles and persistence after reload. Distribute builds containing the private sample only to authorized recipients.

## Changes and checks

Flutter generates Android's `local.properties` and iOS's
`Flutter/Generated.xcconfig` and `Flutter/flutter_export_environment.sh` during
local setup and builds. They contain machine-specific paths and are ignored by
Git. Use the Flutter CLI on the target platform to generate them in a new
checkout before opening the native project directly.

Keep product behavior in shared Flutter code behind clean interfaces (`StudioLocalStorage`, `StudioApiGateway`, `HostSecretStore`). When updating platform integrations or architecture rules, update implementation, tests (`go test ./...`, `flutter analyze --no-fatal-infos`, `flutter test`), and documentation together.

Repository Web media validation uses bounded asynchronous native browser decoding for valid PNG/JPEG/WebP, with structural CRC/length/end-marker checks before pixel decoding and progress between batches. Native builds retain the full Dart decoder. Animated APNG/WebP are decoded frame-by-frame using WebCodecs where available, with an existing bounded Dart full-frame fallback only for unavailable APIs or formats. The existing per-entry ZIP limit (64 MiB) and total pixel budget are retained; it is not an image forensic validator: crafted incomplete JPEG entropy with a fabricated EOI can be accepted by ordinary decoders, including the previous Dart decoder. Do not claim stronger forensic guarantees.

### GitHub Device Flow transport handling

Native authorization uses the platform DNS and normal TLS validation. A verified
DNS lookup failure during token polling can be retried at the GitHub-provided
interval (up to three retries per consecutive failure sequence, before expiry).
An ambiguous timeout or other transport failure ends the attempt with a safe
localized message and a manual sign-in retry. No token, device code, or raw
transport exception is shown. Persistent device DNS issues still require checking
the device network/VPN. The narrow Import Theme dialog stacks its source tabs
vertically; the device verification content scrolls.

The subsequent repository read (metadata, tree and blobs) is a separate failure
boundary. Each request has a two-minute caller deadline covering headers and body;
the deadline signals the AbortableRequest (http 1.6) and cancels any active
or late response reader. The native redirect guard preserves the abort signal
on trusted hops and stops before following a late redirect. Native DNS/openUrl
may still be pending in the OS until it returns. DNS, connection, timeout,
rate-limit and HTTP errors use localized messages without provider payloads
in the theme importer and repository selector.
An unsuccessful fetch leaves the current theme and site data unchanged.
The importer resets its busy state so the existing Import and Cancel controls
can be used; it does not automatically replay a failed request, force a new
sign-in, or bypass normal TLS or the existing token destination guard.
This cannot repair persistent device DNS or a VPN configuration that excludes the app.
