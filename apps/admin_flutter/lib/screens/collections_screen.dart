import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';
import '../widgets/ai_workflow_dialogs.dart';
import '../widgets/paged_local_list.dart';
import '../widgets/studio_ui.dart';

class CollectionsScreen extends StatelessWidget {
  final StudioController controller;

  const CollectionsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: l10n.t('collections.title'),
          subtitle: l10n.tf('collections.countSubtitle', {
            'count': '${data.collections.length}',
          }),
          actions: [
            FilledButton.tonalIcon(
              key: const ValueKey('collections_ai_btn'),
              onPressed: controller.busy
                  ? null
                  : () async {
                      final created = await showAiCollectionDialog(
                        context,
                        controller,
                      );
                      if (created != null && created.isNotEmpty) {
                        controller.goTo('collection:${created.first.id}');
                      }
                    },
              icon: const Icon(
                Icons.auto_awesome_rounded,
                size: StudioIconSize.md,
              ),
              label: Text(l10n.t('collections.aiCreateOrImport')),
            ),
          ],
        ),
        if (data.collections.isEmpty)
          StudioEmptyState(
            icon: Icons.collections_bookmark_outlined,
            title: l10n.t('collections.emptyTitle'),
            description: l10n.t('collections.empty'),
            action: Wrap(
              spacing: StudioSpacing.sm,
              runSpacing: StudioSpacing.sm,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: controller.busy
                      ? null
                      : () async {
                          final created = await showAiCollectionDialog(
                            context,
                            controller,
                          );
                          if (created != null && created.isNotEmpty) {
                            controller.goTo('collection:${created.first.id}');
                          }
                        },
                  icon: const Icon(
                    Icons.auto_awesome_rounded,
                    size: StudioIconSize.md,
                  ),
                  label: Text(l10n.t('collections.aiCreateOrImport')),
                ),
                FilledButton.icon(
                  onPressed: () => controller.goTo('collection:new'),
                  icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
                  label: Text(l10n.t('app.add')),
                ),
              ],
            ),
          )
        else
          PagedLocalList(
            items: data.collections,
            itemBuilder: (context, collection) => Column(
              children: [
                Builder(
                  builder: (context) {
                    final count = data.items
                        .where((i) => i.collectionId == collection.id)
                        .length;
                    final isGallery = collection.kind == 'gallery';
                    return Card(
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
                            color: isGallery
                                ? theme.colorScheme.secondaryContainer
                                : theme.colorScheme.primaryContainer,
                            borderRadius: StudioRadius.small,
                          ),
                          child: Icon(
                            isGallery
                                ? Icons.photo_library_outlined
                                : Icons.library_books_outlined,
                            size: StudioIconSize.lg - 2,
                            color: isGallery
                                ? theme.colorScheme.secondary
                                : theme.colorScheme.primary,
                          ),
                        ),
                        title: Text(collection.name),
                        subtitle: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              '/${collection.slug}/  ·  ${l10n.tf('collections.itemsCount', {'count': '$count'})}',
                            ),
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            StudioStatusBadge(
                              label: isGallery
                                  ? l10n.t('collections.kindGallery')
                                  : l10n.t('collections.kindContent'),
                              tone: isGallery
                                  ? StudioTone.secondary
                                  : StudioTone.primary,
                              dense: true,
                            ),
                            const SizedBox(width: StudioSpacing.xs),
                            IconButton(
                              tooltip: l10n.t('nav.editCollectionTooltip'),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: StudioIconSize.md,
                              ),
                              onPressed: () => controller
                                  .goTo('collection-settings:${collection.id}'),
                            ),
                            IconButton(
                              tooltip: l10n.t('collections.openItems'),
                              icon: Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: StudioIconSize.xs,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              onPressed: () =>
                                  controller.goTo('collection:${collection.id}'),
                            ),
                          ],
                        ),
                        onTap: () =>
                            controller.goTo('collection:${collection.id}'),
                      ),
                    );
                  },
                ),
                const SizedBox(height: StudioSpacing.sm),
              ],
            ),
          ),
      ],
    );
  }
}
