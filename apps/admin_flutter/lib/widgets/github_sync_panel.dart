import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../models/theme_config.dart';
import '../services/github_pages_publisher.dart';
import '../state/studio_controller.dart';
import 'github_connection_controls.dart';
import 'github_source_selector.dart';
import 'studio_ui.dart';

/// Clean AI-Studio-style GitHub Sync & Repo Management panel shared by PublishScreen and Settings Backup Dialog.
class GitHubSyncPanel extends StatefulWidget {
  final StudioController controller;
  final InstalledTheme? themeOverride;
  final bool showPagesPublishButton;
  final bool backupDestinationMode;
  final Uri? liveUrl;
  final Widget? footerSection;
  final void Function(String repoFullName)? onRepoChanged;

  /// Hide the embedded source selector when the caller renders its own
  /// [GitHubSourceSelector] (Publish card) and passes the selection through
  /// [repoTargetOverride].
  final bool showSourceSelector;

  /// Externally owned destination repository (`owner/name`, `repo`, or a
  /// slug). Overrides the panel's internal selection when set.
  final String? repoTargetOverride;

  const GitHubSyncPanel({
    super.key,
    required this.controller,
    this.themeOverride,
    this.showPagesPublishButton = false,
    this.backupDestinationMode = false,
    this.liveUrl,
    this.footerSection,
    this.onRepoChanged,
    this.showSourceSelector = true,
    this.repoTargetOverride,
  });

  @override
  State<GitHubSyncPanel> createState() => _GitHubSyncPanelState();
}

class _GitHubSyncPanelState extends State<GitHubSyncPanel> {
  List<GitHubRepoSummary> _repos = const [];
  String _selectedRepo = '';
  int _selectionRevision = 0;
  bool _checkingSync = false;
  String? _localError;
  String? _localSuccess;

