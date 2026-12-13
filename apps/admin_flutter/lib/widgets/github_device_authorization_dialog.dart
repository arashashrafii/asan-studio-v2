import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../services/github_oauth_service.dart';

Future<bool> promptForGitHubDeviceAuthorization(
  BuildContext context,
  GitHubDeviceAuthorization authorization,
) async {
  final l10n = context.l10n;
  String? launchError;
  final approved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(l10n.t('github.deviceTitle')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.t('github.deviceInstructions')),
            const SizedBox(height: StudioSpacing.md),
            SelectableText(
              authorization.userCode,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: StudioSpacing.sm),
            SelectableText(authorization.verificationUri),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: authorization.userCode),
                  );
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(
                        content: Text(l10n.t('github.deviceCodeCopied')),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.copy_rounded),
                label: Text(l10n.t('github.copyDeviceCode')),
              ),
            ),
            if (launchError != null) ...[
              const SizedBox(height: StudioSpacing.sm),
              Text(
                launchError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.t('app.cancel')),
          ),
          FilledButton(
            onPressed: () async {
              final opened = await launchUrl(
                Uri.parse(authorization.verificationUri),
                mode: LaunchMode.externalApplication,
              );
              if (!dialogContext.mounted) return;
              if (opened) {
                Navigator.of(dialogContext).pop(true);
              } else {
                setDialogState(() {
                  launchError = l10n.t('github.deviceLaunchFailed');
                });
              }
            },
            child: Text(l10n.t('github.openVerificationPage')),
          ),
        ],
      ),
    ),
  );
  return approved == true;
}
