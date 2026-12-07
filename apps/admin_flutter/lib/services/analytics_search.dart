import '../core/i18n/studio_localizations.dart';
import '../models/content_v2.dart';

class SearchResult {
  final String id;
  final String target; // 'page:<id>' | 'item:<id>'
  final String kind; // 'page' | 'project'
  final String kindLabel;
  final String title;
  final String slug;
  final bool published;
  final String matchedIn; // 'title' | 'content'
  final String snippet;

  const SearchResult({
    required this.id,
    required this.target,
    required this.kind,
    required this.kindLabel,
    required this.title,
    required this.slug,
    required this.published,
    required this.matchedIn,
    required this.snippet,
  });
}

class ContentAnalytics {
  final int projectWordCount;
  final int pageWordCount;
  final int totalWordCount;
  final int projectCount;
  final int pageCount;
  final int publishedCount;
  final int draftCount;
  final int referencedMediaCount;
  final int averageProjectWords;

  const ContentAnalytics({
    required this.projectWordCount,
    required this.pageWordCount,
    required this.totalWordCount,
    required this.projectCount,
    required this.pageCount,
    required this.publishedCount,
    required this.draftCount,
    required this.referencedMediaCount,
    required this.averageProjectWords,
  });
}

int countWords(String text) {
  final normalized = text.trim();
  if (normalized.isEmpty) return 0;
  return normalized.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
}

String extractRichTextV2Plain(RichTextDocumentV2? document) {
  if (document == null) return '';
  final lines = <String>[];
  for (final block in document.blocks) {
    if (block is RichGalleryBlock) {
      final text = block.images
          .map((img) => [if (img.title != null && img.title!.isNotEmpty) img.title!, if (img.alt.isNotEmpty) img.alt].join(' '))
          .where((s) => s.isNotEmpty)
          .join(' ');
      if (text.isNotEmpty) lines.add(text);
    } else if (block is RichFormattedBlock) {
      final text = block.children.map((node) {
        if (node is RichTextNode) return node.text;
        final img = (node as RichImageNode).media;
        return [if (img.title != null && img.title!.isNotEmpty) img.title!, if (img.alt.isNotEmpty) img.alt].join(' ');
      }).join('');
      if (text.isNotEmpty) lines.add(text);
    }
  }
  return lines.join('\n');
}

String _extractPageBlockText(PageBlockV2 block) {
  if (block is RichTextPageBlock) return extractRichTextV2Plain(block.document);
  if (block is GalleryPageBlock) {
    return block.images
        .map((img) => [if (img.title != null && img.title!.isNotEmpty) img.title!, if (img.alt.isNotEmpty) img.alt].join(' '))
        .where((s) => s.isNotEmpty)
        .join(' ');
  }
  if (block is ImagePageBlock && block.media != null) {
    return [
      if (block.media!.title != null && block.media!.title!.isNotEmpty) block.media!.title!,
      if (block.media!.alt.isNotEmpty) block.media!.alt,
    ].join(' ');
  }
  return '';
}

String extractV2PageSearchText(PageV2 page) {
  final parts = <String>[];
  if (page.description.source == 'manual' && (page.description.value?.isNotEmpty ?? false)) {
    parts.add(page.description.value!);
  }
  for (final block in page.blocks) {
    final text = _extractPageBlockText(block);
    if (text.isNotEmpty) parts.add(text);
  }
  return parts.join('\n');
}

String extractV2ItemSearchText(CollectionItemV2 item, [CollectionV2? collection]) {
  final parts = <String>[];
  if (item.description.source == 'manual' && (item.description.value?.isNotEmpty ?? false)) {
    parts.add(item.description.value!);
  }
  if (item.coverImage != null) {
    final coverText = [
      if (item.coverImage!.title != null && item.coverImage!.title!.isNotEmpty) item.coverImage!.title!,
      if (item.coverImage!.alt.isNotEmpty) item.coverImage!.alt,
    ].join(' ');
    if (coverText.isNotEmpty) parts.add(coverText);
  }
  final fieldsById = {for (final f in collection?.fields ?? const <CollectionFieldV2>[]) f.id: f};
  item.values.forEach((fieldId, value) {
    final field = fieldsById[fieldId];
    if (value is String) {
      if (value.trim().isNotEmpty) parts.add(value);
    } else if (value is Map<String, dynamic> && value['type'] == 'document') {
      final text = extractRichTextV2Plain(RichTextDocumentV2.fromJson(value));
      if (text.isNotEmpty) parts.add(text);
    } else if (field?.type == 'category' && value is List) {
      final selectedIds = value.map((e) => e.toString()).toSet();
      final names = field!.categories.where((c) => selectedIds.contains(c.id)).map((c) => c.name).toList();
      if (names.isNotEmpty) parts.add(names.join(' '));
    } else if (field?.type == 'link' && value is Map<String, dynamic>) {
      final label = value['label'] as String?;
      if (label != null && label.trim().isNotEmpty) parts.add(label);
    } else if (value is List) {
      final mediaText = value
          .whereType<Map<String, dynamic>>()
          .map((entry) => [
                if (entry['title'] is String && (entry['title'] as String).isNotEmpty) entry['title'] as String,
                if (entry['alt'] is String && (entry['alt'] as String).isNotEmpty) entry['alt'] as String,
              ].join(' '))
          .where((s) => s.isNotEmpty)
          .join(' ');
      if (mediaText.isNotEmpty) parts.add(mediaText);
    }
  });
  return parts.join('\n');
}

