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
        // Prefer a collection variant in the page's own language (P3).
        final pageDefault = controller.content?.defaultLanguage ?? 'en';
        final pageLang = resolveLanguageTag(page.language, pageDefault);
        final sameLang = collections
            .where(
              (c) => resolveLanguageTag(c.language, pageDefault) == pageLang,
            )
            .toList();
        created = CollectionViewPageBlock(
          placementId: newUuid(),
          collectionId: sameLang.isNotEmpty
              ? sameLang.first.id
              : (collections.isNotEmpty ? collections.first.id : ''),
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
      builder: (ctx) {
        final l10n = ctx.l10n;
        return AlertDialog(
          icon: Icon(
            Icons.add_box_outlined,
            color: Theme.of(ctx).colorScheme.primary,
            size: StudioIconSize.xl,
          ),
          title: Text(l10n.t('nav.addBlockTooltip')),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  leading: const Icon(Icons.notes_rounded),
                  title: Text(l10n.t('pageEditor.addRichText')),
                  onTap: () => Navigator.of(ctx).pop('richText'),
                ),
                ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: Text(l10n.t('pageEditor.addImage')),
                  onTap: () => Navigator.of(ctx).pop('image'),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: Text(l10n.t('pageEditor.addGallery')),
                  onTap: () => Navigator.of(ctx).pop('gallery'),
                ),
                if (hasCollections)
                  ListTile(
                    leading: const Icon(Icons.view_module_outlined),
                    title: Text(l10n.t('pageEditor.addCollectionView')),
                    onTap: () => Navigator.of(ctx).pop('collectionView'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.of(ctx).pop(),
              icon: const Icon(Icons.close_rounded, size: StudioIconSize.md),
              label: Text(l10n.t('app.cancel')),
            ),
          ],
        );
      },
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
  final Map<String, int> _aiFieldRev = {};

  void _bumpFieldRev(String key) {
    setState(() {
      _aiFieldRev[key] = (_aiFieldRev[key] ?? 0) + 1;
    });
  }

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
    final l10n = context.l10n;
    final data = widget.controller.content;
    // Issue #26 P3: a group opened from any variant shows the
    // editing-language variant when one exists.
    final page = widget.controller.resolvePageForEditing(widget.pageId);
    if (data == null || page == null) {
      return StudioEmptyState(
        icon: Icons.find_in_page_outlined,
        title: l10n.t('pages.notFound'),
        description: l10n.t('pageEditor.notFoundDesc'),
      );
    }

    final theme = Theme.of(context);
    // Title/content direction follows the variant language (P3), not
    // the site-wide (default-language) direction.
    final variantLanguage = resolveLanguageTag(
      page.language,
      data.defaultLanguage,
    );
    final variantDirection =
        directionForLanguage(variantLanguage) == 'rtl'
        ? TextDirection.rtl
        : TextDirection.ltr;
    final pageIndex = data.pages.indexWhere((p) => p.id == page.id);
    final titleError = widget.controller.fieldErrors['pages.$pageIndex.title'];
    final slugError = widget.controller.fieldErrors['pages.$pageIndex.slug'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: page.title.trim().isEmpty
              ? l10n.t('pageEditor.editFallbackTitle')
              : page.title,
          subtitle:
              '/${page.slug}/  ·  ${l10n.tf('pages.blocksCount', {'count': '${page.blocks.length}'})}',
          titleTrailing: StudioStatusBadge(
            label: page.published
                ? l10n.t('app.published')
                : l10n.t('app.draft'),
            tone: page.published ? StudioTone.success : StudioTone.neutral,
            dense: true,
          ),
        ),
        StudioSectionCard(
          title: l10n.t('pageEditor.pageDetails'),
          subtitle: l10n.t('pageEditor.detailsSubtitle'),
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
                        'page_title_${page.id}_${_aiFieldRev['title'] ?? 0}',
                      ),
                      initialValue: page.title,
                      textDirection: variantDirection,
                      decoration: InputDecoration(
                        labelText: l10n.t('pages.titleLabel'),
                        errorText: titleError,
                      ),
                      onChanged: (v) => widget.controller.updatePage(
                        page.copyWith(title: v),
                      ),
                    ),
                  ),
                  const SizedBox(width: StudioSpacing.sm),
                  AiFieldButton(
                    controller: widget.controller,
                    fieldLabel: l10n.t('pages.titleLabel'),
                    fieldKind: 'text',
                    initialValue: page.title,
                    onApplyText: (txt) {
                      widget.controller.updatePage(page.copyWith(title: txt));
                      _bumpFieldRev('title');
                    },
                  ),
                ],
              ),
              const SizedBox(height: StudioSpacing.sm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.t('pageEditor.publishSwitch')),
                subtitle: Text(l10n.t('pageEditor.draftHint')),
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
                title: Text(l10n.t('pageEditor.urlSeoHeader')),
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
                      labelText: l10n.t('pages.slugLabel'),
                      errorText: slugError,
                      suffixIcon: HelpButton(
                        title: l10n.t('pages.slugHelpTitle'),
                        description: l10n.t('pages.slugHelpDesc'),
                        controller: widget.controller,
                      ),
                    ),
                    onChanged: (v) => widget.controller.updatePage(
                      page.copyWith(slug: v.trim()),
                    ),
                  ),
                  const SizedBox(height: StudioSpacing.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey(
                            'page_desc_${page.id}_${_aiFieldRev['desc'] ?? 0}',
                          ),
                          initialValue: page.description.value ?? '',
                          maxLines: 2,
                          textDirection: variantDirection,
                          decoration: InputDecoration(
                            labelText: l10n.t('pageEditor.seoDescription'),
                            suffixIcon: HelpButton(
                              title: l10n.t('pageEditor.metaDescHelpTitle'),
                              description: l10n.t('pageEditor.metaDescHelpDesc'),
                              controller: widget.controller,
                            ),
                          ),
                          onChanged: (v) => widget.controller.updatePage(
                            page.copyWith(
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
                        fieldLabel: l10n.t('pageEditor.seoDescription'),
                        fieldKind: 'text',
                        initialValue: page.description.value ?? '',
                        onApplyText: (txt) {
                          widget.controller.updatePage(
                            page.copyWith(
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
            ],
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),
        Row(
          children: [
            Text(
              l10n.t('pageEditor.blocksTitle'),
              style: theme.textTheme.titleMedium,
            ),
            const Spacer(),
            PopupMenuButton<String>(
              tooltip: l10n.t('nav.addBlockTooltip'),
              onSelected: (type) => _addBlock(page, type),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'richText',
                  child: Row(
                    children: [
                      const Icon(Icons.notes_rounded, size: StudioIconSize.md),
                      const SizedBox(width: StudioSpacing.sm),
                      Text(l10n.t('pageEditor.addRichText')),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'image',
                  child: Row(
                    children: [
                      const Icon(Icons.image_outlined, size: StudioIconSize.md),
                      const SizedBox(width: StudioSpacing.sm),
                      Text(l10n.t('pageEditor.addImage')),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'gallery',
                  child: Row(
                    children: [
                      const Icon(
                        Icons.photo_library_outlined,
                        size: StudioIconSize.md,
                      ),
                      const SizedBox(width: StudioSpacing.sm),
                      Text(l10n.t('pageEditor.addGallery')),
                    ],
                  ),
                ),
                if (data.collections.isNotEmpty)
                  PopupMenuItem(
                    value: 'collectionView',
                    child: Row(
                      children: [
                        const Icon(
                          Icons.view_module_outlined,
                          size: StudioIconSize.md,
                        ),
                        const SizedBox(width: StudioSpacing.sm),
                        Text(l10n.t('pageEditor.addCollectionView')),
                      ],
                    ),
                  ),
              ],
              child: IgnorePointer(
                child: FilledButton.tonalIcon(
                  onPressed: () {},
                  icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
                  label: Text(l10n.t('pageEditor.addBlockBtn')),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: StudioSpacing.md),
        if (page.blocks.isEmpty)
          StudioEmptyState(
            icon: Icons.view_agenda_outlined,
            title: l10n.t('pageEditor.emptyBlocksTitle'),
            description: l10n.t('pageEditor.emptyBlocksDesc'),
            action: FilledButton.tonalIcon(
              onPressed: () => PageEditorScreen.showAddBlockDialog(
                context,
                widget.controller,
                page,
              ),
              icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
              label: Text(l10n.t('app.add')),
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
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final (label, icon) = switch (block) {
      RichTextPageBlock() => (
        l10n.t('pageEditor.blockRichText'),
        Icons.notes_rounded,
      ),
      GalleryPageBlock() => (
        l10n.t('pageEditor.blockGallery'),
        Icons.photo_library_outlined,
      ),
      ImagePageBlock() => (
        l10n.t('pageEditor.blockImage'),
        Icons.image_outlined,
      ),
      CollectionViewPageBlock() => (
        l10n.t('pageEditor.blockCollectionView'),
        Icons.view_module_outlined,
      ),
    };

    return StudioSectionCard(
      title: label,
      icon: icon,
      padding: StudioSpacing.compactCardInsets,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l10n.t('pageEditor.moveUp'),
            icon: const Icon(
              Icons.arrow_upward_rounded,
              size: StudioIconSize.md,
            ),
            onPressed: index > 0 ? () => _moveBlock(page, index, -1) : null,
          ),
          IconButton(
            tooltip: l10n.t('pageEditor.moveDown'),
            icon: const Icon(
              Icons.arrow_downward_rounded,
              size: StudioIconSize.md,
            ),
            onPressed: index < page.blocks.length - 1
                ? () => _moveBlock(page, index, 1)
                : null,
          ),
          IconButton(
            tooltip: l10n.t('pageEditor.removeBlock'),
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
            languageTag: resolveLanguageTag(
              page.language,
              data.defaultLanguage,
            ),
            onChanged: (doc) =>
                _updateBlock(page, index, block.copyWith(document: doc)),
          ),
        GalleryPageBlock() => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                value: block.layout,
                decoration: InputDecoration(
                  labelText: l10n.t('pageEditor.galleryLayout'),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'grid',
                    child: Text(l10n.t('collections.layoutGrid')),
                  ),
                  DropdownMenuItem(
                    value: 'list',
                    child: Text(l10n.t('collections.layoutList')),
                  ),
                  DropdownMenuItem(
                    value: 'masonry',
                    child: Text(l10n.t('collections.layoutMasonry')),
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
    final l10n = context.l10n;
    final blockKey = block.placementId ?? '$index';
    final pageDefault = widget.controller.content?.defaultLanguage ?? 'en';
    final variantDirection =
        directionForLanguage(resolveLanguageTag(page.language, pageDefault)) ==
            'rtl'
        ? TextDirection.rtl
        : TextDirection.ltr;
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
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey(
                            'img_alt_${blockKey}_${_aiFieldRev['alt_$blockKey'] ?? 0}',
                          ),
                          initialValue: block.media!.alt,
                          textDirection: variantDirection,
                          decoration: InputDecoration(
                            labelText: l10n.t('pageEditor.altText'),
                            isDense: true,
                          ),
                          onChanged: (v) => _updateBlock(
                            page,
                            index,
                            block.copyWith(media: block.media!.copyWith(alt: v)),
                          ),
                        ),
                      ),
                      const SizedBox(width: StudioSpacing.xs),
                      AiFieldButton(
                        controller: widget.controller,
                        fieldLabel: l10n.t('pageEditor.altText'),
                        fieldKind: 'text',
                        initialValue: block.media!.alt,
                        onApplyText: (txt) {
                          _updateBlock(
                            page,
                            index,
                            block.copyWith(
                              media: block.media!.copyWith(alt: txt),
                            ),
                          );
                          _bumpFieldRev('alt_$blockKey');
                        },
                        onInsertImage: (media) => _updateBlock(
                          page,
                          index,
                          block.copyWith(media: media),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey(
                            'img_cap_${blockKey}_${_aiFieldRev['cap_$blockKey'] ?? 0}',
                          ),
                          initialValue: block.media!.title ?? '',
                          textDirection: variantDirection,
                          decoration: InputDecoration(
                            labelText: l10n.t('pageEditor.imageCaption'),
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
                      ),
                      const SizedBox(width: StudioSpacing.xs),
                      AiFieldButton(
                        controller: widget.controller,
                        fieldLabel: l10n.t('pageEditor.imageCaption'),
                        fieldKind: 'text',
                        initialValue: block.media!.title ?? '',
                        onApplyText: (txt) {
                          _updateBlock(
                            page,
                            index,
                            block.copyWith(
                              media: block.media!.copyWith(title: txt),
                            ),
                          );
                          _bumpFieldRev('cap_$blockKey');
                        },
                      ),
                    ],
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
              label: Text(
                block.media == null
                    ? l10n.t('pageEditor.chooseImage')
                    : l10n.t('pageEditor.changeImage'),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => showAiFieldChatDialog(
                context: context,
                controller: widget.controller,
                fieldLabel: l10n.t('pageEditor.blockImage'),
                fieldKind: 'image',
                onInsertImage: (media) =>
                    _updateBlock(page, index, block.copyWith(media: media)),
              ),
              icon: const Icon(
                Icons.auto_awesome_rounded,
                size: StudioIconSize.md,
              ),
              label: Text(l10n.t('mediaGallery.aiImage')),
            ),
            SizedBox(
              width: 160,
              child: DropdownButtonFormField<String>(
                value: block.align ?? 'center',
                decoration: InputDecoration(
                  labelText: l10n.t('pageEditor.align'),
                  isDense: true,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'start',
                    child: Text(l10n.t('pageEditor.alignStart')),
                  ),
                  DropdownMenuItem(
                    value: 'center',
                    child: Text(l10n.t('pageEditor.alignCenter')),
                  ),
                  DropdownMenuItem(
                    value: 'end',
                    child: Text(l10n.t('pageEditor.alignEnd')),
                  ),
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
                decoration: InputDecoration(
                  labelText: l10n.t('pageEditor.size'),
                  isDense: true,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'small',
                    child: Text(l10n.t('pageEditor.sizeSmall')),
                  ),
                  DropdownMenuItem(
                    value: 'medium',
                    child: Text(l10n.t('pageEditor.sizeMedium')),
                  ),
                  DropdownMenuItem(
                    value: 'large',
                    child: Text(l10n.t('pageEditor.sizeLarge')),
                  ),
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
    final l10n = context.l10n;
    // Offer the page-language collection variants first (P3); keep the
    // currently referenced variant selectable even if it belongs to
    // another language (legacy/hand-edited blocks).
    final pageLang = resolveLanguageTag(page.language, data.defaultLanguage);
    var collections = data.collections
        .where(
          (c) => resolveLanguageTag(c.language, data.defaultLanguage) == pageLang,
        )
        .toList();
    if (!collections.any((c) => c.id == block.collectionId)) {
      final selected = data.collections
          .where((c) => c.id == block.collectionId)
          .firstOrNull;
      if (selected != null) collections = [selected, ...collections];
    }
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
          decoration: InputDecoration(
            labelText: l10n.t('pageEditor.selectCollection'),
          ),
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
          decoration: InputDecoration(
            labelText: l10n.t('pageEditor.displayTargetLabel'),
          ),
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text(l10n.t('pageEditor.displayAllItems')),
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
                  decoration: InputDecoration(
                    labelText: l10n.t('pageEditor.viewStyle'),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'grid',
                      child: Text(l10n.t('collections.layoutGrid')),
                    ),
                    DropdownMenuItem(
                      value: 'list',
                      child: Text(l10n.t('collections.layoutList')),
                    ),
                    DropdownMenuItem(
                      value: 'masonry',
                      child: Text(l10n.t('collections.layoutMasonry')),
                    ),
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
                  decoration: InputDecoration(
                    labelText: l10n.t('pageEditor.sortOrder'),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'manual',
                      child: Text(l10n.t('pageEditor.sortManual')),
                    ),
                    DropdownMenuItem(
                      value: 'newest',
                      child: Text(l10n.t('pageEditor.sortNewest')),
                    ),
                    DropdownMenuItem(
                      value: 'title',
                      child: Text(l10n.t('pageEditor.sortTitle')),
                    ),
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
                  decoration: InputDecoration(
                    labelText: l10n.t('pageEditor.limitCount'),
                  ),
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
