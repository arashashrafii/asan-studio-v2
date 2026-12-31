import '../models/content_v2.dart';

/// Collects local asset paths referenced by published content so the
/// embedded Hugo build can stage their bytes into the shared file map.
///
/// This is media gathering for the Hugo engine, not a renderer: CMS user
/// media (`/media/...`), theme-static images (`/images/...`), site
/// logo/favicon, fonts, and similar absolute paths are all collected.
class MediaReferenceCollector {
  MediaReferenceCollector._();

  /// Collects all local asset source paths referenced across published content.
  static Set<String> collectReferencedMedia(
    ContentV2 data, {
    bool includeUnpublished = false,
  }) {
    final srcs = <String>{};

    void addSrc(String? src) {
      // Any local absolute asset path may need bytes in the shared build
      // file map: CMS media (/media/...), theme-static images
      // (/images/...), site logo/favicon (/favicon.svg), fonts, etc.
      if (src != null &&
          src.startsWith('/') &&
          !src.startsWith('//') &&
          !src.contains('..') &&
          !src.contains(r'\')) {
        srcs.add(src);
      }
    }

    addSrc(data.site.logo);
    addSrc(data.site.favicon);

    void scanRichDoc(RichTextDocumentV2 doc) {
      for (final block in doc.blocks) {
        if (block is RichGalleryBlock) {
          for (final img in block.images) {
            addSrc(img.src);
          }
        } else if (block is RichFormattedBlock) {
          for (final child in block.children) {
            if (child is RichImageNode) {
              addSrc(child.media.src);
            }
          }
        }
      }
    }

    for (final page in data.pages.where(
      (p) => includeUnpublished || p.published,
    )) {
      addSrc(page.heroImage?.src);
      for (final block in page.blocks) {
        if (block is RichTextPageBlock) {
          scanRichDoc(block.document);
        } else if (block is ImagePageBlock) {
          addSrc(block.media?.src);
        } else if (block is GalleryPageBlock) {
          for (final img in block.images) {
            addSrc(img.src);
          }
        }
      }
    }

    for (final item in data.items.where(
      (i) => includeUnpublished || i.published,
    )) {
      addSrc(item.coverImage?.src);
      final collection = data.collections
          .where((c) => c.id == item.collectionId)
          .firstOrNull;
      if (collection == null) continue;
      for (final field in collection.fields) {
        final raw = item.values[field.id];
        if (field.type == 'gallery' && raw is List) {
          for (final entry in raw.whereType<Map<String, dynamic>>()) {
            addSrc(entry['src'] as String?);
          }
        } else if (field.type == 'text' &&
            field.format == 'rich' &&
            raw is Map<String, dynamic>) {
          scanRichDoc(RichTextDocumentV2.fromJson(raw));
        }
      }
    }

    return srcs;
  }
}
