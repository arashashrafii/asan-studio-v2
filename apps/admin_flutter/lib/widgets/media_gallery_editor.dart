import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../models/content_v2.dart';
import '../state/studio_controller.dart';
import 'ai_field_chat_sheet.dart';
import 'offline_media_image.dart';
import 'studio_ui.dart';

class MediaGalleryEditor extends StatefulWidget {
  final StudioController controller;
  final List<MediaRef> images;
  final int maxItems;
  final bool readOnly;
  final String? readOnlyReason;
  final ValueChanged<List<MediaRef>> onChanged;

  const MediaGalleryEditor({
    super.key,
    required this.controller,
    required this.images,
    this.maxItems = 100,
    this.readOnly = false,
    this.readOnlyReason,
    required this.onChanged,
  });

  @override
  State<MediaGalleryEditor> createState() => _MediaGalleryEditorState();
}

class _MediaGalleryEditorState extends State<MediaGalleryEditor> {
  final _picker = ImagePicker();
  bool _uploading = false;
  final Map<String, int> _aiFieldRev = {};

  void _bumpRev(String key) {
    setState(() {
      _aiFieldRev[key] = (_aiFieldRev[key] ?? 0) + 1;
    });
  }

  Future<void> _pickAndUpload() async {
    if (widget.readOnly || _uploading) return;
    final remaining = widget.maxItems - widget.images.length;
    if (remaining <= 0) return;

    try {
      setState(() => _uploading = true);
      final picked = remaining == 1
          ? [await _picker.pickImage(source: ImageSource.gallery)]
              .whereType<XFile>()
              .toList()
          : await _picker.pickMultiImage();
      if (picked.isEmpty) return;

      final added = <MediaRef>[];
      for (final file in picked.take(remaining)) {
        final bytes = await file.readAsBytes();
        final media = await widget.controller.uploadImage(bytes);
        added.add(media);
      }
      widget.onChanged([...widget.images, ...added]);
    } catch (e) {
      widget.controller.showMessage(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _openAiImageDialog() async {
    if (widget.readOnly || _uploading) return;
    final l10n = context.l10n;
    await showAiFieldChatDialog(
      context: context,
      controller: widget.controller,
      fieldLabel: widget.maxItems == 1
          ? l10n.t('pageEditor.blockImage')
          : l10n.t('pageEditor.blockGallery'),
      fieldKind: widget.maxItems == 1 ? 'image' : 'gallery',
      onInsertImage: (media) {
        widget.onChanged([...widget.images, media]);
      },
    );
  }

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= widget.images.length) return;
    final copy = [...widget.images];
    final item = copy.removeAt(index);
    copy.insert(target, item);
    widget.onChanged(copy);
  }

  void _remove(int index) {
    final copy = [...widget.images]..removeAt(index);
    widget.onChanged(copy);
  }

  void _updateItem(int index, MediaRef next) {
    final copy = [...widget.images];
    copy[index] = next;
    widget.onChanged(copy);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final canAdd = !widget.readOnly && widget.images.length < widget.maxItems;
    final isNarrow = StudioBreakpoints.isMobile(MediaQuery.of(context).size.width);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.readOnly && widget.readOnlyReason != null) ...[
          StudioAlertBanner(
            tone: StudioTone.neutral,
            icon: Icons.lock_outline_rounded,
            message: widget.readOnlyReason!,
          ),
          const SizedBox(height: StudioSpacing.md),
        ],
        if (widget.images.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(
              vertical: StudioSpacing.xxl,
              horizontal: StudioSpacing.lg,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              border: Border.all(color: theme.colorScheme.outlineVariant),
              borderRadius: StudioRadius.medium,
            ),
            child: Column(
              children: [
                Icon(
                  Icons.collections_outlined,
                  size: StudioIconSize.xl + 4,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: StudioSpacing.sm),
                Text(
                  l10n.t('mediaGallery.empty'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: widget.images.length,
            separatorBuilder: (_, __) => const SizedBox(height: StudioSpacing.md),
            itemBuilder: (ctx, index) {
              final img = widget.images[index];
              final actionButtons = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l10n.t('pageEditor.moveUp'),
                    icon: const Icon(Icons.arrow_upward_rounded,
                        size: StudioIconSize.md),
                    onPressed: index > 0 ? () => _move(index, -1) : null,
                  ),
                  IconButton(
                    tooltip: l10n.t('pageEditor.moveDown'),
                    icon: const Icon(Icons.arrow_downward_rounded,
                        size: StudioIconSize.md),
                    onPressed: index < widget.images.length - 1
                        ? () => _move(index, 1)
                        : null,
                  ),
                  IconButton(
                    tooltip: l10n.t('mediaGallery.remove'),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: StudioIconSize.md,
                      color: theme.colorScheme.error,
                    ),
                    onPressed: () => _remove(index),
                  ),
                ],
              );

              final fieldsColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey(
                            'alt_${img.src}_${index}_${_aiFieldRev['${index}_alt'] ?? 0}',
                          ),
                          initialValue: img.alt,
                          enabled: !widget.readOnly,
                          decoration: InputDecoration(
                            labelText: l10n.t('mediaGallery.altLabel'),
                            isDense: true,
                          ),
                          onChanged: (v) => _updateItem(
                            index,
                            img.copyWith(alt: v),
                          ),
                        ),
                      ),
                      if (!widget.readOnly) ...[
                        const SizedBox(width: StudioSpacing.xs),
                        AiFieldButton(
                          controller: widget.controller,
                          fieldLabel: l10n.t('mediaGallery.altLabel'),
                          fieldKind: 'text',
                          initialValue: img.alt,
                          onApplyText: (txt) {
                            _updateItem(index, img.copyWith(alt: txt));
                            _bumpRev('${index}_alt');
                          },
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey(
                            'title_${img.src}_${index}_${_aiFieldRev['${index}_title'] ?? 0}',
                          ),
                          initialValue: img.title ?? '',
                          enabled: !widget.readOnly,
                          decoration: InputDecoration(
                            labelText: l10n.t('itemEditor.itemTitleLabel'),
                            isDense: true,
                          ),
                          onChanged: (v) => _updateItem(
                            index,
                            img.copyWith(title: v, clearTitle: v.isEmpty),
                          ),
                        ),
                      ),
                      if (!widget.readOnly) ...[
                        const SizedBox(width: StudioSpacing.xs),
                        AiFieldButton(
                          controller: widget.controller,
                          fieldLabel: l10n.t('itemEditor.itemTitleLabel'),
                          fieldKind: 'text',
                          initialValue: img.title ?? '',
                          onApplyText: (txt) {
                            _updateItem(
                              index,
                              img.copyWith(title: txt, clearTitle: txt.isEmpty),
                            );
                            _bumpRev('${index}_title');
                          },
                        ),
                      ],
                    ],
                  ),
                ],
              );

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(StudioSpacing.md),
                  child: isNarrow
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                OfflineMediaImage(
                                  controller: widget.controller,
                                  src: img.src,
                                  width: 72,
                                  height: 72,
                                  borderRadius: StudioRadius.small,
                                ),
                                const Spacer(),
                                if (!widget.readOnly) actionButtons,
                              ],
                            ),
                            const SizedBox(height: StudioSpacing.md),
                            fieldsColumn,
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            OfflineMediaImage(
                              controller: widget.controller,
                              src: img.src,
                              width: 88,
                              height: 88,
                              borderRadius: StudioRadius.small,
                            ),
                            const SizedBox(width: StudioSpacing.md),
                            Expanded(child: fieldsColumn),
                            if (!widget.readOnly) ...[
                              const SizedBox(width: StudioSpacing.xs),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: l10n.t('pageEditor.moveUp'),
                                    icon: const Icon(Icons.arrow_upward_rounded,
                                        size: StudioIconSize.md),
                                    onPressed:
                                        index > 0 ? () => _move(index, -1) : null,
                                  ),
                                  IconButton(
                                    tooltip: l10n.t('pageEditor.moveDown'),
                                    icon: const Icon(Icons.arrow_downward_rounded,
                                        size: StudioIconSize.md),
                                    onPressed: index < widget.images.length - 1
                                        ? () => _move(index, 1)
                                        : null,
                                  ),
                                  IconButton(
                                    tooltip: l10n.t('mediaGallery.remove'),
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      size: StudioIconSize.md,
                                      color: theme.colorScheme.error,
                                    ),
                                    onPressed: () => _remove(index),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                ),
              );
            },
          ),
        if (canAdd) ...[
          const SizedBox(height: StudioSpacing.md),
          Wrap(
            spacing: StudioSpacing.sm,
            runSpacing: StudioSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: _uploading ? null : _pickAndUpload,
                icon: _uploading
                    ? const SizedBox(
                        width: StudioIconSize.sm,
                        height: StudioIconSize.sm,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_photo_alternate_outlined,
                        size: StudioIconSize.md),
                label: Text(
                  widget.maxItems == 1
                      ? l10n.t('pageEditor.chooseImage')
                      : l10n.t('mediaGallery.addImage'),
                ),
              ),
              FilledButton.tonalIcon(
                key: const ValueKey('media_gallery_ai_btn'),
                onPressed: _uploading ? null : _openAiImageDialog,
                icon: const Icon(
                  Icons.auto_awesome_rounded,
                  size: StudioIconSize.md,
                ),
                label: Text(l10n.t('mediaGallery.aiImage')),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
