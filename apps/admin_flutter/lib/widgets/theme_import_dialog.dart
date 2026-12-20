import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../models/theme_config.dart';
import '../services/api_client.dart';
import '../services/github_pages_publisher.dart';
import '../services/theme_sample_service.dart';
import '../state/studio_controller.dart';
import 'github_device_authorization_dialog.dart';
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
  bool _busy = false;
  bool _loadingRepos = false;
  bool _connectingGitHub = false;
  String? _error;
  String? _repoLoadError;
  List<GitHubRepoSummary> _repos = const [];
  StreamSubscription<String>? _callbackSub;

  final _repoCtrl = TextEditingController();
  final _branchCtrl = TextEditingController();
  final _subdirCtrl = TextEditingController();
  final _callbackCtrl = TextEditingController();

  StudioController get controller => widget.controller;

  /// True only once OAuth status has loaded and reported this build has no
  /// working GitHub sign-in (no Device Flow client / server OAuth). While
  /// status is still null the configured card is shown briefly.
  bool get _gitHubOAuthNotConfigured =>
      controller.gitHubOAuthStatus != null &&
      !controller.gitHubOAuthStatus!.configured;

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

  String _friendlySignInError(Object error) {
    if (_isNotConfiguredError(error) ||
        (error is ApiException && error.statusCode == 501)) {
      return context.l10n.t('themeImport.signInUnavailableHint');
    }
    return _stripErrorPrefix(error.toString());
  }

  String _friendlyImportError(Object error) {
    final l10n = context.l10n;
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
    // Rebuild when OAuth status / connection state loads asynchronously so
    // the sign-in card reflects `configured` as soon as it is known.
    controller.addListener(_onControllerChanged);
    _callbackSub = controller.gitHubIncomingCallbacks.listen((url) {
      if (!mounted) return;
      if (!_connectingGitHub && !controller.isGitHubConnected) {
        unawaited(_completeCallback(url));
      }
    });
    controller.loadGitHubOAuthStatus().then((_) {
      if (mounted) setState(() {});
    });
    if (controller.isGitHubConnected) {
      unawaited(_loadRepos());
    }
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    controller.removeListener(_onControllerChanged);
    _callbackSub?.cancel();
    _repoCtrl.dispose();
    _branchCtrl.dispose();
    _subdirCtrl.dispose();
    _callbackCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRepos() async {
    if (!controller.isGitHubConnected || _loadingRepos) return;
    setState(() {
      _loadingRepos = true;
      _repoLoadError = null;
    });
    try {
      final list = await controller.listGitHubRepositories();
      if (!mounted) return;
      setState(() {
        _repos = list;
        _loadingRepos = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _repoLoadError = _stripErrorPrefix(e.toString());
        _loadingRepos = false;
      });
    }
  }

  Future<void> _connectGitHubOAuth() async {
    if (_connectingGitHub) return;
    if (_gitHubOAuthNotConfigured) {
      if (mounted) {
        setState(
          () => _error = context.l10n.t('themeImport.signInUnavailableHint'),
        );
      }
      return;
    }
    setState(() {
      _connectingGitHub = true;
      _error = null;
    });
    try {
      await runGitHubDeviceSignIn(
        context,
        cancel: controller.publishing.cancelPendingGitHubAuth,
        connect: (prompt) =>
            controller.connectGitHubWithOAuth(onDeviceAuthorization: prompt),
      );
      if (!controller.isGitHubConnected) {
        throw Exception(controller.publishError ?? 'GitHub sign-in failed.');
      }
      if (mounted) {
        setState(() => _connectingGitHub = false);
        await _loadRepos();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _connectingGitHub = false;
        _error = _friendlySignInError(e);
      });
    }
  }

  Future<void> _completeCallback([String? explicitUrl]) async {
    final raw = (explicitUrl ?? _callbackCtrl.text).trim();
    if (raw.isEmpty || _connectingGitHub) return;
    setState(() {
      _connectingGitHub = true;
      _error = null;
    });
    try {
      await controller.completeGitHubCallback(raw);
      if (!controller.isGitHubConnected) {
        throw Exception(
          controller.publishError ?? 'GitHub verification failed.',
        );
      }
      _callbackCtrl.clear();
      if (mounted) {
        setState(() => _connectingGitHub = false);
        await _loadRepos();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _connectingGitHub = false;
        _error = _friendlySignInError(e);
      });
    }
  }

  /// Returns true to also load demo content, false for theme-only, and
  /// null when the user cancels. Only the official AsanStarter repository
  /// gets this prompt; demo content replaces current site content, so it
  /// must never be loaded implicitly.
  Future<bool?> _confirmStarterDemoImport(String repo) async {
    if (!ThemeSampleService.isAsanStarterRepository(repo) ||
        !_applyImmediately) {
      return false;
    }
    final l10n = context.l10n;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.t('themeImport.starterDemoTitle')),
        content: Text(l10n.t('themeImport.starterDemoDesc')),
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
    final ghConnected = controller.isGitHubConnected;

    return AlertDialog(
      key: const ValueKey('custom_theme_import_dialog'),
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
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: StudioSpacing.md),
              SegmentedButton<int>(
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
                // Clean 1-click GitHub sign-in or @username account pill + repo picker
                if (!ghConnected && _gitHubOAuthNotConfigured)
                  Container(
                    key: const ValueKey('github_import_signin_unavailable'),
                    padding: const EdgeInsets.all(StudioSpacing.md),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Text(
                      l10n.t('themeImport.signInUnavailableHint'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                else if (!ghConnected)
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
                          l10n.t('themeImport.privateGitHubHint'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: StudioSpacing.sm),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: OutlinedButton.icon(
                            key: const ValueKey('github_import_oauth_btn'),
                            onPressed: (_busy || _connectingGitHub)
                                ? null
                                : _connectGitHubOAuth,
                            style: OutlinedButton.styleFrom(
                              shape: const StadiumBorder(),
                              backgroundColor: scheme.surface,
                            ),
                            icon: _connectingGitHub
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const GitHubMarkIcon(size: 16),
                            label: Text(l10n.t('github.signInContinueBtn')),
                          ),
                        ),
                        if (controller.hasPendingGitHubAuth) ...[
                          const SizedBox(height: StudioSpacing.sm),
                          TextField(
                            key: const ValueKey('github_import_callback_input'),
                            controller: _callbackCtrl,
                            enabled: !_busy && !_connectingGitHub,
                            textDirection: TextDirection.ltr,
                            decoration: InputDecoration(
                              labelText: l10n.t('github.manualOAuthLabel'),
                              isDense: true,
                            ),
                            onSubmitted: (_) => _completeCallback(),
                          ),
                          const SizedBox(height: StudioSpacing.xs),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: FilledButton.tonal(
                              onPressed: (_busy || _connectingGitHub)
                                  ? null
                                  : () => _completeCallback(),
                              child: Text(l10n.t('github.manualOAuthBtn')),
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      GitHubAccountPill(
                        username: controller.gitHubStatus?.username ?? 'github',
                        busy: _busy || _connectingGitHub,
                        onSwitchAccount: _connectGitHubOAuth,
                        onDisconnect: () async {
                          await controller.disconnectGitHub();
                          if (mounted) setState(() => _repos = const []);
                        },
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: l10n.t('themeImport.refreshRepos'),
                        onPressed: (_busy || _loadingRepos) ? null : _loadRepos,
                        icon: _loadingRepos
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded, size: 18),
                      ),
                    ],
                  ),
                  if (_repoLoadError != null) ...[
                    const SizedBox(height: StudioSpacing.xs),
                    Text(
                      _repoLoadError!,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: scheme.error),
                    ),
                  ] else if (_repos.isNotEmpty) ...[
                    const SizedBox(height: StudioSpacing.sm),
                    DropdownButtonFormField<String>(
                      key: const ValueKey('github_import_repo_dropdown'),
                      initialValue:
                          _repos.any((r) => r.fullName == _repoCtrl.text.trim())
                          ? _repoCtrl.text.trim()
                          : null,
                      decoration: InputDecoration(
                        labelText: l10n.t('github.repositoriesLabel'),
                        isDense: true,
                      ),
                      items: [
                        for (final r in _repos)
                          DropdownMenuItem<String>(
                            value: r.fullName,
                            child: Text(
                              r.isPrivate
                                  ? '${r.fullName} (${l10n.t('themeImport.privateBadge')})'
                                  : r.fullName,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                            ),
                          ),
                      ],
                      onChanged: _busy
                          ? null
                          : (selected) {
                              if (selected == null) return;
                              final match = _repos
                                  .where((r) => r.fullName == selected)
                                  .firstOrNull;
                              setState(() {
                                _repoCtrl.text = selected;
                                if (match != null) {
                                  _branchCtrl.text = match.defaultBranch;
                                }
                              });
                            },
                    ),
                  ],
                ],
                const SizedBox(height: StudioSpacing.md),
                TextField(
                  key: const ValueKey('github_import_repo_input'),
                  controller: _repoCtrl,
                  enabled: !_busy,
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
                    Expanded(child: Text(l10n.t('themeImport.importing'))),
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
/// Filter decision (issue #32): the dropdown lists ALL repositories of the
/// connected account with their private/public badge, and no longer applies
/// the old `privateOnly`/`requirePushAccess` filters. Those filters could
/// leave a connected account with an empty dropdown and no explanation,
/// which was the reported bug. Backup still needs a private, writable
/// destination, so the constraint moved from "hide the repo" to "validate
/// the pick": every choice goes through
/// [PublishingController.selectGitHubBackupRepository] →
/// `verifyPrivateWritableRepository`, and a rejected repository surfaces the
/// localized, actionable [githubSource.backupRepoUnusable] error instead of
/// being persisted silently. Creating a new repository remains available and
/// stays private by default.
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
              if (controller.isGitHubConnected) ...[
                GitHubSourceSelector(
                  key: const ValueKey('gh_backup_source_selector'),
                  controller: controller,
                  selectedRepo: _selectedRepo,
                  // Same "pick or create" configuration as Setup (issue #33):
                  // one shared preset keeps the two forms identical.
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
              ],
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
