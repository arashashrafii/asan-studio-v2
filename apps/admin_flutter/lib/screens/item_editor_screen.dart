import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../models/content_v2.dart';
import '../state/studio_controller.dart';
import '../widgets/ai_field_chat_sheet.dart';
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
  final Map<String, int> _aiFieldRev = {};

  void _bumpFieldRev(String key) {
    setState(() {
      _aiFieldRev[key] = (_aiFieldRev[key] ?? 0) + 1;
    });
  }

  /// Text direction for a variant's title/content fields (issue #26
  /// P3): follows the variant language, not the site direction.
  TextDirection _variantDirection(String? language) {
    final fallback = widget.controller.content?.defaultLanguage ?? 'en';
    return directionForLanguage(resolveLanguageTag(language, fallback)) ==
            'rtl'
        ? TextDirection.rtl
        : TextDirection.ltr;
  }

  String _variantLanguage(String? language) {
    final fallback = widget.controller.content?.defaultLanguage ?? 'en';
    return resolveLanguageTag(language, fallback);
  }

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
    final l10n = context.l10n;
    final imgs = _galleryImages(collection, item);
    if (imgs.isEmpty) {
      widget.controller.showMessage(
        l10n.t('itemEditor.addGalleryImagesFirst'),
      );
      return;
    }
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        final dL10n = ctx.l10n;
        return AlertDialog(
          title: Text(dL10n.t('itemEditor.chooseCoverDialogTitle')),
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
              label: Text(dL10n.t('app.close')),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final data = widget.controller.content;
    // Issue #26 P3: a group opened from any variant shows the
    // editing-language variant when one exists.
    final item = widget.controller.resolveItemForEditing(widget.itemId);
    final collection =
        item != null ? widget.controller.findCollection(item.collectionId) : null;
    if (data == null || item == null || collection == null) {
      return StudioEmptyState(
        icon: Icons.article_outlined,
        title: l10n.t('itemEditor.notFound'),
        description: l10n.t('itemEditor.notFoundDesc'),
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
        : (item.slug.isNotEmpty ? item.slug : l10n.t('itemEditor.title'));

    final slugError = errors['items.$itemIndex.slug'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: headerTitle,
          subtitle: '${collection.name}  ·  /${collection.routeBase}/${item.slug}/',
          titleTrailing: StudioStatusBadge(
            label: item.published
                ? l10n.t('app.published')
                : l10n.t('app.draft'),
            tone: item.published ? StudioTone.success : StudioTone.neutral,
            dense: true,
          ),
        ),
        StudioSectionCard(
          title: l10n.tf('itemEditor.generalDetails', {
            'name': collection.name,
          }),
          icon: Icons.tune_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      key: ValueKey(
                        'item_title_${item.id}_${_aiFieldRev['title'] ?? 0}',
                      ),
                      initialValue: item.title ?? '',
                      textDirection: _variantDirection(item.language),
                      decoration: InputDecoration(
                        labelText: collection.kind == 'gallery'
                            ? l10n.t('itemEditor.imageTitleOptional')
                            : l10n.t('itemEditor.itemTitleLabel'),
                        errorText: errors['items.$itemIndex.title'],
                      ),
                      onChanged: (v) => widget.controller.updateItem(
                        item.copyWith(title: v),
                      ),
                    ),
                  ),
                  const SizedBox(width: StudioSpacing.sm),
                  AiFieldButton(
                    controller: widget.controller,
                    fieldLabel: l10n.t('itemEditor.itemTitleLabel'),
                    fieldKind: 'text',
                    initialValue: item.title ?? '',
                    onApplyText: (txt) {
                      widget.controller.updateItem(item.copyWith(title: txt));
                      _bumpFieldRev('title');
                    },
                  ),
                ],
              ),
              const SizedBox(height: StudioSpacing.sm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.t('itemEditor.publishItem')),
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
                title: Text(l10n.t('pageEditor.urlSeoHeader')),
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
                      labelText: l10n.t('itemEditor.itemSlugLabel'),
                      errorText: slugError,
                      suffixIcon: HelpButton(
                        title: l10n.t('pages.slugHelpTitle'),
                        description: l10n.t('val.itemSlugInvalid'),
                        controller: widget.controller,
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
            title: l10n.t('itemEditor.coverAndExcerpt'),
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
                          label: Text(l10n.t('itemEditor.setCoverImage')),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () => showAiFieldChatDialog(
                            context: context,
                            controller: widget.controller,
                            fieldLabel: l10n.t('itemEditor.coverImage'),
                            fieldKind: 'image',
                            onInsertImage: (media) => widget.controller.updateItem(
                              item.copyWith(coverImage: media),
                            ),
                          ),
                          icon: const Icon(
                            Icons.auto_awesome_rounded,
                            size: StudioIconSize.md,
                          ),
                          label: Text(l10n.t('mediaGallery.aiImage')),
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
                          label: Text(l10n.t('itemEditor.chooseFromGallery')),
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
                            label: Text(l10n.t('itemEditor.removeCoverImage')),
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
                  segments: [
                    ButtonSegment(
                      value: 'auto',
                      icon: const Icon(
                        Icons.auto_awesome_outlined,
                        size: StudioIconSize.sm,
                      ),
                      label: Text(l10n.t('itemEditor.excerptAuto')),
                    ),
                    ButtonSegment(
                      value: 'manual',
                      icon: const Icon(
                        Icons.edit_note_rounded,
                        size: StudioIconSize.sm,
                      ),
                      label: Text(l10n.t('itemEditor.excerptManual')),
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
                          : l10n.t('itemEditor.autoExcerptFallback'),
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey(
                            'item_manual_desc_${item.id}_${_aiFieldRev['desc'] ?? 0}',
                          ),
                          initialValue: item.description.value ?? '',
                          maxLines: 3,
                          textDirection: _variantDirection(item.language),
                          decoration: InputDecoration(
                            labelText: l10n.t('itemEditor.excerptLabel'),
                          ),
                          onChanged: (v) => widget.controller.updateItem(
                            item.copyWith(
                              description: DescriptionV2(
                                source: 'manual',
                                value: v,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: StudioSpacing.sm),
                      AiFieldButton(
                        controller: widget.controller,
                        fieldLabel: l10n.t('itemEditor.excerptLabel'),
                        fieldKind: 'text',
                        initialValue: item.description.value ?? '',
                        onApplyText: (txt) {
                          widget.controller.updateItem(
                            item.copyWith(
                              description: DescriptionV2(
                                source: 'manual',
                                value: txt,
                              ),
                            ),
                          );
                          _bumpFieldRev('desc');
                        },
                      ),
                    ],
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
              languageTag: _variantLanguage(item.language),
              onChanged: (doc) => setFieldValue(doc.toJson()),
            )
          else if (field.type == 'text')
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    key: ValueKey(
                      'field_${item.id}_${field.id}_${_aiFieldRev['f_${field.id}'] ?? 0}',
                    ),
                    initialValue: item.values[field.id] as String? ?? '',
                    textDirection: _variantDirection(item.language),
                    decoration: InputDecoration(labelText: field.label),
                    onChanged: setFieldValue,
                  ),
                ),
                const SizedBox(width: StudioSpacing.sm),
                AiFieldButton(
                  controller: widget.controller,
                  fieldLabel: field.label,
                  fieldKind: 'text',
                  initialValue: item.values[field.id] as String? ?? '',
                  onApplyText: (txt) {
                    setFieldValue(txt);
                    _bumpFieldRev('f_${field.id}');
                  },
                ),
              ],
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
    final l10n = context.l10n;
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
            l10n.t('itemEditor.noTagsAvailable'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          OutlinedButton.icon(
            onPressed: () =>
                widget.controller.goTo('collection-settings:${collection.id}'),
            icon: const Icon(Icons.sell_outlined, size: StudioIconSize.sm),
            label: Text(l10n.t('itemEditor.defineTagsBtn')),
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
    final l10n = context.l10n;
    final raw = item.values[field.id];
    final currentLabel =
        raw is Map<String, dynamic> ? (raw['label'] as String? ?? '') : '';
    final currentHref =
        raw is Map<String, dynamic> ? (raw['href'] as String? ?? '') : '';
    return StudioResponsiveGrid(
      minColumnWidth: 240,
      maxColumns: 2,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                key: ValueKey(
                  'link_lbl_${item.id}_${field.id}_${_aiFieldRev['link_${field.id}'] ?? 0}',
                ),
                initialValue: currentLabel,
                textDirection: _variantDirection(item.language),
                decoration: InputDecoration(
                  labelText: l10n.t('itemEditor.linkLabel'),
                ),
                onChanged: (v) => setFieldValue({'label': v, 'href': currentHref}),
              ),
            ),
            const SizedBox(width: StudioSpacing.xs),
            AiFieldButton(
              controller: widget.controller,
              fieldLabel: l10n.t('itemEditor.linkLabel'),
              fieldKind: 'text',
              initialValue: currentLabel,
              onApplyText: (txt) {
                setFieldValue({'label': txt, 'href': currentHref});
                _bumpFieldRev('link_${field.id}');
              },
            ),
          ],
        ),
        TextFormField(
          key: ValueKey('link_href_${item.id}_${field.id}'),
          initialValue: currentHref,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            labelText: l10n.t('itemEditor.linkHref'),
            hintText: 'https://...',
          ),
          onChanged: (v) => setFieldValue({'label': currentLabel, 'href': v}),
        ),
      ],
    );
  }
}
