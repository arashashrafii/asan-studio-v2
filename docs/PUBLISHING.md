# Static Export and Publishing Architecture

Asan Studio cleanly separates **embedded offline static generation**, **portable `.zip` export**, and **multi-host incremental publishing** so users can build and maintain websites completely offline on Android, iOS, Desktop, and Web with zero developer configuration or backend CMS server.

## 1. Offline Embedded Hugo Build & `.zip` Export

Implemented across `apps/server_go/engine/localhugo`, `apps/site/`, `apps/admin_flutter/lib/services/local_hugo_engine*.dart`, `apps/admin_flutter/lib/services/static_site_generator.dart`, and `apps/admin_flutter/lib/services/pure_dart_zip.dart`:

- **Embedded Hugo engine:** Web runs bundled Hugo WebAssembly (`engine.wasm`) inside a Web Worker; Android and Desktop call the bundled native Go/Hugo shared library (`libasan_hugo.so`) via Dart FFI (`local_hugo_engine_native.dart`), with `StaticSiteGenerator` available as a pure-Dart fallback.
- **Complete multi-page site output:** Generates `/index.html`, published page routes, collection list & paginated routes, item detail routes, `/assets/atelier.css`, `/sitemap.xml`, `/robots.txt`, `/favicon.svg`, and referenced `/media/<id>.webp` assets.
- **Standard PKZIP packaging (`PureDartZip`):** Encodes all generated files with IEEE 802.3 CRC-32 checksums and strict Zip Slip path validation (`validateEntryPath()`), ready for manual upload or sharing via `share_plus` / browser download (`file_export_helper.dart`).

## 2. Stateless Browser Relays (Flutter Web Only)

When running in a browser (`apps/server_go/cmd/studio`), the thin Go host serves the static Flutter Web bundle alongside Origin-guarded, zero-storage stateless relays that work around browser CORS/raw-TCP limits:

- **`/api/cloudflare-oauth/` & `/api/cloudflare-pages/`:** Statelessly forwards Cloudflare PKCE token exchange/revocation and Pages API requests without persisting or logging tokens.
- **`/api/arvan-s3/`:** Statelessly relays browser S3 requests signed client-side with AWS SigV4.
- **`/api/publish/ftp`:** Statelessly bridges browser requests to remote FTP/FTPS servers over TCP/TLS with private-IP SSRF protection.

- **Stateless well-known mobile links (`/.well-known/assetlinks.json`, `/.well-known/apple-app-site-association`):** Dynamically served by `apps/server_go` when `ANDROID_SHA256_FINGERPRINTS` or `APPLE_APP_IDS` are set (or statically from `build/web/.well-known/`), enabling verified Android App Links and iOS Universal Links for `https://asan-studio.raynab.ir/oauth/callback`.

Native apps (Android APK, iOS IPA, Desktop) do **not** use any Go HTTP server and connect directly to remote hosts over HTTPS or TCP/TLS.

## 3. Remote Hosting Providers (Incremental / Changes-Only Sync)

Every host compares the newly built static file tree against the remote state so subsequent deployments transfer only added or modified files and clean up deleted paths, allows customizing/constructing valid target project/repository/bucket names before publishing, and persists the final live site URL once the first publish completes:

The default Cloudflare flow asks the user to connect with OAuth and then publish. Account, project, and API-token overrides are under advanced options. On the first publish, Studio looks up the derived project name before attempting creation. If creation returns a server error, it checks whether Cloudflare already created the project before retrying once.

When Studio runs on `localhost`, `127.0.0.1`, or `[::1]`, it automatically remembers Cloudflare, GitHub Pages, ArvanCloud, and FTP/FTPS credentials in browser site data for that origin. Disconnect the host in Studio to remove its saved credentials. Hosted Web uses tab memory.

- **Cloudflare Pages (`cloudflare-pages`):** Supports **both** zero-config public OAuth PKCE (`19daf717fdf794dfcc0020abfc08dcd7`, callback `https://asan-studio.raynab.ir/oauth/callback`) **and** domain-independent Cloudflare API Tokens (with in-app token creation guidance and permissions guide). On Web, `/oauth/callback/index.html` bridges via `postMessage` (validating origin & popup window reference on receipt) and `BroadcastChannel` ack; on Android, verified App Links, `intent://` browser fallback, lifecycle resume, and `oauth.onCallback` deliver callbacks automatically; on iOS, `ASWebAuthenticationSession` and Universal Links forward callbacks directly into the app. Queries `/pages/assets/check-missing` so only changed/missing blobs keyed with Wrangler-compatible BLAKE3 hashes upload, and sends them in batches of up to 32 files and 2 MiB of raw file data. Larger individual files are sent separately. A batch that times out is split and retried. After production deployment, Studio displays the stable `.pages.dev` address assigned to the project. Studio checks that the public URL responds before reporting verified success. Credentials are encrypted via Android Keystore AES-GCM on Android, iOS Keychain on iOS, and stored according to the Web origin rules above.
- **GitHub Pages (`github-pages`):** Implemented in `apps/admin_flutter/lib/services/github_pages_publisher.dart` with guided `repo` PAT setup. Creates the repository if missing, enables GitHub Pages on `gh-pages`, rewrites project subpath links (`https://<user>.github.io/<repo>/`), compares Git blob SHA-1 hashes against the recursive remote tree, uploads blobs only for added/modified files, removes deleted files in one atomic commit (skipping commits if nothing changed), and shows the site URL. Studio checks the current commit’s Pages build and the public URL before reporting verified success. Repository and branch overrides are in advanced options.
- **GitHub source and data backup:** The destination is stored separately from the GitHub Pages publishing repository. A verified private theme source with push access may be selected automatically when no backup destination exists; public theme sources require choosing an existing private writable repository in Settings. Studio rechecks privacy and push access before every backup write, and the server-token GitHub backup fallback is disabled. When the backup destination is also the theme source repository, backup writes fail closed instead of overwriting or pruning theme source files whose paths overlap the backup layout (`themes/<theme-id>/…`, `backup/studio-content.json`, `asan-studio-backup.json`); identical source files are left untouched.
- **ArvanCloud Object Storage (`arvan-cloud`):** Implemented in `apps/admin_flutter/lib/services/arvan_cloud_publisher.dart` with guided Access/Secret Key setup and pure-Dart AWS SigV4 signing (`AwsSigV4Signer`). Creates the bucket (`public-read`), configures S3 static website hosting (`index.html` / `404.html`), diffs remote `ETag` and `.asan-studio-manifest.json` SHA-256 digests via `ListObjectsV2`, uploads only added/modified files, and deletes removed objects.
- **FTP / FTPS (`ftp`):** Implemented in `apps/admin_flutter/lib/services/ftp_publisher.dart` using passive FTP/explicit FTPS sockets on native targets (`ftp_transport_io.dart`) and the stateless `/api/publish/ftp` relay on Web (`ftp_transport_web.dart`). Tracks file digests via remote `.asan-studio-manifest.json` so subsequent publishes upload only changed/added files and remove deleted paths.
- **Offline `.zip` export** remains available across all platforms regardless of network connectivity.
