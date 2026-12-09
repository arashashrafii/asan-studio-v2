import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../services/google_auth_bridge.dart';
import '../state/studio_controller.dart';

/// Ensures the user has a verified Google account session before using any AI feature.
/// If not signed in yet, prompts inline with the Sign in with Google OAuth dialog.
Future<bool> ensureAiGoogleSignIn(
  BuildContext context,
  StudioController controller,
) async {
  final existing = controller.accountEmail?.trim() ?? '';
  if (existing.isNotEmpty) return true;
  final l10n = context.l10n;
  final result = await showGoogleAccountSignInDialog(
    context,
    controller,
    titleOverride: l10n.t('account.aiLoginTitle'),
    subtitleOverride: l10n.t('account.aiLoginPrompt'),
  );
  final updated = controller.accountEmail?.trim() ?? '';
  return (result != null && result.isNotEmpty) || updated.isNotEmpty;
}

Future<String?> showGoogleAccountSignInDialog(
  BuildContext context,
  StudioController controller, {
  String? titleOverride,
  String? subtitleOverride,
}) async {
  final l10n = context.l10n;
  final emailCtrl = TextEditingController(text: controller.accountEmail ?? '');
  bool loading = false;
  String? errorText;

  Future<void> triggerGoogleOAuth(
    BuildContext dialogContext,
    StateSetter setState,
  ) async {
    if (loading) return;
    setState(() {
      loading = true;
      errorText = null;
    });
    final res = await signInWithGooglePopup();
    if (!dialogContext.mounted) return;
    if (res.isSuccess) {
      await controller.setAccountEmail(res.email!.trim());
      if (dialogContext.mounted) {
        Navigator.of(dialogContext).pop(res.email!.trim());
      }
      return;
    }
    setState(() {
      loading = false;
      if (!res.cancelled) {
        errorText = res.error ?? l10n.t('account.googleSignInFailed');
      }
    });
  }

  return showDialog<String?>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final scheme = Theme.of(context).colorScheme;
        final currentEmail = controller.accountEmail?.trim() ?? '';
        final isSignedIn = currentEmail.isNotEmpty;

        return AlertDialog(
          title: Row(
            children: [
              const _GoogleGLogo(size: 22),
              const SizedBox(width: StudioSpacing.sm),
              Expanded(
                child: Text(titleOverride ?? l10n.t('account.dialogTitle')),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  subtitleOverride ?? l10n.t('account.dialogSubtitle'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                if (isSignedIn) ...[
                  const SizedBox(height: StudioSpacing.md),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: StudioSpacing.md,
                      vertical: StudioSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 18,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: StudioSpacing.sm),
                        Expanded(
                          child: Text(
                            l10n.tf('account.signedInAs', {'email': currentEmail}),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: StudioSpacing.lg),
                SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    key: const ValueKey('google_signin_oauth_button'),
                    onPressed: loading
                        ? null
                        : () => triggerGoogleOAuth(dialogContext, setState),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF1F1F1F),
                      side: const BorderSide(color: Color(0xFF747775)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: loading
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                              const SizedBox(width: StudioSpacing.sm),
                              Text(l10n.t('account.googleSigningIn')),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const _GoogleGLogo(size: 20),
                              const SizedBox(width: 12),
                              Text(
                                isSignedIn
                                    ? l10n.t('account.switchGoogleAccount')
                                    : l10n.t('setup.signInGoogleBtn'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  color: Color(0xFF1F1F1F),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: StudioSpacing.md),
                TextField(
                  key: const ValueKey('google_account_email_input'),
                  controller: emailCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.t('account.emailLabel'),
                    hintText: 'user@gmail.com',
                  ),
                ),
                const SizedBox(height: StudioSpacing.xs),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    key: const ValueKey('google_account_save_button'),
                    onPressed: () async {
                      final email = emailCtrl.text.trim();
                      if (email.isNotEmpty) {
                        await controller.setAccountEmail(email);
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(email);
                        }
                      }
                    },
                    child: Text(l10n.t('app.apply')),
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: StudioSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(StudioSpacing.sm),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      errorText!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onErrorContainer,
                          ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            if (isSignedIn)
              TextButton(
                key: const ValueKey('google_account_signout_button'),
                onPressed: loading
                    ? null
                    : () async {
                        await signOutGoogleSession();
                        await controller.setAccountEmail(null);
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(null);
                        }
                      },
                child: Text(l10n.t('account.signOut')),
              ),
            TextButton(
              onPressed: loading
                  ? null
                  : () => Navigator.of(dialogContext).pop(controller.accountEmail),
              child: Text(l10n.t('app.cancel')),
            ),
          ],
        );
      },
    ),
  );
}

class _GoogleGLogo extends StatelessWidget {
  final double size;

  const _GoogleGLogo({required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GoogleGLogoPainter(),
    );
  }
}

class _GoogleGLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = Offset(s / 2, s / 2);
    final radius = s * 0.42;
    final stroke = s * 0.18;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top arc
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.55, 1.9, false, paint);

    // Yellow left-top arc
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.35, 1.38, false, paint);

    // Green bottom arc
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.55, 1.8, false, paint);

    // Blue right-bottom arc
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.08, 0.65, false, paint);

    // Horizontal blue bar
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(s * 0.5, s * 0.42, s * 0.42, s * 0.16),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
