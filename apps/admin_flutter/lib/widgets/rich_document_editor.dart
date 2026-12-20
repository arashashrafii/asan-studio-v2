import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:image_picker/image_picker.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../models/content_v2.dart';
import '../services/rich_text_quill_adapter.dart';
import '../state/studio_controller.dart';
import 'ai_field_chat_sheet.dart';
import 'media_gallery_editor.dart';
import 'offline_media_image.dart';
import 'studio_ui.dart';

class _StudioImageEmbed extends CustomBlockEmbed {
  const _StudioImageEmbed(String data)
      : super(RichTextQuillAdapter.imageEmbedKey, data);
}

class _StudioGalleryEmbed extends CustomBlockEmbed {
  const _StudioGalleryEmbed(String data)
      : super(RichTextQuillAdapter.galleryEmbedKey, data);
}

class RichDocumentEditor extends StatefulWidget {
  final StudioController controller;
  final RichTextDocumentV2 document;
  final ValueChanged<RichTextDocumentV2> onChanged;
  final bool allowGalleries;
  final String? fieldLabel;
  /// Language tag of the edited variant (issue #26 P3). When set, the
  /// editor's text direction follows the variant language via
  /// [directionForLanguage] instead of the site-wide direction.
  final String? languageTag;

  const RichDocumentEditor({
    super.key,
    required this.controller,
    required this.document,
    required this.onChanged,
    this.allowGalleries = true,
    this.fieldLabel,
    this.languageTag,
  });

  @override
  State<RichDocumentEditor> createState() => _RichDocumentEditorState();
}

class _RichDocumentEditorState extends State<RichDocumentEditor> {
  final _picker = ImagePicker();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  late QuillController _quillController;
  StreamSubscription<DocChange>? _docSub;
  String _lastEmittedJson = '';
  bool _syncing = false;

  bool get _isRtl {
    final tag = widget.languageTag;
    if (tag != null && tag.isNotEmpty) {
      return directionForLanguage(tag) == 'rtl';
    }
    return (widget.controller.content?.site.direction ?? 'ltr') == 'rtl';
  }

  @override
  void initState() {
    super.initState();
    _initController(widget.document);
  }

