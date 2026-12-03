import 'dart:convert';
import '../models/content_v2.dart';

/// Lossless bidirectional adapter between Asan Studio's ContentV2
/// [RichTextDocumentV2] model and Quill Delta JSON operations (`flutter_quill`).
class RichTextQuillAdapter {
  static const String imageEmbedKey = 'studioImage';
  static const String galleryEmbedKey = 'studioGallery';

  const RichTextQuillAdapter._();

  /// Converts a [RichTextDocumentV2] into Quill Delta JSON ops suitable for
  /// `Document.fromJson(...)`.
  static List<Map<String, dynamic>> toDeltaOps(
    RichTextDocumentV2 document, {
    bool isRtl = true,
  }) {
    final ops = <Map<String, dynamic>>[];

    for (final block in document.blocks) {
      if (block is RichGalleryBlock) {
        final payload = jsonEncode({
          'images': block.images.map((e) => e.toJson()).toList(),
        });
        ops.add({
          'insert': {
            'custom': jsonEncode({galleryEmbedKey: payload}),
          },
        });
        ops.add({'insert': '\n'});
        continue;
      }

      if (block is RichFormattedBlock) {
        for (final node in block.children) {
          if (node is RichImageNode) {
            final payload = jsonEncode(node.media.toJson());
            ops.add({
              'insert': {
                'custom': jsonEncode({imageEmbedKey: payload}),
              },
            });
          } else if (node is RichTextNode) {
            if (node.text.isEmpty) continue;
            final attrs = <String, dynamic>{};
            if (node.isBold) attrs['bold'] = true;
            if (node.isItalic) attrs['italic'] = true;
            final effectiveSize =
                node.size ?? (block.size != 'normal' ? block.size : null);
            if (effectiveSize == 'small' || effectiveSize == 'large') {
              attrs['size'] = effectiveSize;
            }
            ops.add({
              'insert': node.text,
              if (attrs.isNotEmpty) 'attributes': attrs,
            });
          }
        }

        final lineAttrs = <String, dynamic>{};
        if (block.type == 'heading') {
          final lvl = (block.level ?? 2).clamp(2, 4);
          lineAttrs['header'] = lvl;
        }
        final mappedAlign = _alignToQuill(block.align, isRtl: isRtl);
        if (mappedAlign != null) {
          lineAttrs['align'] = mappedAlign;
        }
        ops.add({
          'insert': '\n',
          if (lineAttrs.isNotEmpty) 'attributes': lineAttrs,
        });
      }
    }

    if (ops.isEmpty) {
      ops.add({'insert': '\n'});
    }
    return ops;
  }

  /// Converts Quill Delta JSON ops (`controller.document.toDelta().toJson()`)
  /// back into a ContentV2 [RichTextDocumentV2] for Hugo rendering & storage.
  static RichTextDocumentV2 fromDeltaOps(
    List<dynamic> ops, {
    bool isRtl = true,
  }) {
    final blocks = <RichTextBlockV2>[];
    var currentChildren = <RichInlineNode>[];
    var pendingGalleryAfterLine = false;

    void flushLine(Map<String, dynamic>? lineAttrs) {
      if (pendingGalleryAfterLine && currentChildren.isEmpty) {
        pendingGalleryAfterLine = false;
        return;
      }
      pendingGalleryAfterLine = false;

      final attrs = lineAttrs ?? const <String, dynamic>{};
      final rawHeader = attrs['header'];
      int? headerLevel;
      if (rawHeader is num) {
        headerLevel = rawHeader.toInt().clamp(2, 4);
      }

      final align = _alignFromQuill(attrs['align']?.toString(), isRtl: isRtl);
      final normalizedChildren = _mergeAdjacentTextNodes(currentChildren);

      final textSizes = normalizedChildren
          .whereType<RichTextNode>()
          .map((n) => n.size ?? 'normal')
          .toSet();
      final blockSize = textSizes.length == 1 &&
              (textSizes.first == 'small' || textSizes.first == 'large')
          ? textSizes.first
          : 'normal';

      blocks.add(
        RichFormattedBlock(
          type: headerLevel != null ? 'heading' : 'paragraph',
          level: headerLevel,
          size: blockSize,
          align: align,
          children: normalizedChildren,
        ),
      );
      currentChildren = <RichInlineNode>[];
    }

    for (final rawOp in ops) {
      if (rawOp is! Map) continue;
      final op = Map<String, dynamic>.from(rawOp);
      final insert = op['insert'];
      final rawAttrs = op['attributes'];
      final attrs = rawAttrs is Map
          ? Map<String, dynamic>.from(rawAttrs)
          : const <String, dynamic>{};

      if (insert is String) {
        final parts = insert.split('\n');
        for (var i = 0; i < parts.length; i++) {
          final segment = parts[i];
          if (segment.isNotEmpty) {
            pendingGalleryAfterLine = false;
            currentChildren.add(_buildTextNode(segment, attrs));
          }
          if (i < parts.length - 1) {
            flushLine(i == parts.length - 2 || parts[i + 1].isEmpty ? attrs : null);
          }
        }
      } else if (insert is Map) {
        final embedMap = Map<String, dynamic>.from(insert);
        final resolved = _unwrapEmbed(embedMap);
        if (resolved == null) continue;

        final embedType = resolved.$1;
        final embedPayload = resolved.$2;

        if (embedType == galleryEmbedKey) {
          if (currentChildren.isNotEmpty) {
            flushLine(null);
          }
          blocks.add(RichGalleryBlock(images: _parseGalleryPayload(embedPayload)));
          pendingGalleryAfterLine = true;
        } else if (embedType == imageEmbedKey) {
          pendingGalleryAfterLine = false;
          final media = _parseImagePayload(embedPayload);
          if (media != null) {
            currentChildren.add(RichImageNode(media: media));
          }
        }
      }
    }

    if (currentChildren.isNotEmpty) {
      flushLine(null);
    }

    if (blocks.isEmpty) {
      return RichTextDocumentV2.empty();
    }
    return RichTextDocumentV2(blocks: blocks);
  }

