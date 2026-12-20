import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../models/content_v2.dart';
import '../state/studio_controller.dart';
import '../widgets/ai_field_chat_sheet.dart';
import '../widgets/ai_workflow_dialogs.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/editing_language_picker.dart';
import '../widgets/help_dialog.dart';
import '../widgets/paged_local_list.dart';
import '../widgets/studio_ui.dart';

class PagesScreen extends StatelessWidget {
  final StudioController controller;

  const PagesScreen({super.key, required this.controller});

  static Future<void> showCreatePageDialog(
    BuildContext context,
    StudioController controller,
  ) async {
    final titleCtrl = TextEditingController();
    var title = '';
    var slug = '';
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final l10n = ctx.l10n;
          final canCreate = title.trim().isNotEmpty;
          return AlertDialog(
            title: Text(l10n.t('pages.createDialogTitle')),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: titleCtrl,
                          autofocus: true,
                          onChanged: (value) => setDialogState(() => title = value),
                          decoration: InputDecoration(
                            labelText: l10n.t('pages.titleLabel'),
                          ),
                        ),
                      ),
                      const SizedBox(width: StudioSpacing.xs),
                      AiFieldButton(
                        controller: controller,
                        fieldLabel: l10n.t('pages.titleLabel'),
                        fieldKind: 'text',
                        initialValue: title,
                        onApplyText: (txt) {
                          titleCtrl.text = txt.trim();
                          setDialogState(() => title = txt.trim());
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: StudioSpacing.md),
                  TextField(
                    textDirection: TextDirection.ltr,
                    onChanged: (value) => slug = value,
                    decoration: InputDecoration(
                      labelText: l10n.t('pages.slugLabel'),
                      hintText: 'about-us',
                      suffixIcon: HelpButton(
                        title: l10n.t('pages.slugHelpTitle'),
                        description: l10n.t('pages.slugHelpDesc'),
                        controller: controller,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton.icon(
                onPressed: () => Navigator.of(ctx).pop(false),
                icon: const Icon(Icons.close_rounded, size: StudioIconSize.md),
                label: Text(l10n.t('app.cancel')),
              ),
              FilledButton.icon(
                onPressed: canCreate ? () => Navigator.of(ctx).pop(true) : null,
                icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
                label: Text(l10n.t('app.add')),
              ),
            ],
          );
        },
      ),
    );
    if (created == true && title.trim().isNotEmpty) {
      final page = controller.createPage(title: title, slug: slug);
      controller.goTo('page:${page.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    // Issue #26 P3: one row per translation group — the editing-language
    // variant when present, otherwise a representative variant flagged
    // with a missing-translation badge and a create-translation action.
    final editingLang = controller.editingLanguage;
    final groups = <String, List<PageV2>>{};
    for (final page in data.pages) {
      groups.putIfAbsent(page.resolvedTranslationGroupId, () => []).add(page);
    }
    PageV2 representative(List<PageV2> variants) {
      for (final variant in variants) {
        if (controller.resolvedRecordLanguage(variant.language) ==
            editingLang) {
          return variant;
        }
      }
      for (final variant in variants) {
        if (controller.resolvedRecordLanguage(variant.language) ==
            data.defaultLanguage) {
          return variant;
        }
      }
      return variants.first;
    }

    final visiblePages = groups.values.map(representative).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: l10n.t('pages.title'),
          subtitle: l10n.tf('pages.countSubtitle', {
            'count': '${visiblePages.length}',
          }),
          actions: [
            FilledButton.tonalIcon(
              key: const ValueKey('pages_ai_create_btn'),
              onPressed: controller.busy
                  ? null
                  : () async {
                      final created = await showAiPageDialog(
                        context,
                        controller,
                      );
                      if (created != null) {
                        controller.goTo('page:${created.id}');
                      }
                    },
              icon: const Icon(
                Icons.auto_awesome_rounded,
                size: StudioIconSize.md,
              ),
              label: Text(l10n.t('pages.aiCreatePage')),
            ),
          ],
        ),
        EditingLanguagePicker(controller: controller),
        if (data.enabledLanguages.length > 1)
          const SizedBox(height: StudioSpacing.md),
        if (data.pages.isEmpty)
          StudioEmptyState(
            icon: Icons.article_outlined,
            title: l10n.t('pages.emptyTitle'),
            description: l10n.t('pages.empty'),
            action: Wrap(
              spacing: StudioSpacing.sm,
              runSpacing: StudioSpacing.sm,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: controller.busy
                      ? null
                      : () async {
                          final created = await showAiPageDialog(
                            context,
                            controller,
                          );
                          if (created != null) {
                            controller.goTo('page:${created.id}');
                          }
                        },
                  icon: const Icon(
                    Icons.auto_awesome_rounded,
                    size: StudioIconSize.md,
                  ),
                  label: Text(l10n.t('pages.aiCreatePage')),
                ),
                FilledButton.icon(
                  onPressed: () => showCreatePageDialog(context, controller),
                  icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
                  label: Text(l10n.t('app.add')),
                ),
              ],
            ),
          )
        else
          PagedLocalList(
            items: visiblePages,
            itemBuilder: (context, page) {
              final missing =
                  controller.pageVariantInEditingLanguage(page) == null;
              return Column(
              children: [
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: StudioSpacing.lg,
                      vertical: StudioSpacing.sm,
                    ),
                    leading: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: StudioRadius.small,
                      ),
                      child: Icon(
                        Icons.article_outlined,
                        size: StudioIconSize.lg - 2,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    title: Text(page.title),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              '/${page.slug}/  ·  ${l10n.tf('pages.blocksCount', {'count': '${page.blocks.length}'})}',
                            ),
                          ),
                        ),
                        if (missing) ...[
                          const SizedBox(height: StudioSpacing.xs),
                          Wrap(
                            spacing: StudioSpacing.sm,
                            runSpacing: StudioSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              MissingTranslationBadge(
                                languageTag: editingLang,
                              ),
                              TextButton.icon(
                                key: ValueKey(
                                  'create_page_translation_${page.resolvedTranslationGroupId}',
                                ),
                                onPressed: controller.busy
                                    ? null
                                    : () {
                                        final created = controller
                                            .createPageTranslation(page.id);
                                        if (created != null) {
                                          controller.goTo(
                                            'page:${created.id}',
                                          );
                                        }
                                      },
                                icon: const Icon(
                                  Icons.translate_rounded,
                                  size: StudioIconSize.md,
                                ),
                                label: Text(
                                  l10n.t('contentLang.createTranslation'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StudioStatusBadge(
                          label: page.published
                              ? l10n.t('app.published')
                              : l10n.t('app.draft'),
                          tone: page.published
                              ? StudioTone.success
                              : StudioTone.neutral,
                          dense: true,
                        ),
                        const SizedBox(width: StudioSpacing.xs),
                        IconButton(
                          tooltip: l10n.t('app.edit'),
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: StudioIconSize.md,
                          ),
                          onPressed: () => controller.goTo('page:${page.id}'),
                        ),
                        IconButton(
                          tooltip: l10n.t('app.delete'),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: StudioIconSize.md,
                            color: theme.colorScheme.error,
                          ),
                          onPressed: () async {
                            final confirmed = await showConfirmDialog(
                              context,
                              title: l10n.t('pages.deleteTitle'),
                              message: l10n.tf('pages.deleteConfirm', {
                                'title': page.title,
                              }),
                              confirmLabel: l10n.t('app.delete'),
                              destructive: true,
                            );
                            if (confirmed) {
                              controller.deletePage(page.id);
                            }
                          },
                        ),
                      ],
                    ),
                    onTap: () => controller.goTo('page:${page.id}'),
                  ),
                ),
                const SizedBox(height: StudioSpacing.sm),
              ],
              );
            },
          ),
      ],
    );
  }
}
