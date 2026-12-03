# ADR-0004: Studio Theme Contract and Content Separation

**Status:** Accepted — active across Flutter/Dart (`apps/admin_flutter`), Go (`apps/server_go`), and Hugo (`apps/site`).

## Context

Asan Studio separates customer website presentation from canonical site content so the same validated JSON content can render identically through:

1. **Pure Dart (`StaticSiteGenerator`)** inside standalone mobile (Android/iOS), desktop, and web builds.
2. **Go + Hugo (`HugoSiteBuilder` + `apps/site/layouts/`)** on the optional desktop server.

Without a clear boundary, theme styling, block placement, or layout preferences could leak into content records or couple content to a single renderer.

## Decision

1. **Keep content and theme metadata separate:** Canonical `ContentV2` models (`apps/admin_flutter/lib/models/content_v2.dart` and `apps/server_go/internal/domain/content.go`) store site data, pages, collections, and items; `theme_config.dart` and `ThemeState` manage theme identity (`Atelier v1.0.0`) and diagnostics.
2. **Identify page blocks via stable `placementId`:** Each block carries a UUID `placementId` so layout and preview references track blocks stably across edits and reordering.
3. **Use finite validated design tokens:** Theme colors (`background`, `foreground`, `accent`) are validated hex values rather than arbitrary CSS injection.
4. **Enforce dual-renderer parity:** `Atelier v1.0.0` route roles (`home`, `page`, `collectionList`, `collectionItem`), RTL/LTR `<html lang dir>` semantics, and block rendering (`richText`, `image`, `gallery`, `collectionView`) are maintained in parity across both Dart (`StaticSiteGenerator`) and Hugo (`apps/site/layouts/`).
5. **Fail closed on invalid content/tokens:** Invalid routes, media paths, link schemes, or color tokens are rejected by validation or fall back safely to verified defaults rather than silently producing broken HTML.

## Consequences

- Mobile and desktop offline exports generate full static websites with identical Atelier styling and routing, completely self-contained in Dart without external toolchains.
- Application shell branding (`asan_studio_logo.svg`, `studio_theme.dart`) stays strictly isolated from customer website palettes.
- Future additional themes must satisfy [Studio Theme Contract v1](THEME_CONTRACT_V1.md) across both renderers before selection.

## Alternatives Considered

- **Mixing theme CSS/HTML directly inside content items:** Rejected because it breaks portability and prevents safe validation.
- **Mapping blocks by array index or display label:** Rejected because reordering blocks or renaming sections would break references; UUID `placementId` is stable.
- **Allowing arbitrary unverified third-party template execution on mobile:** Rejected for security, offline determinism, and cross-platform reliability.