  StudioController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _hydrateDefaults();
  }

  @override
  void didUpdateWidget(covariant GitHubSyncPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.repoTargetOverride != oldWidget.repoTargetOverride) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_inspectSync());
      });
    }
  }

  void _hydrateDefaults() {
    final siteSlug = controller.derivedCloudflareProjectName.isNotEmpty
        ? controller.derivedCloudflareProjectName
        : (widget.themeOverride?.id ?? 'my-asan-site');
    if (_selectedRepo.isEmpty) {
      final saved =
          (widget.backupDestinationMode
                  ? controller.gitHubBackupRepositoryName
                  : controller.gitHubStatus?.repoName)
              ?.trim() ??
          '';
      _selectedRepo = saved.isNotEmpty
          ? saved
          : (widget.backupDestinationMode ? '' : siteSlug);
    }
  }

  String _resolvedRepoTarget() {
    final override = widget.repoTargetOverride?.trim() ?? '';
    if (override.isNotEmpty) {
      final owner = controller.gitHubStatus?.username ?? '';
      if (owner.isNotEmpty) {
        final resolved = GitHubPagesPublisher.resolveTargetOwnerAndRepo(
          override,
          defaultOwner: owner,
          fallbackSlug: override,
        );
        return '${resolved.owner}/${resolved.repo}';
      }
      return override;
    }
    if (widget.backupDestinationMode && _selectedRepo.trim().isEmpty) {
      return '';
    }
    final owner = controller.gitHubStatus?.username ?? '';
    final fallbackSlug = controller.derivedCloudflareProjectName.isNotEmpty
        ? controller.derivedCloudflareProjectName
        : 'asan-studio-site';
    if (owner.isNotEmpty) {
      final resolved = GitHubPagesPublisher.resolveTargetOwnerAndRepo(
        _selectedRepo,
        defaultOwner: owner,
        fallbackSlug: fallbackSlug,
      );
      return '${resolved.owner}/${resolved.repo}';
    }
    if (widget.backupDestinationMode) return _selectedRepo.trim();
    return _selectedRepo.trim().isNotEmpty
        ? _selectedRepo.trim()
        : fallbackSlug;
  }

  void _onReposLoaded(List<GitHubRepoSummary> repos) {
    _repos = repos;
    unawaited(_inspectSync());
  }

  Future<void> _onSourceChanged(String fullName) async {
    if (!mounted) return;
    setState(() {
      if (!widget.backupDestinationMode) _selectedRepo = fullName;
      _localError = null;
      _localSuccess = null;
    });
    if (widget.backupDestinationMode) {
      try {
        await controller.selectGitHubBackupRepository(fullName);
        if (!mounted) return;
        setState(
          () => _selectedRepo = controller.gitHubBackupRepositoryName ?? '',
        );
        unawaited(_inspectSync());
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _selectionRevision++;
          _localError = context.l10n.tf('githubSource.backupRepoUnusable', {
            'repo': fullName,
          });
        });
      }
      return;
    }
    await controller.selectGitHubRepository(fullName);
    widget.onRepoChanged?.call(fullName);
    unawaited(_inspectSync());
  }

  Future<void> _inspectSync() async {
    if (!controller.isGitHubConnected ||
        !controller.hasGitHubToken ||
        _checkingSync ||
        !_resolvedRepoTarget().contains('/')) {
      return;
    }
    setState(() => _checkingSync = true);
    try {
      await controller.inspectGitHubSync(
        repoName: _resolvedRepoTarget(),
        branch: 'main',
        theme: widget.themeOverride,
      );
    } catch (_) {
      // Keep UI clean; sync badge falls back cleanly if inspection fails offline.
    } finally {
      if (mounted) setState(() => _checkingSync = false);
    }
  }

  Future<void> _pushSync() async {
    final l10n = context.l10n;
    setState(() {
      _localError = null;
      _localSuccess = null;
    });
    try {
      final target = _resolvedRepoTarget();
      final res = await controller.backupThemeAndDataToGitHub(
        theme: widget.themeOverride,
        repoName: target,
        branch: 'main',
      );
      if (!mounted) return;
      final repoName = (res.projectName ?? '').trim();
      setState(() {
        if (repoName.isNotEmpty) {
          _selectedRepo = repoName;
        }
        _localSuccess =
            res.message ??
            l10n.tf('ai.themeBackupSuccess', {
              'repo': repoName.isNotEmpty ? repoName : 'GitHub',
            });
      });
      if (repoName.isNotEmpty) {
        if (!widget.backupDestinationMode) {
          widget.onRepoChanged?.call(repoName);
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _localError = e.toString());
    }
  }

  Future<void> _pullSync() async {
    final l10n = context.l10n;
    final targetRepo = _resolvedRepoTarget();
    if (!targetRepo.contains('/')) return;
    final branch =
        _repos
            .where((r) => r.fullName == targetRepo)
            .firstOrNull
            ?.defaultBranch ??
        'main';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.t('github.pullConfirmTitle')),
        content: Text(
          l10n.tf('github.pullConfirmDesc', {
            'repo': targetRepo,
            'branch': branch,
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.t('app.cancel')),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.cloud_download_outlined, size: 18),
            label: Text(l10n.t('github.pullConfirmAction')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _localError = null;
      _localSuccess = null;
    });
    try {
      final pulled = await controller.pullThemeAndDataFromGitHub(
        repoFullName: targetRepo,
        branch: branch,
      );
      if (!mounted) return;
      setState(() {
        _localSuccess = l10n.tf('github.pullSuccess', {
          'repo': pulled.repoFullName,
          'branch': pulled.branch,
        });
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _localError = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final l10n = context.l10n;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        _hydrateDefaults();

        final connected = controller.isGitHubConnected;
        final targetRepo = _resolvedRepoTarget();
        final syncStatus = controller.gitHubSyncStatus;
        final error = _localError ?? controller.publishError;
        final progress = controller.publishProgressMessage;

        if (!connected) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (progress != null) ...[
                StudioAlertBanner(
                  tone: StudioTone.info,
                  loading: true,
                  message: progress,
                ),
                const SizedBox(height: StudioSpacing.md),
              ],
              if (widget.showSourceSelector)
                GitHubSourceSelector(controller: controller),
              if (widget.footerSection != null) widget.footerSection!,
            ],
          );
        }

        final String primarySyncLine;
        final IconData primarySyncIcon;
        if (syncStatus == null) {
          primarySyncLine = l10n.tf('github.statusNewRepo', {
            'repo': targetRepo,
          });
          primarySyncIcon = Icons.add_circle_outline_rounded;
        } else if (!syncStatus.repoExists) {
          primarySyncLine = l10n.tf('github.statusNewRepo', {
            'repo': syncStatus.repoFullName,
          });
          primarySyncIcon = Icons.add_circle_outline_rounded;
        } else if (!syncStatus.branchExists) {
          primarySyncLine = l10n.tf('github.statusNewBranch', {
            'branch': syncStatus.branch,
          });
          primarySyncIcon = Icons.account_tree_outlined;
        } else if (syncStatus.hasLocalChanges) {
          primarySyncLine = l10n.tf('github.statusChangesReady', {
            'count': '${syncStatus.changedCount}',
          });
          primarySyncIcon = Icons.sync_rounded;
        } else {
          primarySyncLine = l10n.tf('github.statusUpToDate', {
            'count': '${syncStatus.unchangedCount}',
          });
          primarySyncIcon = Icons.check_circle_outline_rounded;
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (progress != null) ...[
              StudioAlertBanner(
                tone: StudioTone.info,
                loading: true,
                message: progress,
              ),
              const SizedBox(height: StudioSpacing.md),
            ],
            if (_localSuccess != null) ...[
              StudioAlertBanner(
                tone: StudioTone.success,
                message: _localSuccess!,
                onDismiss: () => setState(() => _localSuccess = null),
              ),
              const SizedBox(height: StudioSpacing.md),
            ],
            if (error != null && error.isNotEmpty) ...[
              StudioAlertBanner(
                tone: StudioTone.danger,
                message: error,
                onDismiss: () {
                  setState(() => _localError = null);
                  controller.clearPublishError();
                },
              ),
              const SizedBox(height: StudioSpacing.md),
            ],

            // Unified source selector (repo dropdown, badges, create form).
            if (widget.showSourceSelector)
              GitHubSourceSelector(
                controller: controller,
                selectedRepo: targetRepo,
                config: widget.backupDestinationMode
                    ? GitHubSourceSelectorConfig.backupDestination
                    : null,
                selectionRevision: _selectionRevision,
                defaultNewRepoName: controller.derivedCloudflareProjectName,
                dropdownKey: ValueKey(
                  widget.backupDestinationMode
                      ? 'gh_backup_repo_dropdown'
                      : 'gh_repo_dropdown',
                ),
                nameFieldKey: ValueKey(
                  widget.backupDestinationMode
                      ? 'gh_backup_new_repo_name_input'
                      : 'gh_new_repo_name_input',
                ),
                createButtonKey: ValueKey(
                  widget.backupDestinationMode
                      ? 'gh_backup_create_repo_btn'
                      : 'gh_create_repo_btn',
                ),
                privateToggleKey: ValueKey(
                  widget.backupDestinationMode
                      ? 'gh_backup_private_toggle'
                      : 'gh_create_private_toggle',
                ),
                refreshKey: const ValueKey('gh_refresh_repos_btn'),
                onReposLoaded: _onReposLoaded,
                onRepoChanged: (repo) => unawaited(_onSourceChanged(repo)),
              ),

            const SizedBox(height: StudioSpacing.lg),

            if (targetRepo.contains('/'))
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  tooltip: l10n.t('github.openRepoLink'),
                  onPressed: () =>
                      launchUrl(Uri.parse('https://github.com/$targetRepo')),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                ),
              ),

            // Centered Google AI Studio Sync visual block
            Container(
              key: const ValueKey('gh_source_sync_box'),
              padding: const EdgeInsets.symmetric(
                vertical: StudioSpacing.lg,
                horizontal: StudioSpacing.md,
              ),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: StudioRadius.large,
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                children: [
                  Text(
                    l10n.t('github.syncHeading'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: StudioSpacing.md),
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [scheme.surface, scheme.surface],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: scheme.primary.withValues(alpha: 0.16),
                          blurRadius: 24,
                          spreadRadius: 3,
                        ),
                        BoxShadow(
                          color: scheme.tertiary.withValues(alpha: 0.14),
                          blurRadius: 18,
                          offset: const Offset(-6, -4),
                        ),
                      ],
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.7),
                      ),
                    ),
                    child: const Center(child: GitHubMarkIcon(size: 38)),
                  ),
                  const SizedBox(height: StudioSpacing.lg),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              primarySyncIcon,
                              size: 18,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: StudioSpacing.sm),
                            Expanded(
                              child: Text(
                                primarySyncLine,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: StudioSpacing.sm),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.sync_rounded,
                              size: 18,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: StudioSpacing.sm),
                            Expanded(
                              child: Text(
                                l10n.t('github.bidirectionalNote'),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: StudioSpacing.lg),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: StudioSpacing.sm,
                    runSpacing: StudioSpacing.sm,
                    children: [
                      if (widget.showPagesPublishButton)
                        TextButton.icon(
                          key: const ValueKey('gh_backup_settings_btn'),
                          onPressed: controller.busy
                              ? null
                              : () => controller.goTo('settings'),
                          icon: const Icon(
                            Icons.lock_outline_rounded,
                            size: 18,
                          ),
                          label: Text(l10n.t('github.backupViaSettingsBtn')),
                        )
                      else
                        FilledButton.icon(
                          key: const ValueKey('gh_push_sync_btn'),
                          onPressed:
                              controller.busy || !targetRepo.contains('/')
                              ? null
                              : _pushSync,
                          icon: const Icon(
                            Icons.cloud_upload_outlined,
                            size: 18,
                          ),
                          label: Text(l10n.t('github.pushUpdateBtn')),
                        ),
                      OutlinedButton.icon(
                        key: const ValueKey('gh_pull_sync_btn'),
                        onPressed: controller.busy || !targetRepo.contains('/')
                            ? null
                            : _pullSync,
                        icon: const Icon(
                          Icons.cloud_download_outlined,
                          size: 18,
                        ),
                        label: Text(l10n.t('github.pullBtn')),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (widget.showPagesPublishButton) ...[
              const SizedBox(height: StudioSpacing.md),
              _GitHubPagesRequirements(
                owner: controller.gitHubStatus?.username ?? '',
                repo: targetRepo,
              ),
              const SizedBox(height: StudioSpacing.md),
              if (widget.liveUrl != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: StudioSpacing.md,
                    vertical: StudioSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: StudioRadius.medium,
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.public_outlined, color: scheme.primary),
                      const SizedBox(width: StudioSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.t('publish.ghLiveUrlLabel'),
                              style: theme.textTheme.labelMedium,
                            ),
                            SelectableText(
                              widget.liveUrl.toString(),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.t('publish.openLiveUrl'),
                        onPressed: () => launchUrl(widget.liveUrl!),
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: StudioSpacing.md),
              ],
              Wrap(
                spacing: StudioSpacing.sm,
                runSpacing: StudioSpacing.sm,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('gh_pages_publish_btn'),
                    onPressed: controller.canPublishGitHub
                        ? () => controller.publishGitHub(
                            repoName: targetRepo,
                            branch: 'gh-pages',
                          )
                        : null,
                    icon: const Icon(Icons.rocket_launch_outlined),
                    label: Text(l10n.t('publish.publishGitHub')),
                  ),
                  OutlinedButton.icon(
                    onPressed: controller.busy || controller.content == null
                        ? null
                        : controller.downloadStaticZip,
                    icon: const Icon(Icons.folder_zip_outlined),
                    label: Text(l10n.t('publish.downloadZip')),
                  ),
                ],
              ),
            ],
            if (widget.footerSection != null) widget.footerSection!,
          ],
        );
      },
    );
  }
}

