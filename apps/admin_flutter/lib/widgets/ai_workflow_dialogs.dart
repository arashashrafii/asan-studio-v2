import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../models/content_v2.dart';
import '../models/theme_config.dart';
import '../state/studio_controller.dart';

/// Feature 1: Creates an Asan Studio Theme Contract v1 Hugo theme using Gemini AI,
/// then guides the user to back up the generated theme source & CMS data to GitHub.
Future<InstalledTheme?> showAiThemeGeneratorDialog(
  BuildContext context,
  StudioController controller, {
  bool applyImmediately = true,
}) async {
  final l10n = context.l10n;
  final promptCtrl = TextEditingController();
  final ghTokenCtrl = TextEditingController();
  final ghRepoCtrl = TextEditingController(
    text: controller.gitHubStatus?.repoName ?? controller.derivedCloudflareProjectName,
  );
  String? error;
  bool loading = false;
  InstalledTheme? createdTheme;
  bool showGitHubConnect = false;
  bool backupBusy = false;
  String? backupSuccess;
  String? backupError;

  return showDialog<InstalledTheme?>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final scheme = Theme.of(context).colorScheme;
        final ghConnected = controller.isGitHubConnected;

        if (createdTheme != null) {
          final themeObj = createdTheme!;
          return AlertDialog(
            key: const ValueKey('ai_theme_backup_guide_dialog'),
            title: Row(
              children: [
                Icon(Icons.check_circle_outline_rounded, color: scheme.primary),
                const SizedBox(width: StudioSpacing.sm),
                Expanded(child: Text(l10n.t('ai.themeBackupTitle'))),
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
                      l10n.tf('ai.themeBackupDesc', {'name': themeObj.name}),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: StudioSpacing.lg),
                    if (!ghConnected && !showGitHubConnect)
                      Container(
                        padding: const EdgeInsets.all(StudioSpacing.md),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Text(
                          l10n.t('ai.themeConnectGitHubPrompt'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    if (ghConnected || showGitHubConnect) ...[
                      if (!ghConnected) ...[
                        TextField(
                          key: const ValueKey('ai_theme_gh_token_input'),
                          controller: ghTokenCtrl,
                          enabled: !backupBusy,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: l10n.t('publish.tokenLabel'),
                          ),
                        ),
                        const SizedBox(height: StudioSpacing.sm),
                      ],
                      TextField(
                        key: const ValueKey('ai_theme_gh_repo_input'),
                        controller: ghRepoCtrl,
                        enabled: !backupBusy,
                        decoration: InputDecoration(
                          labelText: l10n.t('publish.githubRepoLabel'),
                        ),
                      ),
                    ],
                    if (backupBusy) ...[
                      const SizedBox(height: StudioSpacing.md),
                      Row(
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: StudioSpacing.md),
                          Expanded(child: Text(l10n.t('ai.themeBackupConnecting'))),
                        ],
                      ),
                    ],
                    if (backupSuccess != null) ...[
                      const SizedBox(height: StudioSpacing.md),
                      Row(
                        children: [
                          Icon(Icons.cloud_done_rounded, size: 18, color: scheme.primary),
                          const SizedBox(width: StudioSpacing.sm),
                          Expanded(
                            child: Text(
                              backupSuccess!,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (backupError != null) ...[
                      const SizedBox(height: StudioSpacing.md),
                      Text(
                        backupError!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.error,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              OutlinedButton.icon(
                key: const ValueKey('ai_theme_download_zip_btn'),
                onPressed: backupBusy
                    ? null
                    : () => controller.downloadThemeSourceZip(themeObj),
                icon: const Icon(Icons.folder_zip_outlined, size: 18),
                label: Text(l10n.t('ai.themeDownloadSourceZip')),
              ),
              if (ghConnected)
                FilledButton.icon(
                  key: const ValueKey('ai_theme_backup_github_btn'),
                  onPressed: backupBusy
                      ? null
                      : () async {
                          setState(() {
                            backupBusy = true;
                            backupError = null;
                            backupSuccess = null;
                          });
                          try {
                            final res = await controller.backupThemeAndDataToGitHub(
                              theme: themeObj,
                              repoName: ghRepoCtrl.text,
                            );
                            if (dialogContext.mounted) {
                              setState(() {
                                backupBusy = false;
                                backupSuccess = res.message ??
                                    l10n.tf('ai.themeBackupSuccess', {
                                      'repo': res.projectName ?? 'GitHub',
                                    });
                              });
                            }
                          } catch (e) {
                            if (dialogContext.mounted) {
                              setState(() {
                                backupBusy = false;
                                backupError = e.toString();
                              });
                            }
                          }
                        },
                  icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                  label: Text(l10n.t('ai.themeBackupToGitHub')),
                )
              else if (!showGitHubConnect)
                FilledButton.icon(
                  key: const ValueKey('ai_theme_connect_github_btn'),
                  onPressed: backupBusy
                      ? null
                      : () => setState(() => showGitHubConnect = true),
                  icon: const Icon(Icons.code_rounded, size: 18),
                  label: Text(l10n.t('ai.themeConnectAndBackup')),
                )
              else
                FilledButton.icon(
                  key: const ValueKey('ai_theme_gh_connect_submit_btn'),
                  onPressed: backupBusy
                      ? null
                      : () async {
                          final token = ghTokenCtrl.text.trim();
                          if (token.isEmpty) return;
                          setState(() {
                            backupBusy = true;
                            backupError = null;
                          });
                          try {
                            await controller.connectGitHub(
                              token: token,
                              repoName: ghRepoCtrl.text,
                            );
                            if (!controller.isGitHubConnected) {
                              throw Exception(
                                controller.publishError ?? 'GitHub connection failed.',
                              );
                            }
                            final res = await controller.backupThemeAndDataToGitHub(
                              theme: themeObj,
                              repoName: ghRepoCtrl.text,
                            );
                            if (dialogContext.mounted) {
                              setState(() {
                                backupBusy = false;
                                backupSuccess = res.message ??
                                    l10n.tf('ai.themeBackupSuccess', {
                                      'repo': res.projectName ?? 'GitHub',
                                    });
                              });
                            }
                          } catch (e) {
                            if (dialogContext.mounted) {
                              setState(() {
                                backupBusy = false;
                                backupError = e.toString();
                              });
                            }
                          }
                        },
                  icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                  label: Text(l10n.t('ai.themeConnectAndBackup')),
                ),
              TextButton(
                key: const ValueKey('ai_theme_done_btn'),
                onPressed: backupBusy
                    ? null
                    : () => Navigator.of(dialogContext).pop(themeObj),
                child: Text(l10n.t('ai.themeBackupDone')),
              ),
            ],
          );
        }

        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.palette_outlined, color: scheme.primary),
              const SizedBox(width: StudioSpacing.sm),
              Expanded(child: Text(l10n.t('ai.themeDialogTitle'))),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.t('ai.themeDialogSubtitle'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: StudioSpacing.lg),
                TextField(
                  key: const ValueKey('ai_theme_prompt_input'),
                  controller: promptCtrl,
                  enabled: !loading,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: l10n.t('ai.themePromptHint'),
                  ),
                ),
                if (loading) ...[
                  const SizedBox(height: StudioSpacing.lg),
                  Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: StudioSpacing.md),
                      Expanded(child: Text(l10n.t('ai.themeGenerating'))),
                    ],
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: StudioSpacing.md),
                  Text(
                    error!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.error,
                        ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: loading ? null : () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.t('app.cancel')),
            ),
            FilledButton.icon(
              key: const ValueKey('ai_theme_submit_btn'),
              onPressed: loading
                  ? null
                  : () async {
                      final prompt = promptCtrl.text.trim();
                      if (prompt.isEmpty) return;
                      setState(() {
                        loading = true;
                        error = null;
                      });
                      try {
                        final created = await controller.generateAiTheme(
                          prompt,
                          applyImmediately: applyImmediately,
                        );
                        if (dialogContext.mounted) {
                          setState(() {
                            loading = false;
                            createdTheme = created;
                            if (ghRepoCtrl.text.trim().isEmpty) {
                              ghRepoCtrl.text = controller.derivedCloudflareProjectName.isNotEmpty
                                  ? controller.derivedCloudflareProjectName
                                  : created.id;
                            }
                          });
                        }
                      } catch (e) {
                        if (dialogContext.mounted) {
                          setState(() {
                            loading = false;
                            error = e.toString();
                          });
                        }
                      }
                    },
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(l10n.t('app.create')),
            ),
          ],
        );
      },
    ),
  );
}

