# Implementation Roadmap

## Current Architecture Baseline

Asan Studio is a local-first Flutter application. Flutter owns CMS storage, sample initialization, editing, media handling, preview, ZIP export, and incremental publishing across Web, Android, and iOS. The embedded Hugo engine is the sole static-site renderer, compiled as `libasan_hugo.so` on native platforms and `engine.wasm` on Web. Go is used only for that engine and, on Web deployments, a thin static host and stateless browser CORS/TCP relay. There is no independent Go CMS/sync server and no required `hugo` CLI.

Builds, previews, and ZIP exports work offline from the same generated file map. Publishing sends incremental changes directly to the selected host, with a Web relay where browser transport requires it. Cloudflare uses a scoped API token. Credentials remain in platform-local storage and are not stored by the server.

## Milestones

### 1. Local-first authoring and embedded rendering (Implemented)
- Shared Flutter workflows provide site setup, local content and media storage, editing, preview, ZIP export, and publishing.
- Embedded Hugo renders sites on native platforms through Dart FFI and on Web through a Web Worker and WebAssembly.
- The Web Go host serves the static application and provides stateless browser relays. Native apps do not require a Go HTTP server.
- The canonical Sara Rahanjam sample is bundled only in authorized builds from the private Artist repository. Public releases stage public theme assets without Artist content.

### 2. Publishing and platform integrations (Implemented, ongoing verification)
- Incremental publishing supports Cloudflare Pages, GitHub Pages, ArvanCloud, and FTP/FTPS.
- Host credentials use native encrypted storage, same-origin browser storage for loopback Web, and tab memory for hosted Web.
- Platform-specific behavior stays at integration boundaries. Continue validating host permissions, browser transport, and credential handling as integrations evolve.

### 3. Release and quality verification (Ongoing)
- CI and the release workflow build and test Flutter targets and package the embedded engine with native and Web clients.
- Release artifacts include Android APK, Linux `.deb` and AppImage, Windows installer, macOS `.dmg`, standalone Flutter Web bundle, and platform-specific Web host packages.
- Continue physical-device and browser verification for offline editing, preview, media, and ZIP export. Keep documentation aligned with the actual workflow and available checks.

### 4. Product and theme development (Ongoing)
- Maintain the Atelier theme and its contract with the shared embedded Hugo renderer.
- Extend theme and publishing capabilities through Flutter-owned workflows while preserving the local-first architecture and shared generated output.
