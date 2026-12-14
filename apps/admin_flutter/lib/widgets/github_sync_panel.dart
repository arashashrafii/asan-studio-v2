import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../models/theme_config.dart';
import '../services/github_pages_publisher.dart';
import '../state/studio_controller.dart';
import 'github_device_authorization_dialog.dart';
import 'studio_ui.dart';

/// Crisp GitHub Octocat vector emblem for clean light/dark rendering without external assets.
class GitHubMarkIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const GitHubMarkIcon({
    super.key,
    this.size = 24,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GitHubMarkPainter(resolvedColor),
      ),
    );
  }
}

class _GitHubMarkPainter extends CustomPainter {
  final Color color;

  const _GitHubMarkPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final sx = size.width / 24.0;
    final sy = size.height / 24.0;
    canvas.save();
    canvas.scale(sx, sy);

    final path = Path()
      ..moveTo(12, 1.5)
      ..cubicTo(6.2, 1.5, 1.5, 6.2, 1.5, 12.0)
      ..cubicTo(1.5, 16.64, 4.51, 20.57, 8.68, 21.96)
      ..cubicTo(9.2, 22.06, 9.39, 21.73, 9.39, 21.45)
      ..cubicTo(9.39, 21.2, 9.38, 20.54, 9.38, 19.66)
      ..cubicTo(6.46, 20.3, 5.84, 18.25, 5.84, 18.25)
      ..cubicTo(5.36, 17.04, 4.68, 16.72, 4.68, 16.72)
      ..cubicTo(3.73, 16.07, 4.75, 16.08, 4.75, 16.08)
      ..cubicTo(5.8, 16.15, 6.35, 17.16, 6.35, 17.16)
      ..cubicTo(7.28, 18.76, 8.8, 18.3, 9.42, 18.03)
      ..cubicTo(9.51, 17.35, 9.78, 16.89, 10.08, 16.63)
      ..cubicTo(7.75, 16.36, 5.3, 15.47, 5.3, 11.45)
      ..cubicTo(5.3, 10.31, 5.71, 9.38, 6.38, 8.65)
      ..cubicTo(6.27, 8.39, 5.91, 7.31, 6.48, 5.87)
      ..cubicTo(6.48, 5.87, 7.36, 5.59, 9.37, 6.95)
      ..cubicTo(10.21, 6.72, 11.11, 6.6, 12.0, 6.6)
      ..cubicTo(12.89, 6.6, 13.79, 6.72, 14.63, 6.95)
      ..cubicTo(16.64, 5.59, 17.52, 5.87, 17.52, 5.87)
      ..cubicTo(18.09, 7.31, 17.73, 8.39, 17.62, 8.65)
      ..cubicTo(18.29, 9.38, 18.7, 10.31, 18.7, 11.45)
      ..cubicTo(18.7, 15.48, 16.24, 16.36, 13.9, 16.62)
      ..cubicTo(14.28, 16.95, 14.62, 17.6, 14.62, 18.6)
      ..cubicTo(14.62, 20.03, 14.61, 21.18, 14.61, 21.45)
      ..cubicTo(14.61, 21.73, 14.8, 22.07, 15.33, 21.96)
      ..cubicTo(19.49, 20.57, 22.5, 16.64, 22.5, 12.0)
      ..cubicTo(22.5, 6.2, 17.8, 1.5, 12, 1.5)
      ..close();

    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GitHubMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Compact pill selector for the connected GitHub account matching Google AI Studio.
class GitHubAccountPill extends StatelessWidget {
  final String username;
  final bool busy;
  final VoidCallback onSwitchAccount;
  final VoidCallback onDisconnect;

