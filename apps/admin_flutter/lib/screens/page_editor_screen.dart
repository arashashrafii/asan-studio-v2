import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/theme/studio_theme.dart';
import '../models/content_v2.dart';
import '../state/studio_controller.dart';
import '../widgets/help_dialog.dart';
import '../widgets/media_gallery_editor.dart';
import '../widgets/offline_media_image.dart';
import '../widgets/rich_document_editor.dart';
import '../widgets/studio_ui.dart';

class PageEditorScreen extends StatefulWidget {
  final StudioController controller;
  final String pageId;

  const PageEditorScreen({
    super.key,
    required this.controller,
    required this.pageId,
  });

  static void addBlockToPage(
    StudioController controller,
    PageV2 page,
    String type,
  ) {
    final collections = controller.content?.collections ?? const [];
    late PageBlockV2 created;
    switch (type) {
      case 'gallery':
        created = GalleryPageBlock(placementId: newUuid());
        break;
      case 'image':
        created = ImagePageBlock(placementId: newUuid());
        break;
      case 'collectionView':
        created = CollectionViewPageBlock(
          placementId: newUuid(),
          collectionId: collections.isNotEmpty ? collections.first.id : '',
        );
        break;
      case 'richText':
      default:
        created = RichTextPageBlock(
          placementId: newUuid(),
          document: RichTextDocumentV2.empty(),
        );
    }
    controller.updatePage(page.copyWith(blocks: [...page.blocks, created]));
  }

  static Future<void> showAddBlockDialog(
    BuildContext context,
    StudioController controller,
    PageV2 page,
  ) async {
    final hasCollections = (controller.content?.collections ?? const []).isNotEmpty;
    final picked = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          Icons.add_box_outlined,
          color: Theme.of(ctx).colorScheme.primary,
          size: StudioIconSize.xl,
        ),
        title: const Text('افزودن بلوک محتوا'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: const Icon(Icons.notes_rounded),
                title: const Text('متن و پاراگراف (Rich Text)'),
                onTap: () => Navigator.of(ctx).pop('richText'),
              ),
              ListTile(
                leading: const Icon(Icons.image_outlined),
                title: const Text('تک‌تصویر'),
                onTap: () => Navigator.of(ctx).pop('image'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('گالری تصاویر'),
                onTap: () => Navigator.of(ctx).pop('gallery'),
              ),
              if (hasCollections)
                ListTile(
                  leading: const Icon(Icons.view_module_outlined),
                  title: const Text('نمایش مجموعه یا مورد'),
                  onTap: () => Navigator.of(ctx).pop('collectionView'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(ctx).pop(),
            icon: const Icon(Icons.close_rounded, size: StudioIconSize.md),
            label: const Text('انصراف'),
          ),
        ],
      ),
    );
    if (picked != null) {
      addBlockToPage(controller, page, picked);
    }
  }

  @override
  State<PageEditorScreen> createState() => _PageEditorScreenState();
}

class _PageEditorScreenState extends State<PageEditorScreen> {
  final _picker = ImagePicker();

  void _updateBlock(PageV2 page, int index, PageBlockV2 next) {
    final blocks = [...page.blocks];
    blocks[index] = next;
    widget.controller.updatePage(page.copyWith(blocks: blocks));
  }

