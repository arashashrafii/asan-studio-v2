import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../models/theme_config.dart';
import '../services/api_client.dart';
import '../services/github_pages_publisher.dart';
import '../services/theme_sample_service.dart';
import '../state/studio_controller.dart';
import 'github_connection_controls.dart';
import 'github_request_error_message.dart';
import 'github_source_selector.dart';
import 'github_sync_panel.dart';
import 'studio_ui.dart';

/// Opens the custom Hugo theme importer dialog supporting public/private GitHub
/// repositories (1-click GitHub OAuth) and local `.zip` theme bundles.
Future<InstalledTheme?> showCustomThemeImportDialog(
  BuildContext context,
  StudioController controller, {
  bool applyImmediately = true,
}) {
  return showDialog<InstalledTheme?>(
    context: context,
    builder: (_) => _CustomThemeImportDialog(
      controller: controller,
      applyImmediately: applyImmediately,
    ),
  );
}

/// Opens the AI-Studio-style GitHub Sync & Backup dialog directly from Settings.
Future<void> showGitHubBackupDialog(
  BuildContext context,
  StudioController controller,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _GitHubBackupDialog(controller: controller),
  );
}

class _CustomThemeImportDialog extends StatefulWidget {
  final StudioController controller;
  final bool applyImmediately;

  const _CustomThemeImportDialog({
    required this.controller,
    required this.applyImmediately,
  });

  @override
  State<_CustomThemeImportDialog> createState() =>
      _CustomThemeImportDialogState();
}

class _CustomThemeImportDialogState extends State<_CustomThemeImportDialog> {
  int _tab = 0; // 0 = GitHub, 1 = ZIP
  late bool _applyImmediately;
  bool _loadRepositoryContent = false;
  bool _busy = false;
  String? _error;
  String? _mediaProgress;
  List<GitHubRepoSummary> _repos = const [];

  final _repoCtrl = TextEditingController();
  final _branchCtrl = TextEditingController();
  final _subdirCtrl = TextEditingController();

  StudioController get controller => widget.controller;

  /// Strips `Exception:`-style prefixes (e.g. from generic `Exception(...)`)
  /// so raw plumbing never reaches the banner verbatim.
  static String _stripErrorPrefix(String text) {
    var result = text.trim();
    while (result.startsWith('Exception:')) {
      result = result.substring('Exception:'.length).trim();
    }
    return result;
  }

  static bool _isNotConfiguredError(Object error) {
    // Developer-facing build instructions from the OAuth layer
    // (e.g. "build with --dart-define=GITHUB_OAUTH_CLIENT_ID=...") must
    // never reach the UI; they are mapped to a localized message instead.
    final text = error.toString();
    return text.contains('requires a configured local build') ||
        text.contains('GITHUB_OAUTH_CLIENT_ID') ||
        text.contains('GitHub OAuth is not configured') ||
        text.contains('not configured on the server') ||
        text.contains('Sign-in configuration changed');
  }

  String _friendlyImportError(Object error) {
    final l10n = context.l10n;
    final requestMessage = githubRequestErrorMessage(l10n, error);
    if (requestMessage != null) return requestMessage;
    if (_isNotConfiguredError(error)) {
      return l10n.t('themeImport.signInUnavailableHint');
    }
    final text = _stripErrorPrefix(error.toString());
    final lower = text.toLowerCase();
    final status = error is ApiException ? error.statusCode : null;
    // GitHub answers 404 for private repos without access, 401 for bad/missing
    // credentials, and 403 for blocked access (but also for rate limits,
    // which stay readable as-is below).
    final repoNotAccessible =
        status == 404 ||
        status == 401 ||
        (status == 403 && !lower.contains('rate limit'));
    if (repoNotAccessible || lower.contains('not found')) {
      return l10n.t('themeImport.privateRepoAccessError');
    }
    return text;
  }

  @override
  void initState() {
    super.initState();
    _applyImmediately = widget.applyImmediately;
  }

  @override
  void dispose() {
    _repoCtrl.dispose();
    _branchCtrl.dispose();
    _subdirCtrl.dispose();
    super.dispose();
  }