  void _initController(RichTextDocumentV2 docModel) {
    _lastEmittedJson = jsonEncode(docModel.toJson());
    final ops = RichTextQuillAdapter.toDeltaOps(docModel, isRtl: _isRtl);
    _quillController = QuillController(
      document: Document.fromJson(ops),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _docSub = _quillController.document.changes.listen((_) {
      if (_syncing) return;
      _emitChange();
    });
  }

  @override
  void didUpdateWidget(covariant RichDocumentEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.document, widget.document)) return;
    final incomingJson = jsonEncode(widget.document.toJson());
    if (incomingJson != _lastEmittedJson) {
      _syncing = true;
      _docSub?.cancel();
      _quillController.dispose();
      _initController(widget.document);
      _syncing = false;
    }
  }

  @override
  void dispose() {
    _docSub?.cancel();
    _quillController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _emitChange() {
    final ops = _quillController.document.toDelta().toJson();
    final nextModel = RichTextQuillAdapter.fromDeltaOps(ops, isRtl: _isRtl);
    _lastEmittedJson = jsonEncode(nextModel.toJson());
    widget.onChanged(nextModel);
  }

  int _wordCount() {
    final plain = _quillController.document.toPlainText().trim();
    if (plain.isEmpty) return 0;
    return plain.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  }

  void _insertMediaEmbedAtCursor(MediaRef media) {
    final mediaPayload = jsonEncode(
      media.copyWith(placement: 'inline').toJson(),
    );
    final maxOffset = (_quillController.document.length - 1).clamp(0, 1 << 24);
    final index = _quillController.selection.baseOffset.clamp(0, maxOffset);
    _quillController.replaceText(
      index,
      0,
      BlockEmbed.custom(_StudioImageEmbed(mediaPayload)),
      TextSelection.collapsed(offset: index + 1),
    );
    _focusNode.requestFocus();
  }

  Future<void> _insertInlineImage() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final media = await widget.controller.uploadImage(bytes);
      _insertMediaEmbedAtCursor(media);
    } catch (e) {
      widget.controller.showMessage(e.toString(), isError: true);
    }
  }

  Future<void> _openAiAssist() async {
    final l10n = context.l10n;
    final currentPlain = _quillController.document.toPlainText().trim();
    await showAiFieldChatDialog(
      context: context,
      controller: widget.controller,
      fieldLabel: widget.fieldLabel ?? l10n.t('pageEditor.blockRichText'),
      fieldKind: 'richText',
      initialValue: currentPlain,
      onApplyText: (suggested) {
        final clean = suggested.trim();
        if (clean.isEmpty) return;
        final maxOffset = (_quillController.document.length - 1).clamp(0, 1 << 24);
        final index = _quillController.selection.baseOffset.clamp(0, maxOffset);
        final insertText = currentPlain.isEmpty ? clean : '\n$clean';
        _quillController.replaceText(
          index,
          0,
          insertText,
          TextSelection.collapsed(offset: index + insertText.length),
        );
        _focusNode.requestFocus();
      },
      onInsertImage: _insertMediaEmbedAtCursor,
    );
  }

  Future<void> _insertGallery() async {
    final initialImages = <MediaRef>[];
    final updated = await _openGalleryEditorDialog(initialImages);
    if (updated == null) return;

    final payload = jsonEncode({
      'images': updated.map((e) => e.toJson()).toList(),
    });
    final maxOffset = (_quillController.document.length - 1).clamp(0, 1 << 24);
    final index = _quillController.selection.baseOffset.clamp(0, maxOffset);
    _quillController.replaceText(
      index,
      0,
      BlockEmbed.custom(_StudioGalleryEmbed(payload)),
      TextSelection.collapsed(offset: index + 1),
    );
    _focusNode.requestFocus();
  }

  Future<void> _editImageEmbed(int offset, MediaRef current) async {
    final l10n = context.l10n;
    var placement = current.placement ?? 'inline';
    final altCtrl = TextEditingController(text: current.alt);
    final titleCtrl = TextEditingController(text: current.title ?? '');

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(l10n.t('pageEditor.blockImage')),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: OfflineMediaImage(
                    controller: widget.controller,
                    src: current.src,
                    width: 160,
                    height: 110,
                    borderRadius: StudioRadius.medium,
                  ),
                ),
                const SizedBox(height: StudioSpacing.lg),
                DropdownButtonFormField<String>(
                  value: placement,
                  decoration: InputDecoration(labelText: l10n.t('pageEditor.align')),
                  items: [
                    DropdownMenuItem(value: 'inline', child: Text(l10n.t('mediaGallery.placementInline'))),
                    DropdownMenuItem(value: 'wrap-start', child: Text(l10n.t('mediaGallery.placementWrapStart'))),
                    DropdownMenuItem(value: 'wrap-end', child: Text(l10n.t('mediaGallery.placementWrapEnd'))),
                    DropdownMenuItem(value: 'block-start', child: Text(l10n.t('mediaGallery.placementBlockStart'))),
                    DropdownMenuItem(value: 'block-center', child: Text(l10n.t('mediaGallery.placementBlockCenter'))),
                    DropdownMenuItem(value: 'block-end', child: Text(l10n.t('mediaGallery.placementBlockEnd'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => placement = v);
                  },
                ),
                const SizedBox(height: StudioSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: altCtrl,
                        decoration: InputDecoration(labelText: l10n.t('mediaGallery.altLabel')),
                      ),
                    ),
                    const SizedBox(width: StudioSpacing.xs),
                    AiFieldButton(
                      controller: widget.controller,
                      fieldLabel: l10n.t('mediaGallery.altLabel'),
                      fieldKind: 'text',
                      initialValue: altCtrl.text,
                      onApplyText: (txt) => setDialogState(() => altCtrl.text = txt),
                    ),
                  ],
                ),
                const SizedBox(height: StudioSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: titleCtrl,
                        decoration: InputDecoration(labelText: l10n.t('itemEditor.itemTitleLabel')),
                      ),
                    ),
                    const SizedBox(width: StudioSpacing.xs),
                    AiFieldButton(
                      controller: widget.controller,
                      fieldLabel: l10n.t('itemEditor.itemTitleLabel'),
                      fieldKind: 'text',
                      initialValue: titleCtrl.text,
                      onApplyText: (txt) => setDialogState(() => titleCtrl.text = txt),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.of(ctx).pop('delete'),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error,
              ),
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: StudioIconSize.md,
              ),
              label: Text(l10n.t('app.delete')),
            ),
            TextButton.icon(
              onPressed: () => Navigator.of(ctx).pop('cancel'),
              icon: const Icon(Icons.close_rounded, size: StudioIconSize.md),
              label: Text(l10n.t('app.cancel')),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop('save'),
              icon: const Icon(Icons.save_outlined, size: StudioIconSize.md),
              label: Text(l10n.t('app.apply')),
            ),
          ],
        ),
      ),
    );

    final nextAlt = altCtrl.text;
    final nextTitle = titleCtrl.text;
    altCtrl.dispose();
    titleCtrl.dispose();

    if (action == 'delete') {
      _quillController.replaceText(
        offset,
        1,
        '',
        TextSelection.collapsed(offset: offset),
      );
    } else if (action == 'save') {
      final updated = current.copyWith(
        placement: placement,
        alt: nextAlt,
        title: nextTitle,
        clearTitle: nextTitle.trim().isEmpty,
      );
      _quillController.replaceText(
        offset,
        1,
        BlockEmbed.custom(_StudioImageEmbed(jsonEncode(updated.toJson()))),
        TextSelection.collapsed(offset: offset + 1),
      );
    }
  }

  Future<List<MediaRef>?> _openGalleryEditorDialog(List<MediaRef> initial) async {
    final l10n = context.l10n;
    var images = [...initial];
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(l10n.t('pageEditor.blockGallery')),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 460),
            child: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: MediaGalleryEditor(
                  controller: widget.controller,
                  images: images,
                  onChanged: (next) => setDialogState(() => images = next),
                ),
              ),
            ),
          ),
          actions: [
            if (initial.isNotEmpty)
              TextButton.icon(
                onPressed: () => Navigator.of(ctx).pop('delete'),
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(ctx).colorScheme.error,
                ),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: StudioIconSize.md,
                ),
                label: Text(l10n.t('app.delete')),
              ),
            TextButton.icon(
              onPressed: () => Navigator.of(ctx).pop('cancel'),
              icon: const Icon(Icons.close_rounded, size: StudioIconSize.md),
              label: Text(l10n.t('app.cancel')),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop('save'),
              icon: const Icon(Icons.save_outlined, size: StudioIconSize.md),
              label: Text(l10n.t('app.apply')),
            ),
          ],
        ),
      ),
    );
    if (result == 'delete') return const [];
    if (result == 'save') return images;
    return null;
  }

  Future<void> _editGalleryEmbed(int offset, List<MediaRef> current) async {
    final result = await _openGalleryEditorDialog(current);
    if (result == null) return;
    if (result.isEmpty && current.isNotEmpty) {
      _quillController.replaceText(
        offset,
        1,
        '',
        TextSelection.collapsed(offset: offset),
      );
      return;
    }
    final payload = jsonEncode({
      'images': result.map((e) => e.toJson()).toList(),
    });
    _quillController.replaceText(
      offset,
      1,
      BlockEmbed.custom(_StudioGalleryEmbed(payload)),
      TextSelection.collapsed(offset: offset + 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final isMobile = StudioBreakpoints.isMobile(MediaQuery.of(context).size.width);
    final normalLabel = l10n.t('richEditor.normal');
    final smallLabel = l10n.t('richEditor.small');
    final largeLabel = l10n.t('richEditor.large');

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: StudioRadius.large,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: StudioSpacing.sm,
              vertical: StudioSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                QuillSimpleToolbar(
                  controller: _quillController,
                  config: QuillSimpleToolbarConfig(
                    multiRowsDisplay: !isMobile,
                    headerStyleType: HeaderStyleType.buttons,
                    showUndo: true,
                    showRedo: true,
                    showBoldButton: true,
                    showItalicButton: true,
                    showHeaderStyle: true,
                    showFontSize: true,
                    showAlignmentButtons: true,
                    showDirection: true,
                    showClearFormat: true,
                    showUnderLineButton: false,
                    showStrikeThrough: false,
                    showInlineCode: false,
                    showColorButton: false,
                    showBackgroundColorButton: false,
                    showListNumbers: false,
                    showListBullets: false,
                    showListCheck: false,
                    showCodeBlock: false,
                    showQuote: false,
                    showIndent: false,
                    showLink: false,
                    showSubscript: false,
                    showSuperscript: false,
                    showFontFamily: false,
                    showSearchButton: false,
                    buttonOptions: QuillSimpleToolbarButtonOptions(
                      fontSize: QuillToolbarFontSizeButtonOptions(
                        initialValue: normalLabel,
                        items: {
                          smallLabel: 'small',
                          normalLabel: '0',
                          largeLabel: 'large',
                        },
                      ),
                    ),
                    customButtons: [
                      QuillToolbarCustomButtonOptions(
                        icon: const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: StudioIconSize.md,
                        ),
                        tooltip: l10n.t('richEditor.insertImage'),
                        onPressed: _insertInlineImage,
                      ),
                      if (widget.allowGalleries)
                        QuillToolbarCustomButtonOptions(
                          icon: const Icon(
                            Icons.collections_outlined,
                            size: StudioIconSize.md,
                          ),
                          tooltip: l10n.t('richEditor.addGallery'),
                          onPressed: _insertGallery,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: StudioSpacing.xs),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('rich_editor_ai_btn'),
                    onPressed: _openAiAssist,
                    icon: const Icon(
                      Icons.auto_awesome_rounded,
                      size: StudioIconSize.sm,
                    ),
                    label: Text(l10n.t('richEditor.aiAssist')),
                  ),
                ),
              ],
            ),
          ),

          Directionality(
            textDirection: _isRtl ? TextDirection.rtl : TextDirection.ltr,
            child: DefaultTextStyle.merge(
              style: theme.textTheme.bodyLarge,
              child: QuillEditor(
                controller: _quillController,
                focusNode: _focusNode,
                scrollController: _scrollController,
                config: QuillEditorConfig(
                  placeholder: l10n.t('richEditor.placeholder'),
                  padding: const EdgeInsets.all(StudioSpacing.lg),
                  minHeight: 200,
                  scrollable: false,
                  autoFocus: false,
                  expands: false,
                  embedBuilders: [
                    _StudioImageEmbedBuilder(
                      studioController: widget.controller,
                      onEdit: _editImageEmbed,
                      onDelete: (offset) => _quillController.replaceText(
                        offset,
                        1,
                        '',
                        TextSelection.collapsed(offset: offset),
                      ),
                    ),
                    _StudioGalleryEmbedBuilder(
                      studioController: widget.controller,
                      onEdit: _editGalleryEmbed,
                      onDelete: (offset) => _quillController.replaceText(
                        offset,
                        1,
                        '',
                        TextSelection.collapsed(offset: offset),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: StudioSpacing.md,
              vertical: StudioSpacing.xs + 2,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${l10n.t('richEditor.heading2')}–${l10n.t('richEditor.heading4')}, ${l10n.t('richEditor.bold')}, ${l10n.t('richEditor.italic')}, ${l10n.t('richEditor.insertImage')}, ${l10n.t('richEditor.aiAssist')}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: StudioSpacing.sm),
                AnimatedBuilder(
                  animation: _quillController,
                  builder: (_, __) => StudioStatusBadge(
                    label: '${_wordCount()} w',
                    tone: StudioTone.neutral,
                    dense: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StudioImageEmbedBuilder extends EmbedBuilder {
  final StudioController studioController;
  final void Function(int offset, MediaRef media) onEdit;
  final void Function(int offset) onDelete;

  _StudioImageEmbedBuilder({
    required this.studioController,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  String get key => RichTextQuillAdapter.imageEmbedKey;

  @override
  String toPlainText(Embed node) {
    try {
      final decoded = jsonDecode(node.value.data as String);
      if (decoded is Map) {
        final alt = decoded['alt']?.toString() ?? '';
        return alt.isNotEmpty ? '[Image: $alt]' : '[Image]';
      }
    } catch (_) {}
    return '[Image]';
  }

  String _placementLabel(StudioLocalizations l10n, String? placement) {
    return switch (placement) {
      'wrap-start' => l10n.t('mediaGallery.placementWrapStart'),
      'wrap-end' => l10n.t('mediaGallery.placementWrapEnd'),
      'block-start' => l10n.t('mediaGallery.placementBlockStart'),
      'block-center' => l10n.t('mediaGallery.placementBlockCenter'),
      'block-end' => l10n.t('mediaGallery.placementBlockEnd'),
      _ => l10n.t('mediaGallery.placementInline'),
    };
  }

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final rawData = embedContext.node.value.data?.toString() ?? '{}';
    MediaRef media;
    try {
      media = MediaRef.fromJson(
        Map<String, dynamic>.from(jsonDecode(rawData) as Map),
      );
    } catch (_) {
      media = const MediaRef(src: '');
    }
    final offset = embedContext.node.documentOffset;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: StudioSpacing.sm),
      padding: const EdgeInsets.all(StudioSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: StudioRadius.medium,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          OfflineMediaImage(
            controller: studioController,
            src: media.src,
            width: 72,
            height: 72,
            borderRadius: StudioRadius.small,
          ),
          const SizedBox(width: StudioSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StudioStatusBadge(
                  label: _placementLabel(l10n, media.placement),
                  tone: StudioTone.primary,
                  icon: Icons.image_outlined,
                  dense: true,
                ),
                const SizedBox(height: StudioSpacing.xs),
                Text(
                  media.alt.isNotEmpty ? media.alt : l10n.t('mediaGallery.altLabel'),
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (!embedContext.readOnly) ...[
            IconButton(
              tooltip: l10n.t('app.edit'),
              icon: const Icon(Icons.edit_outlined, size: StudioIconSize.md),
              onPressed: () => onEdit(offset, media),
            ),
            IconButton(
              tooltip: l10n.t('mediaGallery.remove'),
              icon: Icon(
                Icons.delete_outline_rounded,
                size: StudioIconSize.md,
                color: theme.colorScheme.error,
              ),
              onPressed: () => onDelete(offset),
            ),
          ],
        ],
      ),
    );
  }
}

class _StudioGalleryEmbedBuilder extends EmbedBuilder {
  final StudioController studioController;
  final void Function(int offset, List<MediaRef> images) onEdit;
  final void Function(int offset) onDelete;

  _StudioGalleryEmbedBuilder({
    required this.studioController,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  String get key => RichTextQuillAdapter.galleryEmbedKey;

  @override
  String toPlainText(Embed node) => '[Gallery]';

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final rawData = embedContext.node.value.data?.toString() ?? '{}';
    var images = <MediaRef>[];
    try {
      final decoded = jsonDecode(rawData);
      if (decoded is Map && decoded['images'] is List) {
        images = (decoded['images'] as List)
            .whereType<Map>()
            .map((m) => MediaRef.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {}
    final offset = embedContext.node.documentOffset;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: StudioSpacing.sm),
      padding: const EdgeInsets.all(StudioSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: StudioRadius.medium,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StudioStatusBadge(
                label: '${l10n.t('pageEditor.blockGallery')} · ${images.length}',
                tone: StudioTone.secondary,
                icon: Icons.collections_outlined,
                dense: true,
              ),
              const Spacer(),
              if (!embedContext.readOnly) ...[
                TextButton.icon(
                  onPressed: () => onEdit(offset, images),
                  icon: const Icon(Icons.edit_outlined, size: StudioIconSize.sm),
                  label: Text(l10n.t('app.edit')),
                ),
                IconButton(
                  tooltip: l10n.t('app.delete'),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: StudioIconSize.md,
                    color: theme.colorScheme.error,
                  ),
                  onPressed: () => onDelete(offset),
                ),
              ],
            ],
          ),
          if (images.isNotEmpty) ...[
            const SizedBox(height: StudioSpacing.sm),
            SizedBox(
              height: 68,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: images.length,
                separatorBuilder: (_, __) => const SizedBox(width: StudioSpacing.sm),
                itemBuilder: (_, idx) => OfflineMediaImage(
                  controller: studioController,
                  src: images[idx].src,
                  width: 68,
                  height: 68,
                  borderRadius: StudioRadius.small,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
