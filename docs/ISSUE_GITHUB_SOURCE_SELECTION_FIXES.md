# Issue: Fix GitHub source selection — full dropdown in setup/backup, automatic theme source in publish

> **Revision (#33, 2026-12-20):** the maintainer asked that the GitHub
> sign-in/repo form in first-run setup look and behave like the one in
> Settings. Acceptance criterion 1 below ("no create form in setup") is
> therefore **superseded**: setup now offers selecting *or* creating a
> repository, private or public, exactly like the Settings backup dialog.
> Both forms are configured from the shared
> `GitHubSourceSelectorConfig` presets in `github_source_selector.dart`
> (`themeSource` / `backupDestination`) so they cannot drift apart again.
> Everything else in this record (backup validation on pick, publish theme
> source, locales) still applies. See GitHub #33.

**Status:** ✅ Implemented (2026-12-19) — all acceptance criteria met and
verified: analyze clean (0 errors/warnings), full `flutter test` 218/218,
772 keys × 24 locales. GitHub: #32 (awaiting commit/close).
**Note:** The bundle the maintainer tested was built before #31 landed, so
parts of the observed UI are older. The requirements below are the target
behavior regardless.

## Reported problems (2026-12-18)
1. Settings → GitHub backup: account is connected, but the repository
   dropdown is empty/disabled.
2. Publish: creating a repository is possible, but when the theme came from
   a private source, that source should be available automatically.
3. Setup: after signing in, the source picker is still a text box. It must
   be a dropdown of the user's sources to pick their private theme. No
   "create new source" there; private or public does not matter — the
   user's sources must be listed and selectable.

## Lead analysis (code)
- Backup dialog (`theme_import_dialog.dart` `_GitHubBackupDialog`) configures
  the shared selector with `privateOnly: true, requirePushAccess: true`;
  a user with no *private pushable* repo sees an empty dropdown (filters
  in `github_source_selector.dart` `_matchesFilters`).
- Setup (`setup_screen.dart:219`) passes `createPrivateByDefault: true`
  and leaves `showCreateForm` default true → create form is shown.
- Publish (`publish_screen.dart:634`) seeds `initialTarget` from
  `gitHubStatus.repoName` or `owner/slug`; `theme.repository` (the theme's
  origin, e.g. `arashashrafii/asan-starter-theme`) is never considered.

## Acceptance criteria
1. **Setup:** selector is a dropdown of ALL the user's repositories
   (private/public badge), no create form (`showCreateForm: false`), no
   private-only filter. Selecting a repo enables "Import Selected Theme"
   (existing `importThemeFromGitHub` path). Keep the advanced Import Theme
   dialog button (branch/subdir/ZIP).
2. **Backup (Settings):** dropdown lists ALL the user's repositories with
   clear private/public badges; choosing a public or non-writable repo must
   not silently succeed where backup needs write access — show a localized,
   actionable error when persistence/verification rejects it (existing
   `selectGitHubBackupRepository` error surface). Keep create-new (private
   by default). If there are genuinely no repos, show a localized empty
   state instead of a silent disabled control.
3. **Publish:** the theme source repository (`selectedTheme.repository`,
   normalized) is always present in the destination dropdown (marked as
   theme source) and is used as the initial target when no saved repo
   exists; a saved user choice still wins. Repos from #31 guidance box
   remain.
4. Tests: widget tests for setup dropdown/no-create/all-repos; backup lists
   all repos + error path for non-writable selection + empty state;
   publish preselects theme source when nothing saved. Existing tests
   updated. `flutter analyze --no-fatal-infos` + full `flutter test` pass.
5. Locales: new/changed strings in en+fa+all 22 world files (identical key
   sets; current count 768/locale). Completeness test green.

## Out of scope
Publisher logic, token storage, device flow, the #31 Pages guidance
content (keep it).

## Implementation record (2026-12-19)

### Setup (`setup_screen.dart`)
- On-page `GitHubSourceSelector` with the shared
  `GitHubSourceSelectorConfig.themeSource` preset (#33): all repositories are
  listed with their private/public badge, the inline create form is available
  (private by default, switchable to public), plus hint and empty state.
- Selecting a repository enables **Import Selected Theme**
  (`setup_github_import_theme_btn` → `importThemeFromGitHub`); the button is
  disabled while the selection is empty. Creating a repository updates the
  selection too.
- The advanced import dialog entry (`setup_import_theme_btn`, branch /
  subdirectory / ZIP) is kept.

### Backup (`theme_import_dialog.dart` `_GitHubBackupDialog`)
- Uses the shared `GitHubSourceSelectorConfig.backupDestination` preset (#33):
  same form, hint, empty state and refresh as setup; create-new stays
  available and private by default.
- **Filter decision:** dropped `privateOnly`/`requirePushAccess` from the
  dropdown. They could produce the reported empty disabled control for a
  connected account. The private+push constraint is now enforced on the pick
  instead of by hiding entries: every selection goes through
  `selectGitHubBackupRepository` → `verifyPrivateWritableRepository`; a
  rejected repository is not persisted, is discarded from the field
  (`selectionRevision`), and surfaces the localized
  `githubSource.backupRepoUnusable` error.
- Localized empty state (`githubSource.backupEmpty`) when the account has no
  repositories at all.
- Documented in the `_GitHubBackupDialog` doc comment.
- `GitHubSyncPanel` keeps its own `backupDestinationMode` filter for the
  AI-workflow backup form (not this dialog; out of scope).

### Publish (`publish_screen.dart`)
- `_themeSourceRepo(controller)` normalizes `selectedTheme.repository`
  (accepts URLs via `GitHubPagesPublisher.normalizeRepoReference`).
- Initial target: saved `gitHubStatus.repoName` wins; otherwise the theme
  source; otherwise `owner/slug`.
- `themeSourceRepo` is passed to the selector, so the theme source is always
  in the dropdown (even when the account cannot list it) and carries the
  localized `githubSource.themeSourceBadge` badge.
- The #31 Pages guidance box (`_GitHubPagesRequirements`) and the
  single-selector design are unchanged.

### Locales
- Final count: **772 keys per locale** (en, fa and all 22
  `world/*.dart`). New for this issue: `githubSource.backupEmpty`,
  `githubSource.backupRepoUnusable`, `githubSource.themeSourceBadge`,
  `setup.githubSourceTitle`, `setup.githubSourceSubtitle`,
  `setup.githubImportSelectedBtn` (the other `githubSource.*` selector
  strings came with the shared widget). `test/locale_completeness_test.dart`
  is green (6/6).

### Tests
- `test/github_source_selector_test.dart`: lists all repos with badges;
  create form; refresh; list error + retry; private-only widget contract;
  theme source always listed/badged; setup dropdown / no create form /
  import enabled on selection; backup lists all repos and rejects a
  non-writable pick; backup localized empty state; publish preselects the
  theme source with nothing saved; saved publish choice wins.
- `test/theme_import_dialog_test.dart`: unconfigured OAuth explanation,
  configured sign-in, public import, private-repo localized error.
- Full suite: **218 tests passed**; `flutter analyze --no-fatal-infos`:
  85 infos (pre-existing deprecation/lint), 0 errors, 0 warnings.

### Environment notes
- Ran with a writable Flutter SDK copy (`/tmp/flutter-sdk`, Flutter 3.50.1),
  `PUB_CACHE=/home/arash/.pub-cache`, `HOME` under `/tmp`,
  `--no-version-check --no-pub`.
- Not committed.