  const GitHubAccountPill({
    super.key,
    required this.username,
    required this.busy,
    required this.onSwitchAccount,
    required this.onDisconnect,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cleanUser = username.trim().isEmpty ? 'github' : username.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.t('github.accountLabel'),
          style: theme.textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: StudioSpacing.xs),
        PopupMenuButton<String>(
          key: const ValueKey('gh_account_pill'),
          enabled: !busy,
          onSelected: (value) {
            switch (value) {
              case 'profile':
                launchUrl(Uri.parse('https://github.com/$cleanUser'));
                break;
              case 'switch':
                onSwitchAccount();
                break;
              case 'disconnect':
                onDisconnect();
                break;
            }
          },
          itemBuilder: (ctx) => [
            PopupMenuItem<String>(
              value: 'profile',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.open_in_new_rounded, size: 18),
                title: Text(l10n.t('github.openRepoLink')),
              ),
            ),
            PopupMenuItem<String>(
              value: 'switch',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.swap_horiz_rounded, size: 18),
                title: Text(l10n.t('github.switchAccount')),
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              value: 'disconnect',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.link_off_rounded,
                  size: 18,
                  color: scheme.error,
                ),
                title: Text(
                  l10n.t('publish.disconnect'),
                  style: TextStyle(color: scheme.error),
                ),
              ),
            ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: scheme.primaryContainer,
                  child: GitHubMarkIcon(
                    size: 14,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: StudioSpacing.sm),
                Text(
                  cleanUser,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: StudioSpacing.xs),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Centered AI-Studio-style 1-click sign-in prompt + optional mobile callback fallback.
class GitHubSignInEmptyState extends StatelessWidget {
  final StudioController controller;
  final bool busy;
  final TextEditingController? callbackController;
  final VoidCallback onSignIn;
  final VoidCallback? onCompleteCallback;
  final VoidCallback? onCancelPending;
  final String? heading;
  final String? body;