/// Compact GitHub Pages requirements guidance shown before publishing:
/// root site vs project repository, Pages activation and the public URL
/// pattern. The publisher itself still enables Pages automatically when the
/// token is permitted to do so.
class _GitHubPagesRequirements extends StatelessWidget {
  final String owner;
  final String repo;

  const _GitHubPagesRequirements({required this.owner, required this.repo});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cleanOwner = owner.trim();
    final repoTarget = repo.trim();
    final repoName = repoTarget.contains('/')
        ? repoTarget.split('/').last
        : repoTarget;
    final rootRepo = cleanOwner.isNotEmpty
        ? '${cleanOwner.toLowerCase()}.github.io'
        : '<owner>.github.io';
    final isRootSite =
        cleanOwner.isNotEmpty && repoName.toLowerCase() == rootRepo;
    final projectRepo = cleanOwner.isNotEmpty
        ? '$cleanOwner/${repoName.isNotEmpty ? repoName : '<repo>'}'
        : '<owner>/<repo>';
    final pagesUrl = cleanOwner.isNotEmpty
        ? (isRootSite
              ? 'https://$rootRepo/'
              : 'https://$rootRepo/${repoName.isNotEmpty ? repoName : '<repo>'}/')
        : 'https://<owner>.github.io/<repo>/';

    Widget requirement(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: StudioSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: StudioIconSize.sm, color: scheme.primary),
          const SizedBox(width: StudioSpacing.xs),
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
        ],
      ),
    );

    return Container(
      key: const ValueKey('gh_pages_requirements_box'),
      padding: const EdgeInsets.all(StudioSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: StudioRadius.medium,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: StudioIconSize.sm,
                color: scheme.primary,
              ),
              const SizedBox(width: StudioSpacing.xs),
              Expanded(
                child: Text(
                  l10n.t('publish.ghPagesRequirementsTitle'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: StudioSpacing.xs),
          requirement(Icons.home_outlined, l10n.t('publish.ghPagesRootSite')),
          requirement(
            Icons.account_tree_outlined,
            l10n.tf('publish.ghPagesProjectSite', {
              'repo': projectRepo,
              'branch': 'gh-pages',
            }),
          ),
          requirement(
            Icons.settings_suggest_outlined,
            l10n.t('publish.ghPagesEnableHint'),
          ),
          const SizedBox(height: StudioSpacing.xxs),
          SelectableText(
            pagesUrl,
            key: const ValueKey('gh_pages_url_preview'),
            textDirection: TextDirection.ltr,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
