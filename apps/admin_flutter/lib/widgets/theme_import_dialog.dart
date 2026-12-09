import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../models/theme_config.dart';
import '../services/github_pages_publisher.dart';
import '../state/studio_controller.dart';
import 'studio_ui.dart';

/// Opens the custom Hugo theme importer dialog supporting both public/private GitHub
/// repositories (with Asan Studio Contract v1) and local `.zip` theme bundles.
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

/// Opens an inline GitHub backup & connect dialog directly from Settings so
/// users can back up theme source + site data without losing context.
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
  bool _useTokenMode = false;
  bool _obscureToken = true;
  String? _error;
  String? _repoLoadError;
  List<GitHubRepoSummary> _repos = const [];
  String _repoFilter = '';

  final _repoCtrl = TextEditingController();
  final _branchCtrl = TextEditingController();
  final _subdirCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();

  StudioController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _applyImmediately = widget.applyImmediately;
    _usernameCtrl.text = controller.gitHubStatus?.username ?? '';
    controller.loadGitHubOAuthStatus().then((_) {
      if (mounted) setState(() {});
    });
    if (controller.isGitHubConnected) {
      _loadRepos();
    }
  }

  @override
  void dispose() {
    _repoCtrl.dispose();
    _branchCtrl.dispose();
    _subdirCtrl.dispose();
    _usernameCtrl.dispose();
    _tokenCtrl.dispose();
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
        _repoLoadError = e.toString();
        _loadingRepos = false;
      });
    }
  }

  Future<void> _connectGitHubOAuth() async {
    if (_connectingGitHub) return;
    setState(() {
      _connectingGitHub = true;
      _error = null;
    });
    try {
      await controller.connectGitHubWithOAuth();
      if (!controller.isGitHubConnected) {
        throw Exception(
          controller.publishError ?? 'GitHub sign-in failed.',
        );
      }
      if (mounted) {
        setState(() => _connectingGitHub = false);
        await _loadRepos();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _connectingGitHub = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _connectGitHub() async {
    if (_connectingGitHub) return;
    if (_useTokenMode) {
      final token = _tokenCtrl.text.trim();
      if (token.isEmpty) return;
      setState(() {
        _connectingGitHub = true;
        _error = null;
      });
      try {
        await controller.connectGitHub(token: token);
        if (!controller.isGitHubConnected) {
          throw Exception(
            controller.publishError ?? 'GitHub token connection failed.',
          );
        }
        _tokenCtrl.clear();
        if (mounted) {
          setState(() => _connectingGitHub = false);
          await _loadRepos();
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _connectingGitHub = false;
          _error = e.toString();
        });
      }
      return;
    }

    final username = _usernameCtrl.text.trim();
    if (username.isEmpty) return;
    setState(() {
      _connectingGitHub = true;
      _error = null;
    });
    try {
      await controller.connectGitHubByUsername(username: username);
      if (!controller.isGitHubConnected) {
        throw Exception(
          controller.publishError ?? 'GitHub lookup failed.',
        );
      }
      if (mounted) {
        setState(() => _connectingGitHub = false);
        await _loadRepos();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _connectingGitHub = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _importFromGitHub() async {
    final repo = _repoCtrl.text.trim();
    if (repo.isEmpty || _busy) return;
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
      );
      if (mounted) {
        Navigator.of(context).pop(imported);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString();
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
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final ghConnected = controller.isGitHubConnected;
    final filterLower = _repoFilter.trim().toLowerCase();
    final filteredRepos = _repos.where((r) {
      if (filterLower.isEmpty) return true;
      return r.fullName.toLowerCase().contains(filterLower) ||
          r.description.toLowerCase().contains(filterLower);
    }).toList();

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
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.t('themeImport.dialogSubtitle'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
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
                // GitHub Account Status / Sign-in for Private Repositories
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
                      if (ghConnected)
                        Row(
                          children: [
                            Icon(
                              Icons.verified_user_rounded,
                              size: 18,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: StudioSpacing.sm),
                            Expanded(
                              child: Text(
                                l10n.tf('account.connectedAs', {
                                  'name':
                                      '@${controller.gitHubStatus?.username ?? 'github'}',
                                }),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: (_busy || _loadingRepos)
                                  ? null
                                  : _loadRepos,
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: Text(l10n.t('themeImport.refreshRepos')),
                            ),
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () async {
                                      await controller.disconnectGitHub();
                                      if (mounted) {
                                        setState(() => _repos = const []);
                                      }
                                    },
                              child: Text(l10n.t('publish.disconnect')),
                            ),
                          ],
                        )
                      else ...[
                        Text(
                          l10n.t('themeImport.privateGitHubHint'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (controller.gitHubOAuthConfigured) ...[
                          const SizedBox(height: StudioSpacing.sm),
                          FilledButton.icon(
                            key: const ValueKey('github_import_oauth_btn'),
                            onPressed: (_busy || _connectingGitHub)
                                ? null
                                : _connectGitHubOAuth,
                            icon: const Icon(Icons.login_rounded, size: 18),
                            label: Text(l10n.t('publish.ghSignInBtn')),
                          ),
                        ],
                        const SizedBox(height: StudioSpacing.sm),
                        Wrap(
                          spacing: StudioSpacing.xs,
                          children: [
                            ChoiceChip(
                              label: Text(l10n.t('publish.ghModeUsername')),
                              visualDensity: VisualDensity.compact,
                              selected: !_useTokenMode,
                              onSelected: (_busy || _connectingGitHub)
                                  ? null
                                  : (_) => setState(() => _useTokenMode = false),
                            ),
                            ChoiceChip(
                              label: Text(l10n.t('publish.ghModeToken')),
                              visualDensity: VisualDensity.compact,
                              selected: _useTokenMode,
                              onSelected: (_busy || _connectingGitHub)
                                  ? null
                                  : (_) => setState(() => _useTokenMode = true),
                            ),
                          ],
                        ),
                        const SizedBox(height: StudioSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: _useTokenMode
                                  ? TextField(
                                      key: const ValueKey('github_import_token_input'),
                                      controller: _tokenCtrl,
                                      enabled: !_busy && !_connectingGitHub,
                                      obscureText: _obscureToken,
                                      textDirection: TextDirection.ltr,
                                      decoration: InputDecoration(
                                        labelText: l10n.t('publish.ghTokenLabel'),
                                        hintText: l10n.t('publish.ghTokenHint'),
                                        isDense: true,
                                        suffixIcon: IconButton(
                                          icon: Icon(
                                            _obscureToken
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                            size: 18,
                                          ),
                                          onPressed: () => setState(
                                            () => _obscureToken = !_obscureToken,
                                          ),
                                        ),
                                      ),
                                      onSubmitted: (_) => _connectGitHub(),
                                    )
                                  : TextField(
                                      key: const ValueKey('github_import_username_input'),
                                      controller: _usernameCtrl,
                                      enabled: !_busy && !_connectingGitHub,
                                      textDirection: TextDirection.ltr,
                                      decoration: InputDecoration(
                                        labelText: l10n.t('publish.ghUsernameLabel'),
                                        hintText: l10n.t('publish.ghUsernameHint'),
                                        isDense: true,
                                      ),
                                      onSubmitted: (_) => _connectGitHub(),
                                    ),
                            ),
                            const SizedBox(width: StudioSpacing.sm),
                            FilledButton.tonal(
                              key: const ValueKey('github_import_connect_btn'),
                              onPressed: (_busy || _connectingGitHub)
                                  ? null
                                  : _connectGitHub,
                              child: _connectingGitHub
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(l10n.t('publish.ghConnectBtn')),
                            ),
                          ],
                        ),
                      ],
                      if (ghConnected) ...[
                        const SizedBox(height: StudioSpacing.sm),
                        if (_loadingRepos)
                          const LinearProgressIndicator()
                        else if (_repoLoadError != null)
                          Text(
                            _repoLoadError!,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: scheme.error),
                          )
                        else if (_repos.isNotEmpty) ...[
                          TextField(
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search, size: 18),
                              labelText: l10n.t('themeImport.filterRepos'),
                              isDense: true,
                            ),
                            onChanged: (v) => setState(() => _repoFilter = v),
                          ),
                          const SizedBox(height: StudioSpacing.xs),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 160),
                            child: ListView.builder(
                              shrinkWrap: true,
                              itemCount: filteredRepos.length,
                              itemBuilder: (context, idx) {
                                final r = filteredRepos[idx];
                                final isSelected =
                                    _repoCtrl.text.trim() == r.fullName;
                                return ListTile(
                                  dense: true,
                                  selected: isSelected,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: StudioRadius.small,
                                  ),
                                  leading: Icon(
                                    r.isPrivate
                                        ? Icons.lock_outline_rounded
                                        : Icons.public_rounded,
                                    size: 18,
                                    color: r.isPrivate
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                                  title: Text(
                                    r.fullName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    r.isPrivate
                                        ? '${l10n.t('themeImport.privateBadge')} · ${r.defaultBranch}'
                                        : r.defaultBranch,
                                    style: Theme.of(context).textTheme.labelSmall,
                                  ),
                                  onTap: _busy
                                      ? null
                                      : () => setState(() {
                                          _repoCtrl.text = r.fullName;
                                          _branchCtrl.text = r.defaultBranch;
                                        }),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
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

class _GitHubBackupDialogState extends State<_GitHubBackupDialog> {
  final _usernameCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  late final TextEditingController _repoCtrl;
  bool _busy = false;
  bool _loadingRepos = false;
  bool _useTokenMode = false;
  bool _obscureToken = true;
  String? _error;
  String? _repoLoadError;
  String? _success;
  List<GitHubRepoSummary> _repos = const [];
  String _repoFilter = '';

  StudioController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _usernameCtrl.text = controller.gitHubStatus?.username ?? '';
    _repoCtrl = TextEditingController(
      text: controller.gitHubStatus?.repoName ??
          controller.derivedCloudflareProjectName,
    );
    controller.loadGitHubOAuthStatus().then((_) {
      if (mounted) setState(() {});
    });
    if (controller.isGitHubConnected) {
      _loadRepos();
    }
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _tokenCtrl.dispose();
    _repoCtrl.dispose();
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
        _repoLoadError = e.toString();
        _loadingRepos = false;
      });
    }
  }

  Future<void> _signInOAuth() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      await controller.connectGitHubWithOAuth(
        repoName: _repoCtrl.text.trim(),
      );
      if (!controller.isGitHubConnected) {
        throw Exception(controller.publishError ?? 'GitHub sign-in failed.');
      }
      if (mounted) {
        setState(() => _busy = false);
        await _loadRepos();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _connectAndBackup() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      if (!controller.isGitHubConnected) {
        if (_useTokenMode) {
          final token = _tokenCtrl.text.trim();
          if (token.isEmpty) {
            throw Exception(context.l10n.t('publish.ghTokenRequired'));
          }
          await controller.connectGitHub(
            token: token,
            repoName: _repoCtrl.text.trim(),
          );
          _tokenCtrl.clear();
        } else {
          final username = _usernameCtrl.text.trim();
          if (username.isEmpty) {
            throw Exception(context.l10n.t('publish.ghUsernameRequired'));
          }
          await controller.connectGitHubByUsername(
            username: username,
            repoName: _repoCtrl.text.trim(),
          );
        }
        if (!controller.isGitHubConnected) {
          throw Exception(
            controller.publishError ?? 'GitHub lookup failed.',
          );
        }
        unawaited(_loadRepos());
      }
      final res = await controller.backupThemeAndDataToGitHub(
        repoName: _repoCtrl.text.trim(),
      );
      if (mounted) {
        setState(() {
          _busy = false;
          _success = res.message ??
              context.l10n.tf('ai.themeBackupSuccess', {
                'repo': res.projectName ?? 'GitHub',
              });
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final ghConnected = controller.isGitHubConnected;
    final filterLower = _repoFilter.trim().toLowerCase();
    final filteredRepos = _repos.where((r) {
      if (filterLower.isEmpty) return true;
      return r.fullName.toLowerCase().contains(filterLower) ||
          r.description.toLowerCase().contains(filterLower);
    }).toList();

    return AlertDialog(
      key: const ValueKey('github_backup_dialog'),
      title: Row(
        children: [
          Icon(Icons.cloud_upload_outlined, color: scheme.primary),
          const SizedBox(width: StudioSpacing.sm),
          Expanded(child: Text(l10n.t('account.backupNowBtn'))),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      ghConnected
                          ? l10n.tf('account.connectedAs', {
                              'name':
                                  '@${controller.gitHubStatus?.username ?? 'github'}',
                            })
                          : l10n.t('ai.themeConnectGitHubPrompt'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (ghConnected)
                    IconButton(
                      tooltip: l10n.t('themeImport.refreshRepos'),
                      onPressed: (_busy || _loadingRepos) ? null : _loadRepos,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                    ),
                ],
              ),
              const SizedBox(height: StudioSpacing.md),
              if (!ghConnected) ...[
                if (controller.gitHubOAuthConfigured) ...[
                  FilledButton.icon(
                    key: const ValueKey('backup_gh_oauth_btn'),
                    onPressed: _busy ? null : _signInOAuth,
                    icon: const Icon(Icons.login_rounded, size: 18),
                    label: Text(l10n.t('publish.ghSignInBtn')),
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                ],
                Wrap(
                  spacing: StudioSpacing.xs,
                  children: [
                    ChoiceChip(
                      label: Text(l10n.t('publish.ghModeUsername')),
                      visualDensity: VisualDensity.compact,
                      selected: !_useTokenMode,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _useTokenMode = false),
                    ),
                    ChoiceChip(
                      label: Text(l10n.t('publish.ghModeToken')),
                      visualDensity: VisualDensity.compact,
                      selected: _useTokenMode,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _useTokenMode = true),
                    ),
                  ],
                ),
                const SizedBox(height: StudioSpacing.sm),
                if (_useTokenMode)
                  TextField(
                    key: const ValueKey('backup_gh_token_input'),
                    controller: _tokenCtrl,
                    enabled: !_busy,
                    obscureText: _obscureToken,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: l10n.t('publish.ghTokenLabel'),
                      hintText: l10n.t('publish.ghTokenHint'),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureToken
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 18,
                        ),
                        onPressed: () =>
                            setState(() => _obscureToken = !_obscureToken),
                      ),
                    ),
                  )
                else
                  TextField(
                    key: const ValueKey('backup_gh_username_input'),
                    controller: _usernameCtrl,
                    enabled: !_busy,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: l10n.t('publish.ghUsernameLabel'),
                      hintText: l10n.t('publish.ghUsernameHint'),
                    ),
                  ),
                const SizedBox(height: StudioSpacing.sm),
              ],
              if (ghConnected) ...[
                if (_loadingRepos)
                  const LinearProgressIndicator()
                else if (_repoLoadError != null)
                  Text(
                    _repoLoadError!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
                  )
                else if (_repos.isNotEmpty) ...[
                  TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search, size: 18),
                      labelText: l10n.t('themeImport.filterRepos'),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _repoFilter = v),
                  ),
                  const SizedBox(height: StudioSpacing.xs),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 160),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: filteredRepos.length,
                      itemBuilder: (context, idx) {
                        final r = filteredRepos[idx];
                        final isSelected = _repoCtrl.text.trim() == r.fullName;
                        return ListTile(
                          dense: true,
                          selected: isSelected,
                          shape: RoundedRectangleBorder(
                            borderRadius: StudioRadius.small,
                          ),
                          leading: Icon(
                            r.isPrivate
                                ? Icons.lock_outline_rounded
                                : Icons.public_rounded,
                            size: 18,
                            color: r.isPrivate
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                          title: Text(
                            r.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.ltr,
                          ),
                          subtitle: Text(
                            '${r.isPrivate ? l10n.t('themeImport.privateBadge') : l10n.t('publish.ghPublicBadge')} · ${r.defaultBranch}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          onTap: _busy
                              ? null
                              : () {
                                  setState(() {
                                    _repoCtrl.text = r.fullName;
                                  });
                                  controller.selectGitHubRepository(r.fullName);
                                },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: StudioSpacing.md),
                ],
              ],
              TextField(
                key: const ValueKey('backup_gh_repo_input'),
                controller: _repoCtrl,
                enabled: !_busy,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: l10n.t('publish.githubRepoLabel'),
                  hintText: 'owner/asan-studio-backup',
                ),
              ),
              if (_busy) ...[
                const SizedBox(height: StudioSpacing.md),
                const LinearProgressIndicator(),
              ],
              if (_success != null) ...[
                const SizedBox(height: StudioSpacing.md),
                StudioAlertBanner(tone: StudioTone.success, message: _success!),
              ],
              if (_error != null) ...[
                const SizedBox(height: StudioSpacing.md),
                StudioAlertBanner(tone: StudioTone.danger, message: _error!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.t('app.close')),
        ),
        FilledButton.icon(
          key: const ValueKey('backup_gh_submit_btn'),
          onPressed: _busy ? null : _connectAndBackup,
          icon: const Icon(Icons.cloud_upload_outlined, size: 18),
          label: Text(
            ghConnected
                ? l10n.t('ai.themeBackupToGitHub')
                : l10n.t('ai.themeConnectAndBackup'),
          ),
        ),
      ],
    );
  }
}
