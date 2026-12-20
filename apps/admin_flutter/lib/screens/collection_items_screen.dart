import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../models/content_v2.dart';
import '../state/studio_controller.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/editing_language_picker.dart';
import '../widgets/offline_media_image.dart';
import '../widgets/paged_local_list.dart';
import '../widgets/studio_ui.dart';

class CollectionItemsScreen extends StatelessWidget {
  final StudioController controller;
  final String collectionId;

  const CollectionItemsScreen({
    super.key,
    required this.controller,
    required this.collectionId,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final data = controller.content;
    final collection = controller.findCollection(collectionId);
    if (data == null || collection == null) {
      return StudioEmptyState(
        icon: Icons.collections_bookmark_outlined,
        title: l10n.t('collections.notFound'),
        description: l10n.t('collections.notFoundDesc'),
      );
    }

    final theme = Theme.of(context);
    // Issue #26 P3: the list follows the editing language. The routed
    // collection resolves to its translation group's editing-language
    // variant; items of other languages are not shown. When that
    // variant is missing, a missing-translation action creates it
    // (item translations require it first). Item groups present in
    // other variants but missing in the editing language are listed
    // below the items with their own create-translation actions.
    final editingLang = controller.editingLanguage;
    final targetCollection =
        controller.collectionVariantInEditingLanguage(collection);
    final effectiveCollection = targetCollection ?? collection;
    final items = targetCollection == null
        ? const <CollectionItemV2>[]
        : data.items
              .where(
                (i) =>
                    i.collectionId == targetCollection.id &&
                    controller.resolvedRecordLanguage(i.language) ==
                        editingLang,
              )
              .toList();
    final isGallery = effectiveCollection.kind == 'gallery';

    final missingItemSources = <CollectionItemV2>[];
    if (targetCollection != null) {
      final targetGroups =
          items.map((i) => i.resolvedTranslationGroupId).toSet();
      final byGroup = <String, List<CollectionItemV2>>{};
      for (final item in data.items) {
        final parent = controller.findCollection(item.collectionId);
        if (parent == null ||
            parent.resolvedTranslationGroupId !=
                collection.resolvedTranslationGroupId) {
          continue;
        }
        if (controller.resolvedRecordLanguage(item.language) == editingLang) {
          continue;
        }
        byGroup
            .putIfAbsent(item.resolvedTranslationGroupId, () => [])
            .add(item);
      }
      for (final entry in byGroup.entries) {
        if (targetGroups.contains(entry.key)) continue;
        final variants = entry.value;
        CollectionItemV2? source;
        for (final variant in variants) {
          if (variant.collectionId == collection.id) {
            source = variant;
            break;
          }
        }
        source ??= variants.firstWhere(
          (v) => controller.resolvedRecordLanguage(v.language) ==
              data.defaultLanguage,
          orElse: () => variants.first,
        );
        missingItemSources.add(source);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: effectiveCollection.name,
          subtitle:
              '/${effectiveCollection.routeBase}/  ·  ${l10n.tf('collections.itemsCount', {'count': '${items.length}'})}',
          titleTrailing: StudioStatusBadge(
            label: isGallery
                ? l10n.t('collections.kindGallery')
                : l10n.t('collections.kindContent'),
            tone: isGallery ? StudioTone.secondary : StudioTone.primary,
            dense: true,
          ),
        ),
        EditingLanguagePicker(controller: controller),
        if (data.enabledLanguages.length > 1)
          const SizedBox(height: StudioSpacing.md),
        if (targetCollection == null)
          StudioEmptyState(
            icon: Icons.translate_rounded,
            title: l10n.tf('contentLang.missingBadge', {
              'language': editingLang,
            }),
            description: l10n.t('collections.emptyItemsDesc'),
            action: TextButton.icon(
              key: ValueKey(
                'create_collection_translation_${collection.resolvedTranslationGroupId}',
              ),
              onPressed: controller.busy
                  ? null
                  : () {
                      final created = controller.createCollectionTranslation(
                        collection.id,
                      );
                      if (created != null) {
                        controller.goTo('collection:${created.id}');
                      }
                    },
              icon: const Icon(
                Icons.translate_rounded,
                size: StudioIconSize.md,
              ),
              label: Text(l10n.t('contentLang.createTranslation')),
            ),
          )
        else if (items.isEmpty)
          StudioEmptyState(
            icon: isGallery
                ? Icons.photo_library_outlined
                : Icons.article_outlined,
            title: l10n.tf('collections.emptyItemsTitle', {
              'name': effectiveCollection.name,
            }),
            description: l10n.t('collections.emptyItemsDesc'),
            action: FilledButton.icon(
              onPressed: () {
                final created = controller.createItem(targetCollection.id);
                controller.goTo('item:${created.id}');
              },
              icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
              label: Text(l10n.t('app.add')),
            ),
          )
        else
          PagedLocalList(
            items: items,
            itemBuilder: (ctx, item) => Column(
              children: [
                Builder(
                  builder: (ctx) {
                    final thumb = itemThumbnail(targetCollection, item);
                    final excerpt = collectionItemDescription(
                      targetCollection,
                      item,
                    );
                    final displayTitle = (item.title?.isNotEmpty ?? false)
                        ? item.title!
                        : (item.coverImage?.alt.isNotEmpty ?? false)
                        ? item.coverImage!.alt
                        : item.slug;
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: StudioSpacing.lg,
                          vertical: StudioSpacing.sm,
                        ),
                        leading: thumb != null
                            ? OfflineMediaImage(
                                controller: controller,
                                src: thumb.src,
                                width: 56,
                                height: 56,
                                borderRadius: StudioRadius.small,
                              )
                            : Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainerHigh,
                                  borderRadius: StudioRadius.small,
                                ),
                                child: Icon(
                                  isGallery
                                      ? Icons.image_outlined
                                      : Icons.article_outlined,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                        title: Text(displayTitle),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  '/${targetCollection.routeBase}/${item.slug}/',
                                ),
                              ),
                            ),
                            if (excerpt.isNotEmpty)
                              Text(
                                excerpt,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            StudioStatusBadge(
                              label: item.published
                                  ? l10n.t('app.published')
                                  : l10n.t('app.draft'),
                              tone: item.published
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
                              onPressed: () => controller.goTo('item:${item.id}'),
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
                                  title: l10n.t('itemEditor.deleteItem'),
                                  message: l10n.tf('itemEditor.deleteConfirm', {
                                    'name': displayTitle,
                                  }),
                                  confirmLabel: l10n.t('app.delete'),
                                  destructive: true,
                                );
                                if (confirmed) {
                                  controller.deleteItem(item.id);
                                }
                              },
                            ),
                          ],
                        ),
                        onTap: () => controller.goTo('item:${item.id}'),
                      ),
                    );
                  },
                ),
                const SizedBox(height: StudioSpacing.sm),
              ],
            ),
          ),
        if (targetCollection != null)
          for (final source in missingItemSources) ...[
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
                    color: theme.colorScheme.secondaryContainer,
                    borderRadius: StudioRadius.small,
                  ),
                  child: Icon(
                    Icons.translate_rounded,
                    size: StudioIconSize.lg - 2,
                    color: theme.colorScheme.secondary,
                  ),
                ),
                title: Text(
                  (source.title?.isNotEmpty ?? false)
                      ? source.title!
                      : source.slug,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          '/${targetCollection.routeBase}/${source.slug}/',
                        ),
                      ),
                    ),
                    const SizedBox(height: StudioSpacing.xs),
                    Wrap(
                      spacing: StudioSpacing.sm,
                      runSpacing: StudioSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        MissingTranslationBadge(languageTag: editingLang),
                        TextButton.icon(
                          key: ValueKey(
                            'create_item_translation_${source.resolvedTranslationGroupId}',
                          ),
                          onPressed: controller.busy
                              ? null
                              : () {
                                  final created = controller
                                      .createItemTranslation(source.id);
                                  if (created != null) {
                                    controller.goTo('item:${created.id}');
                                  }
                                },
                          icon: const Icon(
                            Icons.translate_rounded,
                            size: StudioIconSize.md,
                          ),
                          label: Text(l10n.t('contentLang.createTranslation')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: StudioSpacing.sm),
          ],
      ],
    );
  }
}
