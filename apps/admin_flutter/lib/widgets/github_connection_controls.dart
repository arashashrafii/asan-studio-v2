import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../state/studio_controller.dart';
import 'studio_ui.dart';

/// Crisp GitHub Octocat vector emblem for clean light/dark rendering without external assets.
class GitHubMarkIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const GitHubMarkIcon({super.key, this.size = 24, this.color});

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GitHubMarkPainter(resolvedColor)),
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
                Flexible(
                  child: Tooltip(
                    message: cleanUser,
                    child: Text(
                      cleanUser,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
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
  final String? unavailableMessage;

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
    this.unavailableMessage,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final showPendingCallback =
        controller.hasPendingGitHubAuth &&
        callbackController != null &&
        onCompleteCallback != null;

    if (unavailableMessage != null &&
        controller.gitHubOAuthStatus != null &&
        !controller.gitHubOAuthConfigured &&
        !showPendingCallback &&
        (controller.gitHubOAuthCallbackUrl ?? '').isEmpty) {
      return StudioAlertBanner(
        key: const ValueKey('github_source_signin_unavailable'),
        tone: StudioTone.info,
        message: unavailableMessage!,
      );
    }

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
                            key: const ValueKey(
                              'gh_manual_callback_submit_btn',
                            ),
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