/// Feature 4: Creates a complete ContentV2 Page using Gemini AI.
Future<PageV2?> showAiPageDialog(
  BuildContext context,
  StudioController controller,
) async {
  final l10n = context.l10n;
  final promptCtrl = TextEditingController();
  bool generateImages = true;
  bool loading = false;
  String? error;

  return showDialog<PageV2?>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final scheme = Theme.of(context).colorScheme;
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: scheme.primary),
              const SizedBox(width: StudioSpacing.sm),
              Expanded(child: Text(l10n.t('ai.pageDialogTitle'))),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.t('ai.pageDialogSubtitle'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: StudioSpacing.lg),
                TextField(
                  key: const ValueKey('ai_page_prompt_input'),
                  controller: promptCtrl,
                  enabled: !loading,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: l10n.t('ai.pagePromptHint'),
                  ),
                ),
                const SizedBox(height: StudioSpacing.sm),
                CheckboxListTile(
                  value: generateImages,
                  onChanged: loading
                      ? null
                      : (v) => setState(() => generateImages = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    l10n.t('ai.pageGenerateImages'),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                if (loading) ...[
                  const SizedBox(height: StudioSpacing.md),
                  Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: StudioSpacing.md),
                      Expanded(child: Text(l10n.t('ai.pageGenerating'))),
                    ],
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: StudioSpacing.md),
                  Text(
                    error!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.error,
                        ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: loading ? null : () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.t('app.cancel')),
            ),
            FilledButton.icon(
              key: const ValueKey('ai_page_submit_btn'),
              onPressed: loading
                  ? null
                  : () async {
                      final prompt = promptCtrl.text.trim();
                      if (prompt.isEmpty) return;
                      setState(() {
                        loading = true;
                        error = null;
                      });
                      try {
                        final page = await controller.createPageWithAi(
                          prompt: prompt,
                          generateImages: generateImages,
                        );
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(page);
                        }
                      } catch (e) {
                        if (dialogContext.mounted) {
                          setState(() {
                            loading = false;
                            error = e.toString();
                          });
                        }
                      }
                    },
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(l10n.t('app.create')),
            ),
          ],
        );
      },
    ),
  );
}

