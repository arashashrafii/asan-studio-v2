import 'package:flutter/material.dart';
import '../core/theme/studio_theme.dart';
import '../models/content_v2.dart';
import '../state/studio_controller.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/offline_media_image.dart';
import '../widgets/studio_ui.dart';
import '../widgets/paged_local_list.dart';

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
    final data = controller.content;
    final collection = controller.findCollection(collectionId);
    if (data == null || collection == null) {
      return const StudioEmptyState(
        icon: Icons.collections_bookmark_outlined,
        title: 'مجموعه مورد نظر پیدا نشد',
        description: 'ممکن است این مجموعه حذف شده باشد.',
      );
    }

    final theme = Theme.of(context);
    final items =
        data.items.where((i) => i.collectionId == collection.id).toList();
    final isGallery = collection.kind == 'gallery';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: collection.name,
          subtitle: '/${collection.routeBase}/  ·  ${items.length} مورد',
          titleTrailing: StudioStatusBadge(
            label: isGallery ? 'گالری' : 'محتوایی',
            tone: isGallery ? StudioTone.secondary : StudioTone.primary,
            dense: true,
          ),
        ),
        if (items.isEmpty)
          StudioEmptyState(
            icon: isGallery
                ? Icons.photo_library_outlined
                : Icons.article_outlined,
            title: 'موردی در «${collection.name}» ثبت نشده است',
            description:
                'اولین ${isGallery ? 'تصویر' : 'مورد'} این مجموعه را ایجاد و محتوای آن را تکمیل کنید.',
            action: FilledButton.icon(
              onPressed: () {
                final created = controller.createItem(collection.id);
                controller.goTo('item:${created.id}');
              },
              icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
              label: const Text('افزودن'),
            ),
          )
        else
          PagedLocalList(items: items, itemBuilder: (ctx, item) => Column(children: [
            Builder(builder: (ctx) {
              final thumb = itemThumbnail(collection, item);
              final excerpt = collectionItemDescription(collection, item);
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
                          child: Text('/${collection.routeBase}/${item.slug}/'),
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
                        label: item.published ? 'منتشرشده' : 'پیش‌نویس',
                        tone: item.published
                            ? StudioTone.success
                            : StudioTone.neutral,
                        dense: true,
                      ),
                      const SizedBox(width: StudioSpacing.xs),
                      IconButton(
                        tooltip: 'ویرایش',
                        icon: const Icon(
                          Icons.edit_outlined,
                          size: StudioIconSize.md,
                        ),
                        onPressed: () => controller.goTo('item:${item.id}'),
                      ),
                      IconButton(
                        tooltip: 'حذف',
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: StudioIconSize.md,
                          color: theme.colorScheme.error,
                        ),
                        onPressed: () async {
                          final confirmed = await showConfirmDialog(
                            context,
                            title: 'حذف مورد',
                            message:
                                'آیا از حذف «$displayTitle» مطمئن هستید؟',
                            confirmLabel: 'حذف',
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
            }),
            const SizedBox(height: StudioSpacing.sm),
          ])),
      ],
    );
  }
}