  /// Returns true to also load demo content, false for theme-only, and
  /// null when the user cancels. The official starter retains its prompt.
  /// Other origins only opt in via the explicit content checkbox; in either
  /// case the irreversible site-content replacement is confirmed.
  Future<bool?> _confirmStarterDemoImport(String repo) async {
    final officialStarter = ThemeSampleService.isAsanStarterRepository(repo);
    if (!_applyImmediately || (!officialStarter && !_loadRepositoryContent))
      return false;
    final l10n = context.l10n;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          l10n.t(
            officialStarter
                ? 'themeImport.starterDemoTitle'
                : 'themeImport.repositoryContentTitle',
          ),
        ),
        content: Text(
          l10n.t(
            officialStarter
                ? 'themeImport.starterDemoDesc'
                : 'themeImport.repositoryContentDesc',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.t('app.cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.t('themeImport.themeOnlyBtn')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.t('themeImport.withDemoBtn')),
          ),
        ],
      ),
    );
  }

  Future<void> _importFromGitHub() async {
    final repo = _repoCtrl.text.trim();
    if (repo.isEmpty || _busy) return;
    final loadDemo = await _confirmStarterDemoImport(repo);
    if (loadDemo == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _mediaProgress = null;
    });
    try {
      final imported = await controller.importThemeFromGitHub(
        repoFullName: repo,
        branch: _branchCtrl.text.trim().isEmpty
            ? null
            : _branchCtrl.text.trim(),
        subdirectory: _subdirCtrl.text.trim().isEmpty
            ? null
            : _subdirCtrl.text.trim(),
        applyImmediately: _applyImmediately,
        loadExampleData: loadDemo,
        onMediaProgress: (done, total) {
          if (mounted && total > 0)
            setState(() => _mediaProgress = '$done/$total');
        },
      );
      if (mounted) {
        Navigator.of(context).pop(imported);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _friendlyImportError(e);
      });
    }
  }

  Future<void> _pickAndImportZip() async {
    if (_busy) return;
    final l10n = context.l10n;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final bytes = result.files.first.bytes;
    if (bytes == null) {
      setState(() => _error = l10n.t('settings.readFileFailed'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final imported = await controller.importThemeFromZipBytes(
        bytes,
        applyImmediately: _applyImmediately,
      );
      if (mounted) {
        Navigator.of(context).pop(imported);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _stripErrorPrefix(e.toString());
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      key: const ValueKey('custom_theme_import_dialog'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Row(
        children: [
          Icon(Icons.folder_zip_outlined, color: scheme.primary),
          const SizedBox(width: StudioSpacing.sm),
          Expanded(child: Text(l10n.t('themeImport.dialogTitle'))),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.t('themeImport.dialogSubtitle'),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: StudioSpacing.md),
              SegmentedButton<int>(
                direction:
                    MediaQuery.sizeOf(context).width < 540 ||
                        MediaQuery.textScalerOf(context).scale(14) > 18
                    ? Axis.vertical
                    : Axis.horizontal,
                segments: [
                  ButtonSegment<int>(
                    value: 0,
                    icon: const Icon(Icons.code_rounded, size: 16),
                    label: Text(l10n.t('themeImport.tabGitHub')),
                  ),
                  ButtonSegment<int>(
                    value: 1,
                    icon: const Icon(Icons.archive_outlined, size: 16),
                    label: Text(l10n.t('themeImport.tabZip')),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: _busy
                    ? null
                    : (sel) => setState(() {
                        _tab = sel.first;
                        _error = null;
                      }),
              ),
              const SizedBox(height: StudioSpacing.md),
              if (_tab == 0) ...[
                GitHubSourceSelector(
                  controller: controller,
                  busy: _busy,
                  config: GitHubSourceSelectorConfig.themeImport,
                  selectedRepo: _repoCtrl.text.trim(),
                  defaultNewRepoName: controller.derivedCloudflareProjectName,
                  dropdownKey: const ValueKey('github_import_repo_dropdown'),
                  onReposLoaded: (repos) => _repos = repos,
                  onRepoChanged: (repo) {
                    final match = _repos
                        .where((r) => r.fullName == repo)
                        .firstOrNull;
                    setState(() {
                      _repoCtrl.text = repo;
                      if (match != null) _branchCtrl.text = match.defaultBranch;
                    });
                  },
                ),
                const SizedBox(height: StudioSpacing.md),
                TextField(
                  key: const ValueKey('github_import_repo_input'),
                  controller: _repoCtrl,
                  enabled: !_busy,
                  onChanged: (_) => setState(() {}),
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: l10n.t('themeImport.repoLabel'),
                    hintText: 'owner/my-asan-theme',
                  ),
                ),
                const SizedBox(height: StudioSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('github_import_branch_input'),
                        controller: _branchCtrl,
                        enabled: !_busy,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: l10n.t('themeImport.branchLabel'),
                          hintText: 'main',
                        ),
                      ),
                    ),
                    const SizedBox(width: StudioSpacing.sm),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('github_import_subdir_input'),
                        controller: _subdirCtrl,
                        enabled: !_busy,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: l10n.t('themeImport.subdirLabel'),
                          hintText: l10n.t('themeImport.subdirHint'),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(StudioSpacing.md),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.t('themeImport.zipContractHint'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: StudioSpacing.md),
                      FilledButton.tonalIcon(
                        key: const ValueKey('zip_import_pick_btn'),
                        onPressed: _busy ? null : _pickAndImportZip,
                        icon: const Icon(Icons.upload_file_rounded, size: 18),
                        label: Text(l10n.t('themeImport.pickZipBtn')),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: StudioSpacing.sm),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _applyImmediately,
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _applyImmediately = v),
                title: Text(
                  l10n.t('themeImport.applyImmediately'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (_tab == 0 &&
                  _applyImmediately &&
                  !ThemeSampleService.isAsanStarterRepository(
                    _repoCtrl.text.trim(),
                  ))
                CheckboxListTile(
                  key: const ValueKey('github_import_full_site_checkbox'),
                  contentPadding: EdgeInsets.zero,
                  value: _loadRepositoryContent,
                  onChanged: _busy
                      ? null
                      : (value) => setState(
                          () => _loadRepositoryContent = value ?? false,
                        ),
                  title: Text(l10n.t('themeImport.repositoryContentOptIn')),
                ),
              if (_busy) ...[
                const SizedBox(height: StudioSpacing.sm),
                Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: StudioSpacing.sm),
                    Expanded(
                      child: Text(
                        _mediaProgress == null
                            ? l10n.t('themeImport.importing')
                            : '${l10n.t('themeImport.importing')} ($_mediaProgress)',
                      ),
                    ),
                  ],
                ),
              ],
              if (_error != null && _error!.isNotEmpty) ...[
                const SizedBox(height: StudioSpacing.sm),
                StudioAlertBanner(tone: StudioTone.danger, message: _error!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.t('app.cancel')),
        ),
        if (_tab == 0)
          FilledButton.icon(
            key: const ValueKey('github_import_submit_btn'),
            onPressed: _busy ? null : _importFromGitHub,
            icon: const Icon(Icons.download_rounded, size: 18),
            label: Text(l10n.t('themeImport.importGitHubBtn')),
          ),
      ],
    );
  }
}

class _GitHubBackupDialog extends StatefulWidget {
  final StudioController controller;

  const _GitHubBackupDialog({required this.controller});

  @override
  State<_GitHubBackupDialog> createState() => _GitHubBackupDialogState();
}

/// Backup destination picker (Settings → GitHub backup).
///
/// Backup only accepts a private repository where this account can push.
/// The selector therefore filters out public and read-only repositories, and
/// each choice still goes through
/// [PublishingController.selectGitHubBackupRepository] →
/// `verifyPrivateWritableRepository`, and a rejected repository surfaces the
/// localized, actionable [githubSource.backupRepoUnusable] error instead of
/// being persisted silently. The create form stays collapsed until requested
/// and creates a private repository by default.
class _GitHubBackupDialogState extends State<_GitHubBackupDialog> {
  late String _selectedRepo =
      widget.controller.gitHubBackupRepositoryName?.trim() ?? '';
  String? _error;
  int _selectionRevision = 0;

  StudioController get controller => widget.controller;

  /// Persists the chosen destination through the controller (which verifies
  /// it is a private repository with write access before storing it).
  Future<void> _onRepoChanged(String repoFullName) async {
    final l10n = context.l10n;
    setState(() => _error = null);
    try {
      await controller.selectGitHubBackupRepository(repoFullName);
      if (!mounted) return;
      setState(() {
        _selectedRepo =
            controller.gitHubBackupRepositoryName?.trim() ?? repoFullName;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        // Keep the persisted destination (possibly none) instead of showing
        // the rejected pick as if it had been accepted.
        _selectedRepo = controller.gitHubBackupRepositoryName?.trim() ?? '';
        _selectionRevision++;
        _error = l10n.tf('githubSource.backupRepoUnusable', {
          'repo': repoFullName,
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      key: const ValueKey('github_backup_dialog'),
      title: Row(
        children: [
          const GitHubMarkIcon(size: 22),
          const SizedBox(width: StudioSpacing.sm),
          Expanded(child: Text(l10n.t('github.panelTitle'))),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GitHubSourceSelector(
                key: const ValueKey('gh_backup_source_selector'),
                controller: controller,
                selectedRepo: _selectedRepo,
                // Backup lists eligible private repositories first and only
                // reveals the private-repository form when requested.
                config: GitHubSourceSelectorConfig.backupDestination,
                selectionRevision: _selectionRevision,
                defaultNewRepoName: controller.derivedCloudflareProjectName,
                dropdownKey: const ValueKey('gh_backup_repo_dropdown'),
                refreshKey: const ValueKey('gh_refresh_repos_btn'),
                nameFieldKey: const ValueKey('gh_backup_new_repo_name_input'),
                createButtonKey: const ValueKey('gh_backup_create_repo_btn'),
                privateToggleKey: const ValueKey('gh_backup_private_toggle'),
                onRepoChanged: _onRepoChanged,
              ),
              if (_error != null && _error!.isNotEmpty) ...[
                const SizedBox(height: StudioSpacing.sm),
                StudioAlertBanner(
                  tone: StudioTone.danger,
                  message: _error!,
                  onDismiss: () => setState(() => _error = null),
                ),
              ],
              const SizedBox(height: StudioSpacing.lg),
              GitHubSyncPanel(
                controller: controller,
                showPagesPublishButton: false,
                backupDestinationMode: true,
                showSourceSelector: false,
                repoTargetOverride: _selectedRepo,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: scheme.onSurface),
          child: Text(l10n.t('app.close')),
        ),
      ],
    );
  }
}