/// Feature 3: Creates or bulk-imports one or more Collections & Items using Gemini AI.
Future<List<CollectionV2>?> showAiCollectionDialog(
  BuildContext context,
  StudioController controller, {
  String initialMode = 'create',
}) async {
  final l10n = context.l10n;
  final promptCtrl = TextEditingController();
  final rawCtrl = TextEditingController();
  String mode = initialMode;
  bool generateImages = false;
  bool loading = false;
  String? error;

  return showDialog<List<CollectionV2>?>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final scheme = Theme.of(context).colorScheme;
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: scheme.primary),
              const SizedBox(width: StudioSpacing.sm),
              Expanded(child: Text(l10n.t('ai.collectionDialogTitle'))),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment<String>(
                        value: 'create',
                        label: Text(l10n.t('ai.collectionModeCreate')),
                      ),
                      ButtonSegment<String>(
                        value: 'import',
                        label: Text(l10n.t('ai.collectionModeImport')),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: loading
                        ? null
                        : (sel) => setState(() => mode = sel.first),
                  ),
                  const SizedBox(height: StudioSpacing.lg),
                  TextField(
                    key: const ValueKey('ai_collection_prompt_input'),
                    controller: promptCtrl,
                    enabled: !loading,
                    maxLines: mode == 'create' ? 4 : 2,
                    decoration: InputDecoration(
                      hintText: l10n.t('ai.collectionPromptHint'),
                    ),
                  ),
                  if (mode == 'import') ...[
                    const SizedBox(height: StudioSpacing.md),
                    TextField(
                      key: const ValueKey('ai_collection_raw_input'),
                      controller: rawCtrl,
                      enabled: !loading,
                      maxLines: 7,
                      decoration: InputDecoration(
                        hintText: l10n.t('ai.collectionImportHint'),
                      ),
                    ),
                  ],
                  const SizedBox(height: StudioSpacing.sm),
                  CheckboxListTile(
                    value: generateImages,
                    onChanged: loading
                        ? null
                        : (v) => setState(() => generateImages = v ?? false),
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l10n.t('ai.collectionGenerateImages'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  if (loading) ...[
                    const SizedBox(height: StudioSpacing.md),
                    Row(
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: StudioSpacing.md),
                        Expanded(child: Text(l10n.t('ai.collectionGenerating'))),
                      ],
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: StudioSpacing.md),
                    Text(
                      error!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.error,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: loading ? null : () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.t('app.cancel')),
            ),
            FilledButton.icon(
              key: const ValueKey('ai_collection_submit_btn'),
              onPressed: loading
                  ? null
                  : () async {
                      final prompt = promptCtrl.text.trim();
                      final rawInput = rawCtrl.text.trim();
                      if (prompt.isEmpty && rawInput.isEmpty) return;
                      setState(() {
                        loading = true;
                        error = null;
                      });
                      try {
                        final created =
                            await controller.createOrImportCollectionsWithAi(
                          mode: mode,
                          prompt: prompt,
                          rawInput: rawInput,
                          generateImages: generateImages,
                        );
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(created);
                        }
                      } catch (e) {
                        if (dialogContext.mounted) {
                          setState(() {
                            loading = false;
                            error = e.toString();
                          });
                        }
                      }
                    },
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(l10n.t('app.create')),
            ),
          ],
        );
      },
    ),
  );
}
