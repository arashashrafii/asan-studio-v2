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
  final textController = TextEditingController(
    text: controller.accountEmail ?? '',
  );
  final cfTokenController = TextEditingController();
  final ghTokenController = TextEditingController();
  String? errorText;
  String? serviceError;
  bool showCfTokenInput = false;
  bool showGhTokenInput = false;
  bool serviceBusy = false;

  if (controller.gitHubStatus == null || controller.cloudflareStatus == null) {
    // Load persisted host states lazily without blocking dialog open.
    controller.loadPublishStates();
  }

  Future<void> saveGoogleAccount(
    BuildContext dialogContext,
    StateSetter setState,
  ) async {
    final email = textController.text.trim();
    if (!_emailPattern.hasMatch(email)) {
      setState(() => errorText = l10n.t('account.emailInvalid'));
      return;
    }
    await controller.setAccountEmail(email);
    final cfConnected = controller.cloudflareStatus?.authenticated == true;
    final ghConnected = controller.isGitHubConnected;
    if (!cfConnected && !ghConnected) {
      controller.showMessage(
        l10n.tf('account.afterSignInBanner', {'email': email}),
      );
    }
    if (dialogContext.mounted) {
      Navigator.of(dialogContext).pop(email);
    }
  }

  return showDialog<String?>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final scheme = Theme.of(context).colorScheme;
        final cfConnected = controller.cloudflareStatus?.authenticated == true;
        final ghConnected = controller.isGitHubConnected;

        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.account_circle_rounded, color: scheme.primary),
              const SizedBox(width: StudioSpacing.sm),
              Expanded(child: Text(l10n.t('account.dialogTitle'))),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    onSubmitted: (_) => saveGoogleAccount(dialogContext, setState),
                  ),
                  const SizedBox(height: StudioSpacing.lg),
                  Container(
                    key: const ValueKey('account_connections_panel'),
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
                          l10n.t('account.connectServicesTitle'),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.t('account.connectServicesSubtitle'),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(height: StudioSpacing.md),
                        // Cloudflare row
                        Row(
                          children: [
                            Icon(
                              cfConnected
                                  ? Icons.check_circle_rounded
                                  : Icons.cloud_outlined,
                              size: 18,
                              color: cfConnected
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: StudioSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.t('account.connectCloudflareLabel'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    cfConnected
                                        ? l10n.tf('account.connectedAs', {
                                            'name': controller
                                                    .cloudflareStatus
                                                    ?.accountName ??
                                                'Cloudflare',
                                          })
                                        : l10n.t('account.notConnectedYet'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            if (!cfConnected)
                              OutlinedButton(
                                key: const ValueKey('account_connect_cf_btn'),
                                onPressed: serviceBusy
                                    ? null
                                    : () async {
                                        if (controller.cloudflareOAuthConfigured) {
                                          setState(() {
                                            serviceBusy = true;
                                            serviceError = null;
                                          });
                                          try {
                                            await controller.connectCloudflare();
                                          } catch (e) {
                                            serviceError = e.toString();
                                          } finally {
                                            if (dialogContext.mounted) {
                                              setState(() => serviceBusy = false);
                                            }
                                          }
                                        } else {
                                          setState(() {
                                            showCfTokenInput = !showCfTokenInput;
                                            serviceError = null;
                                          });
                                        }
                                      },
                                child: Text(l10n.t('account.connectCloudflareBtn')),
                              ),
                          ],
                        ),
                        if (showCfTokenInput && !cfConnected) ...[
                          const SizedBox(height: StudioSpacing.sm),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const ValueKey('account_cf_token_input'),
                                  controller: cfTokenController,
                                  obscureText: true,
                                  decoration: InputDecoration(
                                    labelText: l10n.t('publish.tokenLabel'),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: StudioSpacing.sm),
                              FilledButton.tonal(
                                onPressed: serviceBusy
                                    ? null
                                    : () async {
                                        final token = cfTokenController.text.trim();
                                        if (token.isEmpty) return;
                                        setState(() {
                                          serviceBusy = true;
                                          serviceError = null;
                                        });
                                        try {
                                          await controller.connectCloudflareWithToken(token);
                                          if (controller.cloudflareStatus?.authenticated == true) {
                                            showCfTokenInput = false;
                                          } else {
                                            serviceError = controller.publishError;
                                          }
                                        } catch (e) {
                                          serviceError = e.toString();
                                        } finally {
                                          if (dialogContext.mounted) {
                                            setState(() => serviceBusy = false);
                                          }
                                        }
                                      },
                                child: Text(l10n.t('publish.connectToken')),
                              ),
                            ],
                          ),
                        ],
                        const Divider(height: 20),
                        // GitHub row
                        Row(
                          children: [
                            Icon(
                              ghConnected
                                  ? Icons.check_circle_rounded
                                  : Icons.code_rounded,
                              size: 18,
                              color: ghConnected
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: StudioSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.t('account.connectGitHubLabel'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    ghConnected
                                        ? l10n.tf('account.connectedAs', {
                                            'name':
                                                '@${controller.gitHubStatus?.username ?? 'github'}',
                                          })
                                        : l10n.t('account.notConnectedYet'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            if (!ghConnected)
                              OutlinedButton(
                                key: const ValueKey('account_connect_gh_btn'),
                                onPressed: serviceBusy
                                    ? null
                                    : () => setState(() {
                                        showGhTokenInput = !showGhTokenInput;
                                        serviceError = null;
                                      }),
                                child: Text(l10n.t('account.connectGitHubBtn')),
                              ),
                          ],
                        ),
                        if (showGhTokenInput && !ghConnected) ...[
                          const SizedBox(height: StudioSpacing.sm),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const ValueKey('account_gh_token_input'),
                                  controller: ghTokenController,
                                  obscureText: true,
                                  decoration: InputDecoration(
                                    labelText: l10n.t('publish.tokenLabel'),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: StudioSpacing.sm),
                              FilledButton.tonal(
                                key: const ValueKey('account_gh_token_submit'),
                                onPressed: serviceBusy
                                    ? null
                                    : () async {
                                        final token = ghTokenController.text.trim();
                                        if (token.isEmpty) return;
                                        setState(() {
                                          serviceBusy = true;
                                          serviceError = null;
                                        });
                                        try {
                                          await controller.connectGitHub(token: token);
                                          if (controller.isGitHubConnected) {
                                            showGhTokenInput = false;
                                          } else {
                                            serviceError = controller.publishError;
                                          }
                                        } catch (e) {
                                          serviceError = e.toString();
                                        } finally {
                                          if (dialogContext.mounted) {
                                            setState(() => serviceBusy = false);
                                          }
                                        }
                                      },
                                child: Text(l10n.t('publish.connectToken')),
                              ),
                            ],
                          ),
                        ],
                        if (serviceError != null && serviceError!.isNotEmpty) ...[
                          const SizedBox(height: StudioSpacing.sm),
                          Text(
                            serviceError!,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: scheme.error,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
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
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.accountEmail),
              child: Text(l10n.t('app.cancel')),
            ),
            FilledButton(
              key: const ValueKey('google_account_save_button'),
              onPressed: serviceBusy
                  ? null
                  : () => saveGoogleAccount(dialogContext, setState),
              child: Text(l10n.t('account.saveAccount')),
            ),
          ],
        );
      },
    ),
  );
}
