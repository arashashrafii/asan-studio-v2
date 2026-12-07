import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../state/studio_controller.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Compact account badge button displayed in AppBars so the user sees or sets
/// their Google username / email session used by AI & fallback publishing.
class AccountBadgeButton extends StatelessWidget {
  final StudioController controller;

  const AccountBadgeButton({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final email = controller.accountEmail;
    final signedIn = email != null && email.isNotEmpty;
    final scheme = Theme.of(context).colorScheme;
    final shortLabel = signedIn
        ? email.split('@').first
        : l10n.t('account.signIn');

    return Tooltip(
      message: signedIn
          ? l10n.tf('account.signedInAs', {'email': email})
          : l10n.t('account.dialogTitle'),
      child: InkWell(
        key: const ValueKey('account_badge_button'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => showGoogleAccountSignInDialog(context, controller),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: signedIn
                  ? scheme.primary.withValues(alpha: 0.45)
                  : scheme.outlineVariant,
            ),
            color: signedIn
                ? scheme.primaryContainer.withValues(alpha: 0.4)
                : scheme.surfaceContainerLowest,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                signedIn
                    ? Icons.verified_user_rounded
                    : Icons.account_circle_outlined,
                size: 17,
                color: signedIn ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Text(
                  shortLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> showGoogleAccountSignInDialog(
  BuildContext context,
  StudioController controller,
) async {
  final l10n = context.l10n;
  final textController = TextEditingController(text: controller.accountEmail ?? '');
  String? errorText;

  return showDialog<String?>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final scheme = Theme.of(context).colorScheme;
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.account_circle_rounded, color: scheme.primary),
              const SizedBox(width: StudioSpacing.sm),
              Expanded(child: Text(l10n.t('account.dialogTitle'))),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('account.dialogSubtitle'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: StudioSpacing.lg),
                TextField(
                  key: const ValueKey('google_account_email_input'),
                  controller: textController,
                  keyboardType: TextInputType.emailAddress,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.t('account.emailLabel'),
                    hintText: l10n.t('account.emailHint'),
                    prefixIcon: const Icon(Icons.alternate_email_rounded),
                    errorText: errorText,
                  ),
                  onSubmitted: (_) async {
                    final email = textController.text.trim();
                    if (!_emailPattern.hasMatch(email)) {
                      setState(() => errorText = l10n.t('account.emailInvalid'));
                      return;
                    }
                    await controller.setAccountEmail(email);
                    if (dialogContext.mounted) Navigator.of(dialogContext).pop(email);
                  },
                ),
              ],
            ),
          ),
          actions: [
            if (controller.accountEmail != null &&
                controller.accountEmail!.isNotEmpty)
              TextButton(
                onPressed: () async {
                  await controller.setAccountEmail(null);
                  if (dialogContext.mounted) Navigator.of(dialogContext).pop(null);
                },
                child: Text(l10n.t('account.signOut')),
              ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(controller.accountEmail),
              child: Text(l10n.t('app.cancel')),
            ),
            FilledButton(
              key: const ValueKey('google_account_save_button'),
              onPressed: () async {
                final email = textController.text.trim();
                if (!_emailPattern.hasMatch(email)) {
                  setState(() => errorText = l10n.t('account.emailInvalid'));
                  return;
                }
                await controller.setAccountEmail(email);
                if (dialogContext.mounted) Navigator.of(dialogContext).pop(email);
              },
              child: Text(l10n.t('account.saveAccount')),
            ),
          ],
        );
      },
    ),
  );
}