  const GitHubSignInEmptyState({
    super.key,
    required this.controller,
    required this.busy,
    required this.onSignIn,
    this.callbackController,
    this.onCompleteCallback,
    this.onCancelPending,
    this.heading,
    this.body,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final showPendingCallback = controller.hasPendingGitHubAuth &&
        callbackController != null &&
        onCompleteCallback != null;

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: StudioSpacing.lg,
        horizontal: StudioSpacing.sm,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GitHubMarkIcon(size: 56),
              const SizedBox(height: StudioSpacing.md),
              Text(
                heading ?? l10n.t('github.signInHeading'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: StudioSpacing.xs),
              Text(
                body ?? l10n.t('github.signInBody'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: StudioSpacing.lg),
              OutlinedButton.icon(
                key: const ValueKey('gh_oauth_signin_btn'),
                onPressed: busy ? null : onSignIn,
                style: OutlinedButton.styleFrom(
                  backgroundColor: scheme.surface,
                  foregroundColor: scheme.onSurface,
                  side: BorderSide(color: scheme.outlineVariant),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                ),
                icon: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.login_rounded, size: 18),
                label: Text(l10n.t('github.signInContinueBtn')),
              ),
              if (showPendingCallback) ...[
                const SizedBox(height: StudioSpacing.lg),
                Container(
                  key: const ValueKey('gh_manual_callback_box'),
                  padding: const EdgeInsets.all(StudioSpacing.md),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: StudioRadius.medium,
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.t('github.manualOAuthTitle'),
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: StudioSpacing.xs),
                      Text(
                        l10n.t('github.manualOAuthDesc'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: StudioSpacing.sm),
                      TextField(
                        key: const ValueKey('gh_manual_callback_input'),
                        controller: callbackController,
                        enabled: !busy,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: l10n.t('github.manualOAuthLabel'),
                          hintText:
                              'asanstudio://github-oauth/callback?sessionCode=...&state=...',
                        ),
                        onSubmitted: (_) => onCompleteCallback?.call(),
                      ),
                      const SizedBox(height: StudioSpacing.sm),
                      Wrap(
                        spacing: StudioSpacing.sm,
                        runSpacing: StudioSpacing.sm,
                        children: [
                          FilledButton.tonalIcon(
                            key: const ValueKey('gh_manual_callback_submit_btn'),
                            onPressed: busy ? null : onCompleteCallback,
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: Text(l10n.t('github.manualOAuthBtn')),
                          ),
                          if (onCancelPending != null)
                            TextButton(
                              onPressed: busy ? null : onCancelPending,
                              child: Text(l10n.t('app.cancel')),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (controller.gitHubOAuthStatus != null &&
                  !controller.gitHubOAuthConfigured &&
                  (controller.gitHubOAuthCallbackUrl ?? '').isNotEmpty) ...[
                const SizedBox(height: StudioSpacing.md),
                Container(
                  key: const ValueKey('gh_oauth_setup_hint_box'),
                  padding: const EdgeInsets.all(StudioSpacing.md),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: StudioRadius.medium,
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.t('publish.ghOAuthNotConfiguredHint'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: StudioSpacing.xs),
                      SelectableText(
                        controller.gitHubOAuthCallbackUrl!,
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: StudioSpacing.xs),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(
                                text: controller.gitHubOAuthCallbackUrl!,
                              ),
                            );
                            controller.showMessage(
                              l10n.t('github.callbackCopied'),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: Text(l10n.t('github.copyCallbackUrl')),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Clean AI-Studio-style GitHub Sync & Repo Management panel shared by PublishScreen and Settings Backup Dialog.
class GitHubSyncPanel extends StatefulWidget {
  final StudioController controller;
  final InstalledTheme? themeOverride;
  final bool showPagesPublishButton;
  final bool backupDestinationMode;
  final Uri? liveUrl;
  final Widget? footerSection;
  final void Function(String repoFullName)? onRepoChanged;

  const GitHubSyncPanel({
    super.key,
    required this.controller,
    this.themeOverride,
    this.showPagesPublishButton = false,
    this.backupDestinationMode = false,
    this.liveUrl,
    this.footerSection,
    this.onRepoChanged,
  });

  @override
  State<GitHubSyncPanel> createState() => _GitHubSyncPanelState();
}

class _GitHubSyncPanelState extends State<GitHubSyncPanel> {
  final _newRepoController = TextEditingController();
  final _callbackController = TextEditingController();
  List<GitHubRepoSummary> _repos = const [];
  String _selectedRepo = '';
  bool _loadingRepos = false;
  bool _creatingRepo = false;
  bool _checkingSync = false;
  bool _createPrivateRepo = false;
  String? _localError;
  String? _localSuccess;
  StreamSubscription<String>? _callbackSub;

  StudioController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _hydrateDefaults();
    _callbackSub = controller.gitHubIncomingCallbacks.listen((url) {
      if (!mounted) return;
      if (!controller.busy && !controller.isGitHubConnected) {
        unawaited(_completeCallback(url));
      }
    });
    if (controller.isGitHubConnected) {
      unawaited(_loadReposAndInspect());
    } else if (controller.gitHubOAuthStatus == null) {
      unawaited(controller.loadGitHubState());
    }
  }

  @override
  void dispose() {
    _callbackSub?.cancel();
    _newRepoController.dispose();
    _callbackController.dispose();
    super.dispose();
  }

  void _hydrateDefaults() {
    final siteSlug = controller.derivedCloudflareProjectName.isNotEmpty
        ? controller.derivedCloudflareProjectName
        : (widget.themeOverride?.id ?? 'my-asan-site');
    if (_newRepoController.text.trim().isEmpty) {
      _newRepoController.text = siteSlug;
    }
    if (_selectedRepo.isEmpty) {
      final saved = (widget.backupDestinationMode
              ? controller.gitHubBackupRepositoryName
              : controller.gitHubStatus?.repoName)
          ?.trim() ?? '';
      _selectedRepo = saved.isNotEmpty
          ? saved
          : (widget.backupDestinationMode ? '' : siteSlug);
    }
  }

  String _resolvedRepoTarget() {
    if (widget.backupDestinationMode && _selectedRepo.trim().isEmpty) {
      return '';
    }
    final owner = controller.gitHubStatus?.username ?? '';
    final fallbackSlug = controller.derivedCloudflareProjectName.isNotEmpty
        ? controller.derivedCloudflareProjectName
        : 'asan-studio-site';
    if (owner.isNotEmpty) {
      final resolved = GitHubPagesPublisher.resolveTargetOwnerAndRepo(
        _selectedRepo.isNotEmpty ? _selectedRepo : _newRepoController.text,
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

  Future<void> _loadReposAndInspect() async {
    if (!controller.isGitHubConnected || _loadingRepos) return;
    setState(() {
      _loadingRepos = true;
      _localError = null;
    });
    try {
      final list = await controller.listGitHubRepositories();
      if (!mounted) return;
      setState(() {
        _repos = list;
        _loadingRepos = false;
        final saved = (widget.backupDestinationMode
                ? controller.gitHubBackupRepositoryName
                : controller.gitHubStatus?.repoName)
            ?.trim() ?? '';
        if (saved.isNotEmpty) {
          _selectedRepo = saved;
        } else if (!widget.backupDestinationMode &&
            _selectedRepo.isEmpty &&
            list.isNotEmpty) {
          _selectedRepo = list.first.fullName;
        }
      });
      await _inspectSync();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingRepos = false;
        _localError = e.toString();
      });
    }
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

  Future<void> _signInWithGitHub() async {
    setState(() {
      _localError = null;
      _localSuccess = null;
    });
    await runGitHubDeviceSignIn(
      context,
      cancel: controller.publishing.cancelPendingGitHubAuth,
      connect: (prompt) => controller.connectGitHubWithOAuth(
        repoName: widget.backupDestinationMode || _selectedRepo.trim().isEmpty
            ? null
            : _selectedRepo.trim(),
        onDeviceAuthorization: prompt,
      ),
    );
    if (!mounted) return;
    if (controller.isGitHubConnected) {
      await _loadReposAndInspect();
    }
  }

  Future<void> _completeCallback([String? explicitUrl]) async {
    final l10n = context.l10n;
    final raw = (explicitUrl ?? _callbackController.text).trim();
    if (raw.isEmpty) {
      setState(() => _localError = l10n.t('github.manualOAuthDesc'));
      return;
    }
    setState(() {
      _localError = null;
      _localSuccess = null;
    });
    await controller.completeGitHubCallback(
      raw,
      repoName: widget.backupDestinationMode || _selectedRepo.trim().isEmpty
          ? null
          : _selectedRepo.trim(),
    );
    if (!mounted) return;
    if (controller.isGitHubConnected) {
      _callbackController.clear();
      await _loadReposAndInspect();
    }
  }

  Future<void> _createRepository() async {
    final rawName = _newRepoController.text.trim();
    if (rawName.isEmpty || _creatingRepo) return;
    final l10n = context.l10n;
    setState(() {
      _creatingRepo = true;
      _localError = null;
      _localSuccess = null;
    });
    try {
      final created = await controller.createGitHubRepository(
        repoName: rawName,
        isPrivate: _createPrivateRepo,
      );
      if (!mounted) return;
      if (created == null) {
        throw Exception(
          controller.publishError ?? 'Failed to create repository.',
        );
      }
      setState(() {
        _creatingRepo = false;
        _selectedRepo = created.fullName;
        _repos = [
          created,
          ..._repos.where((r) => r.fullName != created.fullName),
        ];
        _localSuccess = l10n.tf('github.repoCreatedMsg', {
          'repo': created.fullName,
        });
      });
      if (!widget.backupDestinationMode) {
        widget.onRepoChanged?.call(created.fullName);
      }
      unawaited(_inspectSync());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _creatingRepo = false;
        _localError = e.toString();
      });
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
        _localSuccess = res.message ??
            l10n.tf('ai.themeBackupSuccess', {
              'repo': repoName.isNotEmpty ? repoName : 'GitHub',
            });
      });
      if (repoName.isNotEmpty) {
        if (!widget.backupDestinationMode) {
          widget.onRepoChanged?.call(repoName);
        }
      }
      unawaited(_loadReposAndInspect());
    } catch (e) {
      if (!mounted) return;
      setState(() => _localError = e.toString());
    }
  }

  Future<void> _pullSync() async {
    final l10n = context.l10n;
    final targetRepo = _resolvedRepoTarget();
    if (!targetRepo.contains('/')) return;
    final branch = _repos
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
        final username = controller.gitHubStatus?.username ?? '';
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
              GitHubSignInEmptyState(
                controller: controller,
                busy: controller.busy,
                callbackController: _callbackController,
                onSignIn: _signInWithGitHub,
                onCompleteCallback: () => _completeCallback(),
                onCancelPending: () {
                  _callbackController.clear();
                  controller.cancelPendingGitHubAuth();
                },
              ),
              if (widget.footerSection != null) widget.footerSection!,
            ],
          );
        }

        final eligibleRepos = widget.backupDestinationMode
            ? _repos.where((r) => r.isPrivate && r.canPush).toList()
            : _repos;
        final dropdownItems = <String>[
          for (final r in eligibleRepos) r.fullName,
          if (!_repos.any(
            (r) => r.fullName.toLowerCase() == targetRepo.toLowerCase(),
          ) && targetRepo.isNotEmpty)
            targetRepo,
        ];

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

            // Connected GitHub Account Pill + Refresh
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                GitHubAccountPill(
                  username: username,
                  busy: controller.busy,
                  onSwitchAccount: _signInWithGitHub,
                  onDisconnect: () async {
                    await controller.disconnectGitHub();
                    if (mounted) {
                      setState(() {
                        _repos = const [];
                        _localError = null;
                        _localSuccess = null;
                      });
                    }
                  },
                ),
                const Spacer(),
                if (targetRepo.contains('/'))
                  IconButton(
                    tooltip: l10n.t('github.openRepoLink'),
                    onPressed: () =>
                        launchUrl(Uri.parse('https://github.com/$targetRepo')),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  ),
                IconButton(
                  key: const ValueKey('gh_refresh_repos_btn'),
                  tooltip: l10n.t('themeImport.refreshRepos'),
                  onPressed: (controller.busy || _loadingRepos)
                      ? null
                      : _loadReposAndInspect,
                  icon: _loadingRepos
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 18),
                ),
              ],
            ),
            const SizedBox(height: StudioSpacing.md),

            // Repository selector dropdown
            DropdownButtonFormField<String>(
              key: const ValueKey('gh_repo_dropdown'),
              initialValue: dropdownItems
                  .where(
                    (item) => item.toLowerCase() == targetRepo.toLowerCase(),
                  )
                  .firstOrNull,
              decoration: InputDecoration(
                labelText: l10n.t('github.repositoriesLabel'),
                prefixIcon: const Icon(Icons.bookmarks_outlined, size: 18),
              ),
              items: [
                for (final fullName in dropdownItems)
                  DropdownMenuItem<String>(
                    value: fullName,
                    child: Text(
                      fullName,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                    ),
                  ),
              ],
              onChanged: controller.busy
                  ? null
                  : (selected) {
                      if (selected == null || selected.isEmpty) return;
                      setState(() {
                        _selectedRepo = selected;
                        _localError = null;
                        _localSuccess = null;
                      });
                      if (widget.backupDestinationMode) {
                        unawaited(() async {
                          try {
                            await controller.selectGitHubBackupRepository(
                              selected,
                            );
                            if (!mounted) return;
                            setState(() => _selectedRepo = selected);
                            unawaited(_inspectSync());
                          } catch (e) {
                            if (mounted) {
                              setState(() => _localError = e.toString());
                            }
                          }
                        }());
                      } else {
                        controller.selectGitHubRepository(selected);
                        widget.onRepoChanged?.call(selected);
                        unawaited(_inspectSync());
                      }
                    },
            ),
            if (widget.backupDestinationMode && _selectedRepo.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: StudioSpacing.xs),
                child: Text(
                  l10n.t('github.backupDestinationHint'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            const SizedBox(height: StudioSpacing.sm),

            // Single field pre-filled with website name + Create Repository button
            if (!widget.backupDestinationMode)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('gh_new_repo_name_input'),
                    controller: _newRepoController,
                    enabled: !controller.busy && !_creatingRepo,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: l10n.t('github.newRepoNameLabel'),
                      hintText: controller.derivedCloudflareProjectName.isNotEmpty
                          ? controller.derivedCloudflareProjectName
                          : 'my-asan-site',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _createRepository(),
                  ),
                ),
                const SizedBox(width: StudioSpacing.sm),
                FilledButton.tonalIcon(
                  key: const ValueKey('gh_create_repo_btn'),
                  onPressed: (controller.busy || _creatingRepo)
                      ? null
                      : _createRepository,
                  icon: _creatingRepo
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_rounded, size: 18),
                  label: Text(l10n.t('github.createRepoBtn')),
                ),
              ],
            ),
            if (controller.hasGitHubToken)
              Padding(
                padding: const EdgeInsets.only(top: StudioSpacing.xs),
                child: Row(
                  children: [
                    Checkbox(
                      value: _createPrivateRepo,
                      visualDensity: VisualDensity.compact,
                      onChanged: controller.busy
                          ? null
                          : (v) =>
                              setState(() => _createPrivateRepo = v ?? false),
                    ),
                    GestureDetector(
                      onTap: controller.busy
                          ? null
                          : () => setState(
                                () => _createPrivateRepo = !_createPrivateRepo,
                              ),
                      child: Text(
                        l10n.t('publish.ghCreateRepoPrivateLabel'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: StudioSpacing.lg),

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
                        colors: [
                          scheme.surface,
                          scheme.surface,
                        ],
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
                    child: const Center(
                      child: GitHubMarkIcon(size: 38),
                    ),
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
                          icon: const Icon(Icons.lock_outline_rounded, size: 18),
                          label: Text(l10n.t('github.backupViaSettingsBtn')),
                        )
                      else
                        FilledButton.icon(
                          key: const ValueKey('gh_push_sync_btn'),
                          onPressed:
                              controller.busy || !targetRepo.contains('/')
                                  ? null
                                  : _pushSync,
                          icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                          label: Text(l10n.t('github.pushUpdateBtn')),
                        ),
                      OutlinedButton.icon(
                        key: const ValueKey('gh_pull_sync_btn'),
                        onPressed: controller.busy || !targetRepo.contains('/')
                            ? null
                            : _pullSync,
                        icon:
                            const Icon(Icons.cloud_download_outlined, size: 18),
                        label: Text(l10n.t('github.pullBtn')),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (widget.showPagesPublishButton) ...[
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
