import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../models/content_v2.dart';
import '../models/theme_config.dart';
import '../state/studio_controller.dart';

/// Feature 1: Creates an Asan Studio Theme Contract v1 Hugo theme using Gemini AI.
Future<InstalledTheme?> showAiThemeGeneratorDialog(
  BuildContext context,
  StudioController controller, {
  bool applyImmediately = true,
}) async {
  final l10n = context.l10n;
  final promptCtrl = TextEditingController();
  String? error;
  bool loading = false;

  return showDialog<InstalledTheme?>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final scheme = Theme.of(context).colorScheme;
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
