# Product Vision

## Mission

Make static websites effortless to manage for people who are not developers. An artist, photographer, writer, or small-business owner should be able to update a personal website directly from a phone or computer — without touching code, Git, a terminal, or complex hosting dashboards.

## Product Definition

Asan Studio is a **local-first, offline-capable content management and static site builder** written in **Flutter & Dart**, paired with an optional **Go + Hugo** desktop server. Every site owner gets full ownership of their content and generated static HTML/CSS/media output without any central SaaS dependency or subscription lock-in.

The bundled **Sara Rahanjam** portfolio (`content/content.json`) serves as the reference starter site.

## Target Audience

- **Non-technical site owners:** Manage pages, portfolio projects, articles, photo galleries, contact details, reading direction (`rtl` / `ltr`), and static site exports through one plain-language interface.

## Core User Journey

1. Open Asan Studio on Android, iOS, Desktop, or Web.
2. Start from the reference portfolio or initialize a new site with name, contact info, language, and reading direction.
3. Edit **Pages** and **Collections** using guided forms, rich text, and photo uploads.
4. Inspect the interactive live preview directly inside the app (or via `/preview/` on the Go desktop server).
5. Export the complete static website as a portable `.zip` archive — built 100% locally in Dart — or publish to a connected static host.

## Platform Experience

- **Mobile & Standalone Offline (`apps/admin_flutter`):** Pure Flutter & Dart execution means Android (`asan-studio.apk`) and iOS (`asan-studio-unsigned.ipa`) handle editing, image processing, static HTML generation (`StaticSiteGenerator`), and `.zip` packaging (`PureDartZip`) completely offline with zero external runtime dependencies.
- **Desktop Server (`apps/server_go` + `apps/site`):** Single native Go binaries for Windows, macOS, and Linux serve the Flutter Web dashboard, persist directly to `content/content.json`, and run native Hugo builds cleanly on port `3000`.

## Product Principles

1. **Offline-first & portable:** Everything runs locally on the owner's device; static output works on any standard static host.
2. **Content separated from presentation:** Canonical content stays portable across renderers and themes.
3. **Zero central lock-in:** No Studio-hosted database or proprietary runtime required to run the finished website.

## Exclusions

- Visual freeform drag-and-drop page builders, arbitrary raw HTML/CSS editing, unverified third-party theme execution, multi-tenant cloud SaaS hosting, or e-commerce.