String _buildSnippet(String content, String query, {int maxLength = 96}) {
  final clean = content.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.isEmpty) return '';
  final lowerClean = clean.toLowerCase();
  final lowerQuery = query.toLowerCase();
  final matchIndex = lowerClean.indexOf(lowerQuery);
  if (matchIndex == -1) {
    return clean.length > maxLength ? '${clean.substring(0, maxLength)}…' : clean;
  }
  final start = matchIndex > 28 ? matchIndex - 28 : 0;
  final end = (start + maxLength) > clean.length ? clean.length : start + maxLength;
  final slice = clean.substring(start, end);
  return '${start > 0 ? '…' : ''}$slice${end < clean.length ? '…' : ''}';
}

List<SearchResult> searchContentV2(ContentV2 data, String rawQuery) {
  final query = rawQuery.trim();
  if (query.isEmpty) return const [];
  final lowerQuery = query.toLowerCase();
  final collectionsById = {for (final c in data.collections) c.id: c};
  final results = <SearchResult>[];

  final l10n = StudioLocalizations.current;
  for (final page in data.pages) {
    final titleMatch =
        page.title.toLowerCase().contains(lowerQuery) || page.slug.toLowerCase().contains(lowerQuery);
    final body = extractV2PageSearchText(page);
    final bodyMatch = body.toLowerCase().contains(lowerQuery);
    if (titleMatch || bodyMatch) {
      results.add(SearchResult(
        id: page.id,
        target: 'page:${page.id}',
        kind: 'page',
        kindLabel: l10n.t('search.typePage'),
        title: page.title,
        slug: page.slug,
        published: page.published,
        matchedIn: titleMatch ? 'title' : 'content',
        snippet: _buildSnippet(body.isNotEmpty ? body : page.slug, query),
      ));
    }
  }

  for (final item in data.items) {
    final collection = collectionsById[item.collectionId];
    final title = (item.title?.trim().isNotEmpty ?? false)
        ? item.title!.trim()
        : (item.coverImage?.alt.trim().isNotEmpty ?? false)
            ? item.coverImage!.alt.trim()
            : item.slug;
    final titleMatch =
        title.toLowerCase().contains(lowerQuery) || item.slug.toLowerCase().contains(lowerQuery);
    final body = extractV2ItemSearchText(item, collection);
    final bodyMatch = body.toLowerCase().contains(lowerQuery);
    if (titleMatch || bodyMatch) {
      results.add(SearchResult(
        id: item.id,
        target: 'item:${item.id}',
        kind: 'project',
        kindLabel: collection?.name ?? l10n.t('search.typeItem'),
        title: title,
        slug: item.slug,
        published: item.published,
        matchedIn: titleMatch ? 'title' : 'content',
        snippet: _buildSnippet(body.isNotEmpty ? body : item.slug, query),
      ));
    }
  }

  results.sort((a, b) {
    if (a.matchedIn == b.matchedIn) return 0;
    return a.matchedIn == 'title' ? -1 : 1;
  });
  return results;
}

void _collectMediaSrcsFromRichDoc(RichTextDocumentV2 doc, Set<String> media) {
  for (final block in doc.blocks) {
    if (block is RichGalleryBlock) {
      for (final img in block.images) {
        media.add(img.src);
      }
    } else if (block is RichFormattedBlock) {
      for (final node in block.children) {
        if (node is RichImageNode) media.add(node.media.src);
      }
    }
  }
}

ContentAnalytics computeAnalyticsV2(ContentV2 data) {
  final collectionsById = {for (final c in data.collections) c.id: c};
  final media = <String>{};
  var projectWordCount = 0;
  var pageWordCount = 0;
  var publishedCount = 0;
  var draftCount = 0;

  for (final page in data.pages) {
    if (page.published) {
      publishedCount += 1;
    } else {
      draftCount += 1;
    }
    final text = [page.title, extractV2PageSearchText(page)].where((s) => s.isNotEmpty).join(' ');
    pageWordCount += countWords(text);
    for (final block in page.blocks) {
      if (block is GalleryPageBlock) {
        for (final img in block.images) {
          media.add(img.src);
        }
      } else if (block is ImagePageBlock && block.media != null) {
        media.add(block.media!.src);
      } else if (block is RichTextPageBlock) {
        _collectMediaSrcsFromRichDoc(block.document, media);
      }
    }
  }

  for (final item in data.items) {
    if (item.published) {
      publishedCount += 1;
    } else {
      draftCount += 1;
    }
    if (item.coverImage != null) media.add(item.coverImage!.src);
    final collection = collectionsById[item.collectionId];
    final text = [item.title ?? '', extractV2ItemSearchText(item, collection)]
        .where((s) => s.isNotEmpty)
        .join(' ');
    projectWordCount += countWords(text);
    for (final value in item.values.values) {
      if (value is Map<String, dynamic> && value['type'] == 'document') {
        _collectMediaSrcsFromRichDoc(RichTextDocumentV2.fromJson(value), media);
      } else if (value is List) {
        for (final entry in value) {
          if (entry is Map<String, dynamic> && entry['src'] is String) {
            media.add(entry['src'] as String);
          }
        }
      }
    }
  }

  final projectCount = data.items.length;
  return ContentAnalytics(
    projectWordCount: projectWordCount,
    pageWordCount: pageWordCount,
    totalWordCount: projectWordCount + pageWordCount,
    projectCount: projectCount,
    pageCount: data.pages.length,
    publishedCount: publishedCount,
    draftCount: draftCount,
    referencedMediaCount: media.length,
    averageProjectWords: projectCount > 0 ? (projectWordCount / projectCount).round() : 0,
  );
}
