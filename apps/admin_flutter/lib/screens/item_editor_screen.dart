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

class ItemEditorScreen extends StatefulWidget {
  final StudioController controller;
  final String itemId;

  const ItemEditorScreen({
    super.key,
    required this.controller,
    required this.itemId,
  });

  @override
  State<ItemEditorScreen> createState() => _ItemEditorScreenState();
}

class _ItemEditorScreenState extends State<ItemEditorScreen> {
  final _picker = ImagePicker();

  List<MediaRef> _galleryImages(
    CollectionV2 collection,
    CollectionItemV2 item,
  ) {
    final gField =
        collection.fields.where((f) => f.type == 'gallery').firstOrNull;
    if (gField == null) return const [];
    final raw = item.values[gField.id];
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(MediaRef.fromJson)
        .toList();
  }

  void _pickCoverFromGalleryDialog(
    BuildContext context,
    CollectionV2 collection,
    CollectionItemV2 item,
  ) {
    final imgs = _galleryImages(collection, item);
    if (imgs.isEmpty) {
      widget.controller.showMessage(
        'ابتدا تصاویری به گالری این مورد اضافه کنید.',
      );
      return;
    }
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        title: const Text('انتخاب تصویر جلد از گالری'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Wrap(
                spacing: StudioSpacing.sm,
                runSpacing: StudioSpacing.sm,
                children: [
                  for (final img in imgs)
                    InkWell(
                      borderRadius: StudioRadius.small,
                      onTap: () {
                        widget.controller.updateItem(
                          item.copyWith(coverImage: img),
                        );
                        Navigator.of(ctx).pop();
                      },
                      child: OfflineMediaImage(
                        controller: widget.controller,
                        src: img.src,
                        width: 96,
                        height: 96,
                        borderRadius: StudioRadius.small,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(ctx).pop(),
            icon: const Icon(Icons.close_rounded, size: StudioIconSize.md),
            label: const Text('بستن'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.controller.content;
    final item = widget.controller.findItem(widget.itemId);
    final collection =
        item != null ? widget.controller.findCollection(item.collectionId) : null;
    if (data == null || item == null || collection == null) {
      return const StudioEmptyState(
        icon: Icons.article_outlined,
        title: 'مورد انتخاب‌شده پیدا نشد',
        description: 'ممکن است این مورد یا مجموعهٔ آن حذف شده باشد.',
      );
    }

    final theme = Theme.of(context);
    final itemIndex = data.items.indexWhere((i) => i.id == item.id);
    final errors = widget.controller.fieldErrors;
    final autoExcerpt = collectionItemDescription(
      collection,
      item.copyWith(description: const DescriptionV2(source: 'auto')),
    );
    final headerTitle = (item.title?.trim().isNotEmpty ?? false)
        ? item.title!
        : (item.slug.isNotEmpty ? item.slug : 'ویرایش مورد');

    final slugError = errors['items.$itemIndex.slug'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: headerTitle,
          subtitle: '${collection.name}  ·  /${collection.routeBase}/${item.slug}/',
          titleTrailing: StudioStatusBadge(
            label: item.published ? 'منتشرشده' : 'پیش‌نویس',
            tone: item.published ? StudioTone.success : StudioTone.neutral,
            dense: true,
          ),
        ),
        StudioSectionCard(
          title: 'مشخصات کلی (${collection.name})',
          icon: Icons.tune_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: ValueKey('item_title_${item.id}'),
                initialValue: item.title ?? '',
                decoration: InputDecoration(
                  labelText: collection.kind == 'gallery'
                      ? 'عنوان تصویر (اختیاری)'
                      : 'عنوان مورد',
                  errorText: errors['items.$itemIndex.title'],
                ),
                onChanged: (v) => widget.controller.updateItem(
                  item.copyWith(title: v),
                ),
              ),
              const SizedBox(height: StudioSpacing.sm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('انتشار در سایت'),
                value: item.published,
                onChanged: (v) => widget.controller.updateItem(
                  item.copyWith(published: v),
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
                  '/${collection.routeBase}/${item.slug}/',
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                children: [
                  TextFormField(
                    key: ValueKey('item_slug_${item.id}'),
                    initialValue: item.slug,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'نشانی کوتاه (Slug)',
                      errorText: slugError,
                      suffixIcon: const HelpButton(
                        title: 'راهنمای نشانی کوتاه',
                        description:
                            'فقط از حروف کوچک انگلیسی، عدد و خط تیره استفاده کنید (مثلاً project-one).',
                      ),
                    ),
                    onChanged: (v) => widget.controller.updateItem(
                      item.copyWith(slug: v.trim()),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),

        // Dynamic collection content fields first
        for (final field in collection.fields) ...[
          _buildDynamicFieldCard(context, collection, item, itemIndex, field),
          const SizedBox(height: StudioSpacing.md),
        ],

        // Cover & Excerpt card (primarily for content collections)
        if (collection.kind == 'content') ...[
          StudioSectionCard(
            title: 'تصویر جلد و خلاصه',
            icon: Icons.image_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow =
                        StudioBreakpoints.isMobile(constraints.maxWidth);
                    final coverPreview = item.coverImage != null
                        ? OfflineMediaImage(
                            controller: widget.controller,
                            src: item.coverImage!.src,
                            width: isNarrow ? double.infinity : 96,
                            height: isNarrow ? 150 : 96,
                            borderRadius: StudioRadius.medium,
                          )
                        : Container(
                            width: isNarrow ? double.infinity : 96,
                            height: isNarrow ? 110 : 96,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHigh,
                              borderRadius: StudioRadius.medium,
                            ),
                            child: Icon(
                              Icons.image_outlined,
                              size: StudioIconSize.xl,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          );

                    final coverActions = Wrap(
                      spacing: StudioSpacing.sm,
                      runSpacing: StudioSpacing.sm,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final file = await _picker.pickImage(
                              source: ImageSource.gallery,
                            );
                            if (file == null) return;
                            final bytes = await file.readAsBytes();
                            final media =
                                await widget.controller.uploadImage(bytes);
                            widget.controller.updateItem(
                              item.copyWith(coverImage: media),
                            );
                          },
                          icon: const Icon(
                            Icons.upload_rounded,
                            size: StudioIconSize.md,
                          ),
                          label: const Text('بارگذاری تصویر جلد'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _pickCoverFromGalleryDialog(
                            context,
                            collection,
                            item,
                          ),
                          icon: const Icon(
                            Icons.photo_library_outlined,
                            size: StudioIconSize.md,
                          ),
                          label: const Text('انتخاب از گالری'),
                        ),
                        if (item.coverImage != null)
                          OutlinedButton.icon(
                            onPressed: () => widget.controller.updateItem(
                              item.copyWith(clearCoverImage: true),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: theme.colorScheme.error,
                              side: BorderSide(
                                color: theme.colorScheme.error
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: StudioIconSize.md,
                            ),
                            label: const Text('حذف تصویر جلد'),
                          ),
                      ],
                    );

                    if (isNarrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          coverPreview,
                          const SizedBox(height: StudioSpacing.md),
                          coverActions,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        coverPreview,
                        const SizedBox(width: StudioSpacing.md),
                        Expanded(child: coverActions),
                      ],
                    );
                  },
                ),
                const Divider(height: StudioSpacing.xxl),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'auto',
                      icon: Icon(
                        Icons.auto_awesome_outlined,
                        size: StudioIconSize.sm,
                      ),
                      label: Text('خلاصه خودکار'),
                    ),
                    ButtonSegment(
                      value: 'manual',
                      icon: Icon(
                        Icons.edit_note_rounded,
                        size: StudioIconSize.sm,
                      ),
                      label: Text('خلاصه دستی'),
                    ),
                  ],
                  selected: {item.description.source},
                  onSelectionChanged: (sel) {
                    final mode = sel.first;
                    widget.controller.updateItem(
                      item.copyWith(
                        description: DescriptionV2(
                          source: mode,
                          value: mode == 'manual'
                              ? (item.description.value ?? autoExcerpt)
                              : null,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: StudioSpacing.md),
                if (item.description.source == 'auto')
                  Container(
                    padding: const EdgeInsets.all(StudioSpacing.md),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerLow,
                      borderRadius: StudioRadius.medium,
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Text(
                      autoExcerpt.isNotEmpty
                          ? autoExcerpt
                          : 'خلاصه به‌طور خودکار از متن اصلی تولید می‌شود.',
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                else
                  TextFormField(
                    key: ValueKey('item_manual_desc_${item.id}'),
                    initialValue: item.description.value ?? '',
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'متن خلاصه'),
                    onChanged: (v) => widget.controller.updateItem(
                      item.copyWith(
                        description: DescriptionV2(source: 'manual', value: v),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: StudioSpacing.lg),
        ],
      ],
    );
  }

  Widget _buildDynamicFieldCard(
    BuildContext context,
    CollectionV2 collection,
    CollectionItemV2 item,
    int itemIndex,
    CollectionFieldV2 field,
  ) {
    final fieldErr =
        widget.controller.fieldErrors['items.$itemIndex.values.${field.id}'];
    final icon = switch (field.type) {
      'text' => field.format == 'rich'
          ? Icons.notes_rounded
          : Icons.short_text_rounded,
      'gallery' => Icons.photo_library_outlined,
      'category' => Icons.sell_outlined,
      'link' => Icons.link_rounded,
      _ => Icons.text_fields_rounded,
    };

    void setFieldValue(dynamic val) {
      final nextValues = Map<String, dynamic>.from(item.values);
      nextValues[field.id] = val;
      widget.controller.updateItem(item.copyWith(values: nextValues));
    }

    return StudioSectionCard(
      title: field.label,
      icon: icon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (fieldErr != null) ...[
            StudioAlertBanner(
              tone: StudioTone.danger,
              message: fieldErr,
            ),
            const SizedBox(height: StudioSpacing.md),
          ],
          if (field.type == 'text' && field.format == 'rich')
            RichDocumentEditor(
              controller: widget.controller,
              document: item.values[field.id] is Map<String, dynamic>
                  ? RichTextDocumentV2.fromJson(
                      item.values[field.id] as Map<String, dynamic>,
                    )
                  : RichTextDocumentV2.empty(),
              onChanged: (doc) => setFieldValue(doc.toJson()),
            )
          else if (field.type == 'text')
            TextFormField(
              key: ValueKey('field_${item.id}_${field.id}'),
              initialValue: item.values[field.id] as String? ?? '',
              decoration: InputDecoration(labelText: field.label),
              onChanged: setFieldValue,
            )
          else if (field.type == 'gallery')
            MediaGalleryEditor(
              controller: widget.controller,
              maxItems: field.maxItems,
              images: (item.values[field.id] as List<dynamic>? ?? const [])
                  .whereType<Map<String, dynamic>>()
                  .map(MediaRef.fromJson)
                  .toList(),
              onChanged: (imgs) =>
                  setFieldValue(imgs.map((e) => e.toJson()).toList()),
            )
          else if (field.type == 'category')
            _buildCategorySelector(collection, item, field, setFieldValue)
          else if (field.type == 'link')
            _buildLinkEditor(item, field, setFieldValue),
        ],
      ),
    );
  }

  Widget _buildCategorySelector(
    CollectionV2 collection,
    CollectionItemV2 item,
    CollectionFieldV2 field,
    ValueChanged<dynamic> setFieldValue,
  ) {
    final selected = (item.values[field.id] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toSet();
    if (field.categories.isEmpty) {
      return Wrap(
        spacing: StudioSpacing.sm,
        runSpacing: StudioSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Text(
            'هنوز برچسبی برای این مجموعه تعریف نشده است.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          OutlinedButton.icon(
            onPressed: () =>
                widget.controller.goTo('collection-settings:${collection.id}'),
            icon: const Icon(Icons.sell_outlined, size: StudioIconSize.sm),
            label: const Text('تعریف برچسب'),
          ),
        ],
      );
    }
    return Wrap(
      spacing: StudioSpacing.sm,
      runSpacing: StudioSpacing.sm,
      children: [
        for (final cat in field.categories)
          FilterChip(
            label: Text(cat.name),
            selected: selected.contains(cat.id),
            onSelected: (on) {
              final next = {...selected};
              if (on) {
                next.add(cat.id);
              } else {
                next.remove(cat.id);
              }
              setFieldValue(next.toList());
            },
          ),
      ],
    );
  }

  Widget _buildLinkEditor(
    CollectionItemV2 item,
    CollectionFieldV2 field,
    ValueChanged<dynamic> setFieldValue,
  ) {
    final raw = item.values[field.id];
    final currentLabel =
        raw is Map<String, dynamic> ? (raw['label'] as String? ?? '') : '';
    final currentHref =
        raw is Map<String, dynamic> ? (raw['href'] as String? ?? '') : '';
    return StudioResponsiveGrid(
      minColumnWidth: 240,
      maxColumns: 2,
      children: [
        TextFormField(
          key: ValueKey('link_lbl_${item.id}_${field.id}'),
          initialValue: currentLabel,
          decoration: const InputDecoration(labelText: 'عنوان پیوند'),
          onChanged: (v) => setFieldValue({'label': v, 'href': currentHref}),
        ),
        TextFormField(
          key: ValueKey('link_href_${item.id}_${field.id}'),
          initialValue: currentHref,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(
            labelText: 'نشانی (URL)',
            hintText: 'https://...',
          ),
          onChanged: (v) => setFieldValue({'label': currentLabel, 'href': v}),
        ),
      ],
    );
  }
}