  static (String, String)? _unwrapEmbed(Map<String, dynamic> embedMap) {
    if (embedMap.containsKey(imageEmbedKey)) {
      return (imageEmbedKey, embedMap[imageEmbedKey]?.toString() ?? '');
    }
    if (embedMap.containsKey(galleryEmbedKey)) {
      return (galleryEmbedKey, embedMap[galleryEmbedKey]?.toString() ?? '');
    }
    if (embedMap.containsKey('custom')) {
      final rawCustom = embedMap['custom'];
      if (rawCustom is String && rawCustom.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawCustom);
          if (decoded is Map) {
            if (decoded.containsKey(imageEmbedKey)) {
              return (
                imageEmbedKey,
                decoded[imageEmbedKey]?.toString() ?? '',
              );
            }
            if (decoded.containsKey(galleryEmbedKey)) {
              return (
                galleryEmbedKey,
                decoded[galleryEmbedKey]?.toString() ?? '',
              );
            }
          }
        } catch (_) {}
      }
    }
    return null;
  }

  static RichTextNode _buildTextNode(String text, Map<String, dynamic> attrs) {
    final marks = <String>[];
    if (attrs['bold'] == true) marks.add('bold');
    if (attrs['italic'] == true) marks.add('italic');

    final rawSize = attrs['size']?.toString();
    String? size;
    if (rawSize == 'small' || rawSize == '10' || rawSize == '12') {
      size = 'small';
    } else if (rawSize == 'large' || rawSize == 'huge' || rawSize == '18' || rawSize == '20') {
      size = 'large';
    }

    return RichTextNode(text: text, marks: marks, size: size);
  }

  static List<RichInlineNode> _mergeAdjacentTextNodes(List<RichInlineNode> nodes) {
    final merged = <RichInlineNode>[];
    for (final node in nodes) {
      if (node is RichTextNode &&
          merged.isNotEmpty &&
          merged.last is RichTextNode) {
        final prev = merged.last as RichTextNode;
        final sameMarks = prev.isBold == node.isBold && prev.isItalic == node.isItalic;
        final sameSize = (prev.size ?? 'normal') == (node.size ?? 'normal');
        if (sameMarks && sameSize) {
          merged[merged.length - 1] = prev.copyWith(text: prev.text + node.text);
          continue;
        }
      }
      merged.add(node);
    }
    return merged;
  }

  static MediaRef? _parseImagePayload(String payload) {
    if (payload.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) {
        return MediaRef.fromJson(decoded);
      }
      if (decoded is Map) {
        return MediaRef.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  static List<MediaRef> _parseGalleryPayload(String payload) {
    if (payload.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map && decoded['images'] is List) {
        return (decoded['images'] as List)
            .whereType<Map>()
            .map((m) => MediaRef.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  static String? _alignToQuill(String align, {required bool isRtl}) {
    return switch (align) {
      'center' => 'center',
      'end' => isRtl ? 'left' : 'right',
      _ => null,
    };
  }

  static String _alignFromQuill(String? align, {required bool isRtl}) {
    if (align == 'center') return 'center';
    if (isRtl) {
      if (align == 'left') return 'end';
      return 'start';
    } else {
      if (align == 'right') return 'end';
      return 'start';
    }
  }
}
