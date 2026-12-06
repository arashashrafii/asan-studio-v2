import 'package:flutter/material.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';
import '../widgets/studio_ui.dart';
import '../widgets/paged_local_list.dart';

class CollectionsScreen extends StatelessWidget {
  final StudioController controller;

  const CollectionsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: 'مجموعه‌ها',
          subtitle: '${data.collections.length} مجموعه تعریف‌شده در سایت',
        ),
        if (data.collections.isEmpty)
          StudioEmptyState(
            icon: Icons.collections_bookmark_outlined,
            title: 'هنوز مجموعه‌ای ساخته نشده است',
            description:
                'برای مدیریت مقالات، نمونه‌کارها یا گالری تصاویر، اولین مجموعهٔ خود را بسازید.',
            action: FilledButton.icon(
              onPressed: () => controller.goTo('collection:new'),
              icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
              label: const Text('افزودن'),
            ),
          )
        else
          PagedLocalList(items: data.collections, itemBuilder: (context, collection) => Column(children: [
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
                        child: Text('/${collection.slug}/  ·  $count مورد'),
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StudioStatusBadge(
                          label: isGallery ? 'گالری' : 'محتوایی',
                          tone: isGallery
                              ? StudioTone.secondary
                              : StudioTone.primary,
                          dense: true,
                        ),
                        const SizedBox(width: StudioSpacing.xs),
                        IconButton(
                          tooltip: 'ویرایش تنظیمات و برچسب‌ها',
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: StudioIconSize.md,
                          ),
                          onPressed: () => controller
                              .goTo('collection-settings:${collection.id}'),
                        ),
                        IconButton(
                          tooltip: 'مشاهده موارد',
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
                    onTap: () => controller.goTo('collection:${collection.id}'),
                  ),
                );
              },
            ),
            const SizedBox(height: StudioSpacing.sm),
          ])),
      ],
    );
  }
}