  void _moveBlock(PageV2 page, int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= page.blocks.length) return;
    final blocks = [...page.blocks];
    final item = blocks.removeAt(index);
    blocks.insert(target, item);
    widget.controller.updatePage(page.copyWith(blocks: blocks));
  }

  void _removeBlock(PageV2 page, int index) {
    final blocks = [...page.blocks]..removeAt(index);
    widget.controller.updatePage(page.copyWith(blocks: blocks));
  }

  void _addBlock(PageV2 page, String type) {
    PageEditorScreen.addBlockToPage(widget.controller, page, type);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.controller.content;
    final page = widget.controller.findPage(widget.pageId);
    if (data == null || page == null) {
      return const StudioEmptyState(
        icon: Icons.find_in_page_outlined,
        title: 'صفحه مورد نظر پیدا نشد',
        description: 'ممکن است این صفحه حذف شده یا نشانی آن تغییر کرده باشد.',
      );
    }

    final theme = Theme.of(context);
    final pageIndex = data.pages.indexWhere((p) => p.id == page.id);
    final titleError = widget.controller.fieldErrors['pages.$pageIndex.title'];
    final slugError = widget.controller.fieldErrors['pages.$pageIndex.slug'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: page.title.trim().isEmpty ? 'ویرایش صفحه' : page.title,
          subtitle: '/${page.slug}/  ·  ${page.blocks.length} بلوک محتوا',
          titleTrailing: StudioStatusBadge(
            label: page.published ? 'منتشرشده' : 'پیش‌نویس',
            tone: page.published ? StudioTone.success : StudioTone.neutral,
            dense: true,
          ),
        ),
        StudioSectionCard(
          title: 'مشخصات و محتوای صفحه',
          subtitle: 'عنوان و وضعیت انتشار صفحه؛ تنظیمات نشانی و سئو در بخش کشویی',
          icon: Icons.tune_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: ValueKey('page_title_${page.id}'),
                initialValue: page.title,
                decoration: InputDecoration(
                  labelText: 'عنوان صفحه',
                  errorText: titleError,
                ),
                onChanged: (v) => widget.controller.updatePage(
                  page.copyWith(title: v),
                ),
              ),
              const SizedBox(height: StudioSpacing.sm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('انتشار در سایت'),
                subtitle: const Text(
                  'در صورت خاموش بودن، این صفحه به عنوان پیش‌نویس می‌ماند.',
                ),
                value: page.published,
                onChanged: (v) => widget.controller.updatePage(
                  page.copyWith(published: v),
                ),
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(
                  top: StudioSpacing.sm,
                  bottom: StudioSpacing.xs,
                ),
                shape: const Border(),
                collapsedShape: const Border(),
                initiallyExpanded: slugError != null,
                leading: const Icon(
                  Icons.link_rounded,
                  size: StudioIconSize.md,
                ),
                title: const Text('تنظیمات نشانی و سئو'),
                subtitle: Text(
                  '/${page.slug}/',
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                children: [
                  TextFormField(
                    key: ValueKey('page_slug_${page.id}'),
                    initialValue: page.slug,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'نشانی کوتاه (Slug)',
                      errorText: slugError,
                      suffixIcon: const HelpButton(
                        title: 'نشانی کوتاه صفحه',
                        description:
                            'بخشی از نشانی اینترنتی صفحه است (مثلاً /about/). بهتر است فقط از حروف کوچک انگلیسی، عدد و خط تیره استفاده کنید.',
                      ),
                    ),
                    onChanged: (v) => widget.controller.updatePage(
                      page.copyWith(slug: v.trim()),
                    ),
                  ),
                  const SizedBox(height: StudioSpacing.md),
                  TextFormField(
                    key: ValueKey('page_desc_${page.id}'),
                    initialValue: page.description.value ?? '',
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'توضیح متا (سئو)',
                      suffixIcon: HelpButton(
                        title: 'توضیح متا',
                        description:
                            'خلاصه‌ای کوتاه برای موتورهای جستجو و اشتراک‌گذاری لینک؛ در صورت خالی ماندن، به‌طور خودکار از متن صفحه ساخته می‌شود.',
                      ),
                    ),
                    onChanged: (v) => widget.controller.updatePage(
                      page.copyWith(
                        description: DescriptionV2(source: 'manual', value: v),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),
        Row(
          children: [
            Text(
              'بلوک‌های محتوا',
              style: theme.textTheme.titleMedium,
            ),
            const Spacer(),
            PopupMenuButton<String>(
              tooltip: 'افزودن بلوک محتوا',
              onSelected: (type) => _addBlock(page, type),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'richText',
                  child: Row(
                    children: [
                      Icon(Icons.notes_rounded, size: StudioIconSize.md),
                      SizedBox(width: StudioSpacing.sm),
                      Text('متن و پاراگراف (Rich Text)'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'image',
                  child: Row(
                    children: [
                      Icon(Icons.image_outlined, size: StudioIconSize.md),
                      SizedBox(width: StudioSpacing.sm),
                      Text('تک‌تصویر'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'gallery',
                  child: Row(
                    children: [
                      Icon(Icons.photo_library_outlined,
                          size: StudioIconSize.md),
                      SizedBox(width: StudioSpacing.sm),
                      Text('گالری تصاویر'),
                    ],
                  ),
                ),
                if (data.collections.isNotEmpty)
                  const PopupMenuItem(
                    value: 'collectionView',
                    child: Row(
                      children: [
                        Icon(Icons.view_module_outlined,
                            size: StudioIconSize.md),
                        SizedBox(width: StudioSpacing.sm),
                        Text('نمایش مجموعه یا مورد'),
                      ],
                    ),
                  ),
              ],
              child: IgnorePointer(
                child: FilledButton.tonalIcon(
                  onPressed: () {},
                  icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
                  label: const Text('افزودن بلوک'),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: StudioSpacing.md),
        if (page.blocks.isEmpty)
          StudioEmptyState(
            icon: Icons.view_agenda_outlined,
            title: 'این صفحه هنوز بلوکی ندارد',
            description: 'از دکمهٔ «افزودن» در نوار پایین یا بالا اولین بخش صفحه را اضافه کنید.',
            action: FilledButton.tonalIcon(
              onPressed: () => PageEditorScreen.showAddBlockDialog(
                context,
                widget.controller,
                page,
              ),
              icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
              label: const Text('افزودن'),
            ),
          )
        else
          for (var i = 0; i < page.blocks.length; i++) ...[
            _buildPageBlockCard(context, data, page, i, page.blocks[i]),
            const SizedBox(height: StudioSpacing.md),
          ],
      ],
    );
  }

  Widget _buildPageBlockCard(
    BuildContext context,
    ContentV2 data,
    PageV2 page,
    int index,
    PageBlockV2 block,
  ) {
    final theme = Theme.of(context);
    final (label, icon) = switch (block) {
      RichTextPageBlock() => ('بلوک متن پیشرفته', Icons.notes_rounded),
      GalleryPageBlock() => ('بلوک گالری تصاویر', Icons.photo_library_outlined),
      ImagePageBlock() => ('بلوک تک‌تصویر', Icons.image_outlined),
      CollectionViewPageBlock() => ('بلوک نمایش مجموعه', Icons.view_module_outlined),
    };

    return StudioSectionCard(
      title: label,
      icon: icon,
      padding: StudioSpacing.compactCardInsets,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'انتقال به بالا',
            icon: const Icon(
              Icons.arrow_upward_rounded,
              size: StudioIconSize.md,
            ),
            onPressed: index > 0 ? () => _moveBlock(page, index, -1) : null,
          ),
          IconButton(
            tooltip: 'انتقال به پایین',
            icon: const Icon(
              Icons.arrow_downward_rounded,
              size: StudioIconSize.md,
            ),
            onPressed: index < page.blocks.length - 1
                ? () => _moveBlock(page, index, 1)
                : null,
          ),
          IconButton(
            tooltip: 'حذف بلوک',
            icon: Icon(
              Icons.delete_outline_rounded,
              size: StudioIconSize.md,
              color: theme.colorScheme.error,
            ),
            onPressed: () => _removeBlock(page, index),
          ),
        ],
      ),
      child: switch (block) {
        RichTextPageBlock() => RichDocumentEditor(
            controller: widget.controller,
            document: block.document,
            onChanged: (doc) =>
                _updateBlock(page, index, block.copyWith(document: doc)),
          ),
        GalleryPageBlock() => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                value: block.layout,
                decoration: const InputDecoration(labelText: 'چیدمان گالری'),
                items: const [
                  DropdownMenuItem(value: 'grid', child: Text('شبکه‌ای (Grid)')),
                  DropdownMenuItem(value: 'list', child: Text('فهرستی (List)')),
                  DropdownMenuItem(
                    value: 'masonry',
                    child: Text('آجری (Masonry)'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    _updateBlock(page, index, block.copyWith(layout: v));
                  }
                },
              ),
              const SizedBox(height: StudioSpacing.md),
              MediaGalleryEditor(
                controller: widget.controller,
                images: block.images,
                onChanged: (imgs) =>
                    _updateBlock(page, index, block.copyWith(images: imgs)),
              ),
            ],
          ),
        ImagePageBlock() => _buildImageBlockEditor(page, index, block),
        CollectionViewPageBlock() =>
          _buildCollectionViewEditor(data, page, index, block),
      },
    );
  }

  Widget _buildImageBlockEditor(
    PageV2 page,
    int index,
    ImagePageBlock block,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (block.media != null) ...[
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = StudioBreakpoints.isMobile(constraints.maxWidth);
              final preview = OfflineMediaImage(
                controller: widget.controller,
                src: block.media!.src,
                width: isNarrow ? double.infinity : 120,
                height: isNarrow ? 160 : 96,
                borderRadius: StudioRadius.small,
              );
              final fields = Column(
                children: [
                  TextFormField(
                    initialValue: block.media!.alt,
                    decoration: const InputDecoration(
                      labelText: 'متن جایگزین (Alt)',
                      isDense: true,
                    ),
                    onChanged: (v) => _updateBlock(
                      page,
                      index,
                      block.copyWith(media: block.media!.copyWith(alt: v)),
                    ),
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  TextFormField(
                    initialValue: block.media!.title ?? '',
                    decoration: const InputDecoration(
                      labelText: 'زیرنویس تصویر',
                      isDense: true,
                    ),
                    onChanged: (v) => _updateBlock(
                      page,
                      index,
                      block.copyWith(
                        media: block.media!.copyWith(
                          title: v,
                          clearTitle: v.isEmpty,
                        ),
                      ),
                    ),
                  ),
                ],
              );

              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    preview,
                    const SizedBox(height: StudioSpacing.md),
                    fields,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  preview,
                  const SizedBox(width: StudioSpacing.md),
                  Expanded(child: fields),
                ],
              );
            },
          ),
          const SizedBox(height: StudioSpacing.md),
        ],
        Wrap(
          spacing: StudioSpacing.md,
          runSpacing: StudioSpacing.md,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                final picked =
                    await _picker.pickImage(source: ImageSource.gallery);
                if (picked == null) return;
                final bytes = await picked.readAsBytes();
                final media = await widget.controller.uploadImage(bytes);
                _updateBlock(page, index, block.copyWith(media: media));
              },
              icon: const Icon(Icons.image_outlined, size: StudioIconSize.md),
              label: Text(block.media == null ? 'انتخاب تصویر' : 'تغییر تصویر'),
            ),
            SizedBox(
              width: 160,
              child: DropdownButtonFormField<String>(
                value: block.align ?? 'center',
                decoration:
                    const InputDecoration(labelText: 'تراز', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'start', child: Text('آغاز')),
                  DropdownMenuItem(value: 'center', child: Text('وسط')),
                  DropdownMenuItem(value: 'end', child: Text('پایان')),
                ],
                onChanged: (v) {
                  if (v != null) {
                    _updateBlock(page, index, block.copyWith(align: v));
                  }
                },
              ),
            ),
            SizedBox(
              width: 160,
              child: DropdownButtonFormField<String>(
                value: block.size ?? 'large',
                decoration:
                    const InputDecoration(labelText: 'اندازه', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'small', child: Text('کوچک')),
                  DropdownMenuItem(value: 'medium', child: Text('متوسط')),
                  DropdownMenuItem(value: 'large', child: Text('بزرگ')),
                ],
                onChanged: (v) {
                  if (v != null) {
                    _updateBlock(page, index, block.copyWith(size: v));
                  }
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCollectionViewEditor(
    ContentV2 data,
    PageV2 page,
    int index,
    CollectionViewPageBlock block,
  ) {
    final collections = data.collections;
    final selectedCollection =
        collections.where((c) => c.id == block.collectionId).firstOrNull;
    final collectionItems = selectedCollection == null
        ? const <CollectionItemV2>[]
        : data.items
            .where((i) => i.collectionId == selectedCollection.id)
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          value: selectedCollection?.id,
          decoration: const InputDecoration(labelText: 'انتخاب مجموعه'),
          items: [
            for (final c in collections)
              DropdownMenuItem(value: c.id, child: Text(c.name)),
          ],
          onChanged: (v) {
            if (v != null) {
              _updateBlock(
                page,
                index,
                block.copyWith(collectionId: v, clearItemId: true),
              );
            }
          },
        ),
        const SizedBox(height: StudioSpacing.md),
        DropdownButtonFormField<String?>(
          value: collectionItems.any((i) => i.id == block.itemId)
              ? block.itemId
              : null,
          decoration: const InputDecoration(
            labelText: 'نمایش کل مجموعه یا یک مورد خاص',
          ),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('نمایش فهرست موارد مجموعه'),
            ),
            for (final item in collectionItems)
              DropdownMenuItem<String?>(
                value: item.id,
                child: Text(item.title ?? item.slug),
              ),
          ],
          onChanged: (v) => _updateBlock(
            page,
            index,
            block.copyWith(itemId: v, clearItemId: v == null),
          ),
        ),
        if (block.itemId == null) ...[
          const SizedBox(height: StudioSpacing.md),
          Wrap(
            spacing: StudioSpacing.md,
            runSpacing: StudioSpacing.md,
            children: [
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<String>(
                  value: block.view,
                  decoration: const InputDecoration(labelText: 'چیدمان'),
                  items: const [
                    DropdownMenuItem(value: 'grid', child: Text('شبکه‌ای')),
                    DropdownMenuItem(value: 'list', child: Text('فهرستی')),
                    DropdownMenuItem(value: 'masonry', child: Text('آجری')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      _updateBlock(page, index, block.copyWith(view: v));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<String>(
                  value: block.sort,
                  decoration: const InputDecoration(labelText: 'مرتب‌سازی'),
                  items: const [
                    DropdownMenuItem(value: 'manual', child: Text('دستی')),
                    DropdownMenuItem(value: 'newest', child: Text('جدیدترین')),
                    DropdownMenuItem(value: 'title', child: Text('حروف الفبا')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      _updateBlock(page, index, block.copyWith(sort: v));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 130,
                child: TextFormField(
                  key: ValueKey('limit_${block.placementId ?? index}'),
                  initialValue: '${block.limit}',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'تعداد نمایش'),
                  onChanged: (v) {
                    final parsed = int.tryParse(v);
                    if (parsed != null && parsed >= 1 && parsed <= 100) {
                      _updateBlock(page, index, block.copyWith(limit: parsed));
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
