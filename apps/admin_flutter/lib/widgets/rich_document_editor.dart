import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:image_picker/image_picker.dart';
import '../core/theme/studio_theme.dart';
import '../models/content_v2.dart';
import '../services/rich_text_quill_adapter.dart';
import '../state/studio_controller.dart';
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

  const RichDocumentEditor({
    super.key,
    required this.controller,
    required this.document,
    required this.onChanged,
    this.allowGalleries = true,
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

  bool get _isRtl => (widget.controller.content?.site.direction ?? 'rtl') == 'rtl';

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

  Future<void> _insertInlineImage() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final media = await widget.controller.uploadImage(bytes);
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
    } catch (e) {
      widget.controller.showMessage(e.toString(), isError: true);
    }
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
    var placement = current.placement ?? 'inline';
    final altCtrl = TextEditingController(text: current.alt);
    final titleCtrl = TextEditingController(text: current.title ?? '');

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('تنظیمات تصویر داخل متن'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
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
                  decoration: const InputDecoration(labelText: 'چیدمان تصویر'),
                  items: const [
                    DropdownMenuItem(value: 'inline', child: Text('درون خط')),
                    DropdownMenuItem(value: 'wrap-start', child: Text('شناور در آغاز')),
                    DropdownMenuItem(value: 'wrap-end', child: Text('شناور در پایان')),
                    DropdownMenuItem(value: 'block-start', child: Text('بلوک در آغاز')),
                    DropdownMenuItem(value: 'block-center', child: Text('بلوک در وسط')),
                    DropdownMenuItem(value: 'block-end', child: Text('بلوک در پایان')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => placement = v);
                  },
                ),
                const SizedBox(height: StudioSpacing.md),
                TextField(
                  controller: altCtrl,
                  decoration: const InputDecoration(labelText: 'متن جایگزین (Alt)'),
                ),
                const SizedBox(height: StudioSpacing.md),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'زیرنویس تصویر (اختیاری)'),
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
              label: const Text('حذف'),
            ),
            TextButton.icon(
              onPressed: () => Navigator.of(ctx).pop('cancel'),
              icon: const Icon(Icons.close_rounded, size: StudioIconSize.md),
              label: const Text('انصراف'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop('save'),
              icon: const Icon(Icons.save_outlined, size: StudioIconSize.md),
              label: const Text('ذخیره'),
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
    var images = [...initial];
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('گالری داخل متن'),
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
                label: const Text('حذف'),
              ),
            TextButton.icon(
              onPressed: () => Navigator.of(ctx).pop('cancel'),
              icon: const Icon(Icons.close_rounded, size: StudioIconSize.md),
              label: const Text('انصراف'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop('save'),
              icon: const Icon(Icons.save_outlined, size: StudioIconSize.md),
              label: const Text('ذخیره'),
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
    final theme = Theme.of(context);
    final isMobile = StudioBreakpoints.isMobile(MediaQuery.of(context).size.width);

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
          // Toolbar container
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
            child: QuillSimpleToolbar(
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
                // Disable attributes not supported by ContentV2 / Hugo templates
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
                buttonOptions: const QuillSimpleToolbarButtonOptions(
                  fontSize: QuillToolbarFontSizeButtonOptions(
                    initialValue: 'عادی',
                    items: {
                      'ریز': 'small',
                      'عادی': '0',
                      'درشت': 'large',
                    },
                  ),
                ),
                customButtons: [
                  QuillToolbarCustomButtonOptions(
                    icon: const Icon(
                      Icons.add_photo_alternate_outlined,
                      size: StudioIconSize.md,
                    ),
                    tooltip: 'افزودن تصویر داخل متن',
                    onPressed: _insertInlineImage,
                  ),
                  if (widget.allowGalleries)
                    QuillToolbarCustomButtonOptions(
                      icon: const Icon(
                        Icons.collections_outlined,
                        size: StudioIconSize.md,
                      ),
                      tooltip: 'افزودن گالری تصاویر',
                      onPressed: _insertGallery,
                    ),
                ],
              ),
            ),
          ),

          // Editor surface
          Directionality(
            textDirection: _isRtl ? TextDirection.rtl : TextDirection.ltr,
            child: DefaultTextStyle.merge(
              style: theme.textTheme.bodyLarge,
              child: QuillEditor(
                controller: _quillController,
                focusNode: _focusNode,
                scrollController: _scrollController,
                config: QuillEditorConfig(
                  placeholder: 'متن خود را اینجا بنویسید…',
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

          // Subtle status footer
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
                    'قالب‌بندی‌های پشتیبانی‌شده: تیتر ۲ تا ۴، ضخیم، کج، اندازه، تراز، تصویر و گالری',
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
                    label: '${_wordCount()} کلمه',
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
        return alt.isNotEmpty ? '[تصویر: $alt]' : '[تصویر]';
      }
    } catch (_) {}
    return '[تصویر]';
  }

  String _placementLabel(String? placement) {
    return switch (placement) {
      'wrap-start' => 'شناور در آغاز',
      'wrap-end' => 'شناور در پایان',
      'block-start' => 'بلوک در آغاز',
      'block-center' => 'بلوک در وسط',
      'block-end' => 'بلوک در پایان',
      _ => 'درون خط',
    };
  }

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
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
                  label: _placementLabel(media.placement),
                  tone: StudioTone.primary,
                  icon: Icons.image_outlined,
                  dense: true,
                ),
                const SizedBox(height: StudioSpacing.xs),
                Text(
                  media.alt.isNotEmpty ? media.alt : 'بدون متن جایگزین (Alt)',
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (!embedContext.readOnly) ...[
            IconButton(
              tooltip: 'ویرایش تصویر',
              icon: const Icon(Icons.edit_outlined, size: StudioIconSize.md),
              onPressed: () => onEdit(offset, media),
            ),
            IconButton(
              tooltip: 'حذف تصویر',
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
  String toPlainText(Embed node) => '[گالری تصاویر]';

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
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
                label: 'گالری داخل متن · ${images.length} تصویر',
                tone: StudioTone.secondary,
                icon: Icons.collections_outlined,
                dense: true,
              ),
              const Spacer(),
              if (!embedContext.readOnly) ...[
                TextButton.icon(
                  onPressed: () => onEdit(offset, images),
                  icon: const Icon(Icons.edit_outlined, size: StudioIconSize.sm),
                  label: const Text('ویرایش گالری'),
                ),
                IconButton(
                  tooltip: 'حذف گالری',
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
