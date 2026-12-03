import 'package:flutter/material.dart';
import '../core/theme/studio_theme.dart';
import '../models/content_v2.dart';
import '../state/studio_controller.dart';
import 'offline_media_image.dart';

/// Interactive in-app site preview with clickable page navigation and item detail view.
class SitePreviewView extends StatefulWidget {
  final StudioController controller;

  const SitePreviewView({super.key, required this.controller});

  @override
  State<SitePreviewView> createState() => _SitePreviewViewState();
}

class _SitePreviewViewState extends State<SitePreviewView> {
  String? _selectedPageId; // null => show all published pages or home first
  (CollectionV2, CollectionItemV2)? _selectedItem;

  @override
  Widget build(BuildContext context) {
    final data = widget.controller.content;
    if (data == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final publishedPages = data.pages.where((p) => p.published).toList();
    final activePage = _selectedPageId == null
        ? null
        : _firstOrNull(publishedPages.where((p) => p.id == _selectedPageId));
    final visiblePages =
        activePage != null ? [activePage] : publishedPages;
    final isRtl = data.site.direction == 'rtl';

    return Theme(
      data: StudioTheme.light(),
      child: Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF5F2EB),
            borderRadius: StudioRadius.large,
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          padding: const EdgeInsets.all(StudioSpacing.xl),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Site Header & Interactive Page Menu
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.site.name,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF232724),
                      ),
                    ),
                    if (data.site.tagline.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        data.site.tagline,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF5D615D),
                        ),
                      ),
                    ],
                  ],
                ),
                if (publishedPages.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('همه صفحه‌ها'),
                        selected: activePage == null && _selectedItem == null,
                        onSelected: (_) {
                          setState(() {
                            _selectedPageId = null;
                            _selectedItem = null;
                          });
                        },
                      ),
                      for (final page in publishedPages)
                        ChoiceChip(
                          label: Text(page.title),
                          selected: activePage?.id == page.id &&
                              _selectedItem == null,
                          onSelected: (_) {
                            setState(() {
                              _selectedPageId = page.id;
                              _selectedItem = null;
                            });
                          },
                        ),
                    ],
                  ),
              ],
            ),
            const Divider(height: 28),

            // Body: either selected item detail or selected page(s)
            if (_selectedItem != null)
              _buildItemDetail(
                context,
                _selectedItem!.$1,
                _selectedItem!.$2,
              )
            else if (publishedPages.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  'هنوز صفحهٔ منتشرشده‌ای وجود ندارد. از بخش صفحه‌ها، یک صفحه بسازید و آن را منتشر کنید.',
                ),
              )
            else
              for (var i = 0; i < visiblePages.length; i++) ...[
                if (i > 0) const Divider(height: 36),
                Text(
                  visiblePages[i].title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: const Color(0xFF9B4937),
                  ),
                ),
                if (visiblePages[i].description.source == 'manual' &&
                    (visiblePages[i].description.value?.isNotEmpty ??
                        false)) ...[
                  const SizedBox(height: 6),
                  Text(
                    visiblePages[i].description.value!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF5D615D),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                for (final block in visiblePages[i].blocks) ...[
                  _PreviewBlockWidget(
                    controller: widget.controller,
                    data: data,
                    block: block,
                    onSelectItem: (col, item) {
                      setState(() {
                        _selectedItem = (col, item);
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              ],
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildItemDetail(
    BuildContext context,
    CollectionV2 collection,
    CollectionItemV2 item,
  ) {
    final theme = Theme.of(context);
    final thumb = itemThumbnail(collection, item);
    final desc = collectionItemDescription(collection, item);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => setState(() => _selectedItem = null),
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: Text('بازگشت از «${item.title ?? collection.name}»'),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          collection.name,
          style: theme.textTheme.labelMedium?.copyWith(
            color: const Color(0xFF9B4937),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          item.title ?? 'بدون عنوان',
          style: theme.textTheme.headlineSmall,
        ),
        if (thumb != null) ...[
          const SizedBox(height: 14),
          OfflineMediaImage(
            controller: widget.controller,
            src: thumb.src,
            height: 280,
            fit: BoxFit.contain,
            borderRadius: BorderRadius.circular(10),
          ),
        ],
        if (desc.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(desc, style: theme.textTheme.bodyLarge),
        ],
        const SizedBox(height: 12),
        for (final field in collection.fields) ...[
          if (field.type == 'text' &&
              field.format == 'rich' &&
              item.values[field.id] is Map<String, dynamic>) ...[
            _RichDocPreview(
              controller: widget.controller,
              doc: RichTextDocumentV2.fromJson(
                item.values[field.id] as Map<String, dynamic>,
              ),
            ),
            const SizedBox(height: 10),
          ] else if (field.type == 'gallery' &&
              item.values[field.id] is List) ...[
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final rawImg in (item.values[field.id] as List)
                    .whereType<Map<String, dynamic>>())
                  OfflineMediaImage(
                    controller: widget.controller,
                    src: MediaRef.fromJson(rawImg).src,
                    width: 220,
                    height: 160,
                    borderRadius: BorderRadius.circular(8),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}

class _PreviewBlockWidget extends StatelessWidget {
  final StudioController controller;
  final ContentV2 data;
  final PageBlockV2 block;
  final void Function(CollectionV2 collection, CollectionItemV2 item)
      onSelectItem;

  const _PreviewBlockWidget({
    required this.controller,
    required this.data,
    required this.block,
    required this.onSelectItem,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (block is RichTextPageBlock) {
      return _RichDocPreview(
        controller: controller,
        doc: (block as RichTextPageBlock).document,
      );
    }
    if (block is ImagePageBlock) {
      final media = (block as ImagePageBlock).media;
      if (media == null) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OfflineMediaImage(
            controller: controller,
            src: media.src,
            borderRadius: BorderRadius.circular(10),
          ),
          if (media.title != null && media.title!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(media.title!, style: theme.textTheme.bodySmall),
          ],
        ],
      );
    }
    if (block is GalleryPageBlock) {
      final images = (block as GalleryPageBlock).images;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final img in images)
            SizedBox(
              width: 220,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OfflineMediaImage(
                    controller: controller,
                    src: img.src,
                    width: 220,
                    height: 160,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  if (img.title != null && img.title!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(img.title!, style: theme.textTheme.bodySmall),
                    ),
                ],
              ),
            ),
        ],
      );
    }
    if (block is CollectionViewPageBlock) {
      final view = block as CollectionViewPageBlock;
      final collection = _firstOrNull(
        data.collections.where((c) => c.id == view.collectionId),
      );
      if (collection == null) return const SizedBox.shrink();
      final items = data.items
          .where((i) =>
              i.collectionId == collection.id &&
              i.published &&
              (view.itemId == null ||
                  view.itemId!.isEmpty ||
                  i.id == view.itemId))
          .take(view.limit)
          .toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(collection.name, style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final item in items)
                SizedBox(
                  width: 240,
                  child: Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onSelectItem(collection, item),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (itemThumbnail(collection, item) != null)
                              OfflineMediaImage(
                                controller: controller,
                                src: itemThumbnail(collection, item)!.src,
                                width: 220,
                                height: 140,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            const SizedBox(height: 8),
                            Text(
                              item.title ?? 'بدون عنوان',
                              style: theme.textTheme.titleSmall,
                            ),
                            if (collectionItemDescription(collection, item)
                                .isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                collectionItemDescription(collection, item),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}

class _RichDocPreview extends StatelessWidget {
  final StudioController controller;
  final RichTextDocumentV2 doc;

  const _RichDocPreview({required this.controller, required this.doc});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final block in doc.blocks) ...[
          if (block is RichGalleryBlock)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final img in block.images)
                  OfflineMediaImage(
                    controller: controller,
                    src: img.src,
                    width: 180,
                    height: 130,
                    borderRadius: BorderRadius.circular(8),
                  ),
              ],
            )
          else if (block is RichFormattedBlock) ...[
            Text.rich(
              TextSpan(
                children: [
                  for (final node in block.children)
                    if (node is RichTextNode)
                      TextSpan(
                        text: node.text,
                        style: TextStyle(
                          fontWeight:
                              node.isBold ? FontWeight.bold : FontWeight.normal,
                          fontStyle: node.isItalic
                              ? FontStyle.italic
                              : FontStyle.normal,
                          fontSize: block.type == 'heading'
                              ? (block.level == 2
                                  ? 20
                                  : block.level == 3
                                      ? 18
                                      : 16)
                              : (node.size == 'large'
                                  ? 17
                                  : node.size == 'small'
                                      ? 13
                                      : 15),
                        ),
                      )
                    else if (node is RichImageNode)
                      WidgetSpan(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: OfflineMediaImage(
                            controller: controller,
                            src: node.media.src,
                            width: 280,
                            height: 180,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                ],
              ),
              textAlign: block.align == 'center'
                  ? TextAlign.center
                  : block.align == 'end'
                      ? TextAlign.end
                      : TextAlign.start,
              style: block.type == 'heading'
                  ? theme.textTheme.titleMedium
                  : theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

T? _firstOrNull<T>(Iterable<T> items) => items.isEmpty ? null : items.first;
