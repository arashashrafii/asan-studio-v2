import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  String? cancelLabel,
  bool destructive = false,
}) async {
  final l10n = context.l10n;
  final resolvedConfirm = confirmLabel ?? l10n.t('app.confirm');
  final resolvedCancel = cancelLabel ?? l10n.t('app.cancel');

  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return AlertDialog(
        icon: Icon(
          destructive
              ? Icons.warning_amber_rounded
              : Icons.help_outline_rounded,
          color: destructive
              ? theme.colorScheme.error
              : theme.colorScheme.primary,
          size: StudioIconSize.xl,
        ),
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(message),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(ctx).pop(false),
            icon: const Icon(Icons.close_rounded, size: StudioIconSize.md),
            label: Text(resolvedCancel),
          ),
          FilledButton.icon(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                  )
                : null,
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: Icon(
              destructive ? Icons.delete_outline_rounded : Icons.check_rounded,
              size: StudioIconSize.md,
            ),
            label: Text(resolvedConfirm),
          ),
        ],
      );
    },
  );
  return result == true;
}
