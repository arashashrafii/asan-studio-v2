# Issue: Unified GitHub source selector (repo dropdown + create) in setup, publish, and settings

**Status:** ✅ Closed by lead (2026-12-18) — implemented A–D and verified:
shared `GitHubSourceSelector` used in setup, publish (with GitHub Pages
guidance) and settings backup dialog (private filter); 12 new keys,
768 keys × 24 locales; analyze clean; full flutter test 211/211. GitHub:
#31 (closed).

## Request
After connecting GitHub, the user expects every source (repository) in one
dropdown, plus the ability to create a new source when needed, in three
places:
1. Initial setup form: pick a **private** theme repository from GitHub.
2. Publish form: choose the destination project/repository, satisfy
   GitHub Pages requirements, and publish the site there.
3. Bottom of Settings: create/select a **private** repository for backup.

## Verified current behavior (lead)
- Setup: theme import exists via `theme_import_dialog` (repo dropdown after
  sign-in, private badge, ZIP tab) but the setup screen itself only lists
  installed themes; no repo dropdown on the page.
- Publish: the GitHub Pages card embeds `GitHubSyncPanel`
  (`showPagesPublishButton: true`) with repo dropdown, create-repo
  (public/private), push/pull and Pages publishing (`GitHubPagesPublisher`
  ensures the Pages branch and enables Pages). No visible Pages-requirements
  guidance before publishing.
- Settings backup dialog: `GitHubSyncPanel(backupDestinationMode: true)`
  lists only private pushable repos, allows creating a repo, and persists
  the chosen destination.

## Approved plan
- **A** Shared "GitHub source" widget: repo dropdown (all repos), "create new
  source" (private/public) and refresh; reused by all three places so
  behavior is consistent.
- **B** Setup: after connecting, an on-page repo dropdown (private/public
  badge) with create-repository, feeding the theme import flow.
- **C** Publish: show GitHub Pages requirements (root `<owner>.github.io`
  vs `gh-pages` branch, branch selection, Pages activation) in the card and
  use the shared dropdown for the destination repo.
- **D** Settings: same widget for the backup destination, filtered to private
  repos with push access, persisting the choice.

## Constraints
Keep the existing publisher logic (incremental delta publishing, Pages
enablement) unchanged; this is UI/selection consolidation plus guidance.
All new strings localized (en+fa and all 22 world locales; completeness
test must stay green). No new server dependency.
