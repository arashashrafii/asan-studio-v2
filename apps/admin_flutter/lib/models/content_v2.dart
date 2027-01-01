import 'package:uuid/uuid.dart';
import '../core/i18n/studio_localizations.dart';

const _uuid = Uuid();

String newUuid() => _uuid.v4();

final _slugRegExp = RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$');
final _reservedSlugs = {'api', 'admin', 'media'};
final _mediaSrcRegExp = RegExp(
  r'^/(?:media/[a-f0-9-]+|(?:images|assets)/[a-zA-Z0-9._/-]+)\.(?:webp|png|jpe?g|svg)$',
);
final _emailRegExp = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String slugify(String value) {
  final cleaned = value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return cleaned;
}

/// Light BCP 47 shape check (issue #26 P1): a 2–3 letter primary subtag
/// followed by 2–8 character alphanumeric subtags (`en`, `fa`, `en-US`,
/// `zh-Hant-TW`, `es-419`). Deliberately permissive — registry validity of
/// individual subtags is not enforced.
final _languageTagRegExp = RegExp(r'^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$');

bool isValidLanguageTag(String? tag) =>
    tag != null && _languageTagRegExp.hasMatch(tag.trim());

/// Normalizes a language tag to canonical BCP 47 casing: primary subtag
/// lower-cased, 4-letter script subtags title-cased, 2-letter region
/// subtags upper-cased, `_` accepted as separator. Empty stays empty.
String normalizeLanguageTag(String? tag) {
  final trimmed = (tag ?? '').trim().replaceAll('_', '-');
  if (trimmed.isEmpty) return '';
  final parts = trimmed.split('-');
  final buffer = StringBuffer(parts.first.toLowerCase());
  for (final part in parts.skip(1)) {
    var normalized = part.toLowerCase();
    if (part.length == 4 && RegExp(r'^[A-Za-z]{4}$').hasMatch(part)) {
      normalized =
          part[0].toUpperCase() + part.substring(1).toLowerCase();
    } else if (part.length == 2 && RegExp(r'^[A-Za-z]{2}$').hasMatch(part)) {
      normalized = part.toUpperCase();
    }
    buffer
      ..write('-')
      ..write(normalized);
  }
  return buffer.toString();
}

/// Resolves a record's stored language tag against the site default:
/// empty/absent means "site default" (migration-on-read for legacy files).
String resolveLanguageTag(String? tag, String siteDefault) {
  final normalized = normalizeLanguageTag(tag);
  if (normalized.isNotEmpty) return normalized;
  final fallback = normalizeLanguageTag(siteDefault);
  return fallback.isNotEmpty ? fallback : 'en';
}

/// Resolves a record's translation group: empty/absent means the record is
/// its own group (keyed by its own id).
String resolveTranslationGroup(String? groupId, String recordId) {
  final group = (groupId ?? '').trim();
  return group.isNotEmpty ? group : recordId;
}

/// Primary subtags whose default script is written right-to-left.
const _rtlPrimarySubtags = {
  'ar', 'fa', 'ur', 'he', 'ps', 'sd', 'ug', 'ckb', 'dv', 'prs', 'pnb',
};

/// Script subtags written right-to-left (overrides the primary subtag,
/// e.g. `az-Arab` is rtl while `az-Latn` is ltr).
const _rtlScriptSubtags = {'Arab', 'Hebr', 'Thaa', 'Nkoo', 'Syrc'};

/// Infers `rtl`/`ltr` for a language tag. An explicit 4-letter script
/// subtag wins; otherwise the primary subtag decides. Unknown or empty
/// tags are `ltr`.
String directionForLanguage(String? tag) {
  final normalized = normalizeLanguageTag(tag);
  if (normalized.isEmpty) return 'ltr';
  final parts = normalized.split('-');
  for (final part in parts.skip(1)) {
    if (part.length == 4 && RegExp(r'^[A-Za-z]{4}$').hasMatch(part)) {
      return _rtlScriptSubtags.contains(part) ? 'rtl' : 'ltr';
    }
  }
  return _rtlPrimarySubtags.contains(parts.first) ? 'rtl' : 'ltr';
}

class MediaRef {
  final String src;
  final String alt;
  final String? title;
  final String? placement;

  const MediaRef({
    required this.src,
    this.alt = '',
    this.title,
    this.placement,
  });

  MediaRef copyWith({
    String? src,
    String? alt,
    String? title,
    bool clearTitle = false,
    String? placement,
    bool clearPlacement = false,
  }) {
    return MediaRef(
      src: src ?? this.src,
      alt: alt ?? this.alt,
      title: clearTitle ? null : (title ?? this.title),
      placement: clearPlacement ? null : (placement ?? this.placement),
    );
  }

  factory MediaRef.fromJson(Map<String, dynamic> json) {
    return MediaRef(
      src: json['src'] as String? ?? '',
      alt: json['alt'] as String? ?? '',
      title: json['title'] as String?,
      placement: json['placement'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'src': src,
        'alt': alt,
        if (title != null && title!.isNotEmpty) 'title': title,
        if (placement != null && placement!.isNotEmpty) 'placement': placement,
      };
}

class DescriptionV2 {
  final String source; // 'auto' | 'manual'
  final String? value;

  const DescriptionV2({required this.source, this.value});

  factory DescriptionV2.fromJson(Map<String, dynamic> json) {
    final source = json['source'] as String? ?? 'manual';
    return DescriptionV2(
      source: source,
      value: source == 'manual' ? (json['value'] as String? ?? '') : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'source': source,
        if (source == 'manual') 'value': value ?? '',
      };
}

sealed class RichInlineNode {
  const RichInlineNode();

  factory RichInlineNode.fromJson(Map<String, dynamic> json) {
    if (json['type'] == 'image') {
      return RichImageNode(
        media: MediaRef.fromJson(
          (json['media'] as Map<String, dynamic>?) ?? const {},
        ),
      );
    }
    final rawMarks = (json['marks'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    return RichTextNode(
      text: json['text'] as String? ?? '',
      marks: rawMarks,
      size: json['size'] as String?,
    );
  }

  Map<String, dynamic> toJson();
}

class RichTextNode extends RichInlineNode {
  final String text;
  final List<String> marks; // 'bold', 'italic'
  final String? size; // 'small' | 'normal' | 'large'

  const RichTextNode({
    required this.text,
    this.marks = const [],
    this.size,
  });

  bool get isBold => marks.contains('bold');
  bool get isItalic => marks.contains('italic');

  RichTextNode copyWith({
    String? text,
    List<String>? marks,
    String? size,
    bool clearSize = false,
  }) {
    return RichTextNode(
      text: text ?? this.text,
      marks: marks ?? this.marks,
      size: clearSize ? null : (size ?? this.size),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'type': 'text',
        'text': text,
        'marks': marks,
        if (size != null && size != 'normal') 'size': size,
      };
}

class RichImageNode extends RichInlineNode {
  final MediaRef media;

  const RichImageNode({required this.media});

  RichImageNode copyWith({MediaRef? media}) =>
      RichImageNode(media: media ?? this.media);

  @override
  Map<String, dynamic> toJson() => {
        'type': 'image',
        'media': media.toJson(),
      };
}

sealed class RichTextBlockV2 {
  const RichTextBlockV2();

  factory RichTextBlockV2.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String? ?? 'paragraph';
    if (type == 'gallery') {
      final imgs = (json['images'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MediaRef.fromJson)
          .toList();
      return RichGalleryBlock(images: imgs);
    }
    final children = (json['children'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(RichInlineNode.fromJson)
        .toList();
    return RichFormattedBlock(
      type: type == 'heading' ? 'heading' : 'paragraph',
      level: type == 'heading' ? ((json['level'] as num?)?.toInt() ?? 2) : null,
      size: json['size'] as String? ?? 'normal',
      align: json['align'] as String? ?? 'start',
      children: children,
    );
  }

  Map<String, dynamic> toJson();
}

class RichFormattedBlock extends RichTextBlockV2 {
  final String type; // 'paragraph' | 'heading'
  final int? level; // 2 | 3 | 4
  final String size; // 'small' | 'normal' | 'large'
  final String align; // 'start' | 'center' | 'end'
  final List<RichInlineNode> children;

  const RichFormattedBlock({
    this.type = 'paragraph',
    this.level,
    this.size = 'normal',
    this.align = 'start',
    this.children = const [],
  });

  RichFormattedBlock copyWith({
    String? type,
    int? level,
    bool clearLevel = false,
    String? size,
    String? align,
    List<RichInlineNode>? children,
  }) {
    final nextType = type ?? this.type;
    return RichFormattedBlock(
      type: nextType,
      level: nextType == 'paragraph' || clearLevel
          ? null
          : (level ?? this.level ?? 2),
      size: size ?? this.size,
      align: align ?? this.align,
      children: children ?? this.children,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'type': type,
        if (type == 'heading') 'level': level ?? 2,
        'size': size,
        'align': align,
        'children': children.map((c) => c.toJson()).toList(),
      };
}

class RichGalleryBlock extends RichTextBlockV2 {
  final List<MediaRef> images;

  const RichGalleryBlock({this.images = const []});

  RichGalleryBlock copyWith({List<MediaRef>? images}) =>
      RichGalleryBlock(images: images ?? this.images);

  @override
  Map<String, dynamic> toJson() => {
        'type': 'gallery',
        'images': images.map((i) => i.toJson()).toList(),
      };
}

class RichTextDocumentV2 {
  final List<RichTextBlockV2> blocks;

  const RichTextDocumentV2({this.blocks = const []});

  RichTextDocumentV2 copyWith({List<RichTextBlockV2>? blocks}) =>
      RichTextDocumentV2(blocks: blocks ?? this.blocks);

  factory RichTextDocumentV2.empty() => const RichTextDocumentV2(
        blocks: [
          RichFormattedBlock(
            type: 'paragraph',
            size: 'normal',
            align: 'start',
            children: [],
          ),
        ],
      );

  factory RichTextDocumentV2.fromJson(Map<String, dynamic> json) {
    final blocks = (json['blocks'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(RichTextBlockV2.fromJson)
        .toList();
    return RichTextDocumentV2(blocks: blocks);
  }

  Map<String, dynamic> toJson() => {
        'type': 'document',
        'blocks': blocks.map((b) => b.toJson()).toList(),
      };
}

sealed class PageBlockV2 {
  final String? placementId;

  const PageBlockV2({this.placementId});

  String get type;

  factory PageBlockV2.fromJson(Map<String, dynamic> json) {
    final placementId = json['placementId'] as String?;
    switch (json['type']) {
      case 'richText':
        return RichTextPageBlock(
          placementId: placementId,
          document: RichTextDocumentV2.fromJson(
            (json['document'] as Map<String, dynamic>?) ?? const {},
          ),
        );
      case 'gallery':
        return GalleryPageBlock(
          placementId: placementId,
          images: (json['images'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(MediaRef.fromJson)
              .toList(),
          layout: json['layout'] as String? ?? 'grid',
        );
      case 'image':
        return ImagePageBlock(
          placementId: placementId,
          media: json['media'] is Map<String, dynamic>
              ? MediaRef.fromJson(json['media'] as Map<String, dynamic>)
              : null,
          align: json['align'] as String?,
          size: json['size'] as String?,
        );
      case 'collectionView':
      default:
        return CollectionViewPageBlock(
          placementId: placementId,
          collectionId: json['collectionId'] as String? ?? '',
          itemId: json['itemId'] as String?,
          view: json['view'] as String? ?? 'grid',
          categoryFieldId: json['categoryFieldId'] as String?,
          categoryIds: (json['categoryIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
          sort: json['sort'] as String? ?? 'manual',
          limit: (json['limit'] as num?)?.toInt() ?? 12,
          heading: (json['heading'] as String?)?.trim().isNotEmpty == true
              ? (json['heading'] as String).trim()
              : null,
        );
    }
  }

  Map<String, dynamic> toJson();
}

class RichTextPageBlock extends PageBlockV2 {
  final RichTextDocumentV2 document;

  const RichTextPageBlock({super.placementId, required this.document});

  @override
  String get type => 'richText';

  RichTextPageBlock copyWith({
    String? placementId,
    RichTextDocumentV2? document,
  }) =>
      RichTextPageBlock(
        placementId: placementId ?? this.placementId,
        document: document ?? this.document,
      );

  @override
  Map<String, dynamic> toJson() => {
        'type': 'richText',
        if (placementId != null) 'placementId': placementId,
        'document': document.toJson(),
      };
}

class GalleryPageBlock extends PageBlockV2 {
  final List<MediaRef> images;
  final String layout; // 'grid' | 'list' | 'masonry'

  const GalleryPageBlock({
    super.placementId,
    this.images = const [],
    this.layout = 'grid',
  });

  @override
  String get type => 'gallery';

  GalleryPageBlock copyWith({
    String? placementId,
    List<MediaRef>? images,
    String? layout,
  }) =>
      GalleryPageBlock(
        placementId: placementId ?? this.placementId,
        images: images ?? this.images,
        layout: layout ?? this.layout,
      );

  @override
  Map<String, dynamic> toJson() => {
        'type': 'gallery',
        if (placementId != null) 'placementId': placementId,
        'images': images.map((e) => e.toJson()).toList(),
        'layout': layout,
      };
}

class ImagePageBlock extends PageBlockV2 {
  final MediaRef? media;
  final String? align; // 'start' | 'center' | 'end'
  final String? size; // 'small' | 'medium' | 'large'

  const ImagePageBlock({
    super.placementId,
    this.media,
    this.align = 'center',
    this.size = 'large',
  });

  @override
  String get type => 'image';

  ImagePageBlock copyWith({
    String? placementId,
    MediaRef? media,
    bool clearMedia = false,
    String? align,
    String? size,
  }) =>
      ImagePageBlock(
        placementId: placementId ?? this.placementId,
        media: clearMedia ? null : (media ?? this.media),
        align: align ?? this.align,
        size: size ?? this.size,
      );

  @override
  Map<String, dynamic> toJson() => {
        'type': 'image',
        if (placementId != null) 'placementId': placementId,
        if (media != null) 'media': media!.toJson(),
        if (align != null) 'align': align,
        if (size != null) 'size': size,
      };
}

class CollectionViewPageBlock extends PageBlockV2 {
  final String collectionId;
  final String? itemId;
  final String view; // 'grid' | 'list' | 'masonry'
  final String? categoryFieldId;
  final List<String> categoryIds;
  final String sort; // 'manual' | 'newest' | 'title'
  final int limit;
  /// Optional heading override (e.g. a theme contract fallback collection's
  /// `collectionName` such as "Sample Projects", which may differ from the
  /// collection's own name). Null falls back to the collection name.
  final String? heading;

  const CollectionViewPageBlock({
    super.placementId,
    required this.collectionId,
    this.itemId,
    this.view = 'grid',
    this.categoryFieldId,
    this.categoryIds = const [],
    this.sort = 'manual',
    this.limit = 12,
    this.heading,
  });

  @override
  String get type => 'collectionView';

  CollectionViewPageBlock copyWith({
    String? placementId,
    String? collectionId,
    String? itemId,
    bool clearItemId = false,
    String? view,
    String? categoryFieldId,
    bool clearCategoryFieldId = false,
    List<String>? categoryIds,
    String? sort,
    int? limit,
    String? heading,
    bool clearHeading = false,
  }) =>
      CollectionViewPageBlock(
        placementId: placementId ?? this.placementId,
        collectionId: collectionId ?? this.collectionId,
        itemId: clearItemId ? null : (itemId ?? this.itemId),
        view: view ?? this.view,
        categoryFieldId: clearCategoryFieldId
            ? null
            : (categoryFieldId ?? this.categoryFieldId),
        categoryIds: categoryIds ?? this.categoryIds,
        sort: sort ?? this.sort,
        limit: limit ?? this.limit,
        heading: clearHeading ? null : (heading ?? this.heading),
      );

  @override
  Map<String, dynamic> toJson() => {
        'type': 'collectionView',
        if (placementId != null) 'placementId': placementId,
        'collectionId': collectionId,
        if (itemId != null && itemId!.isNotEmpty) 'itemId': itemId,
        'view': view,
        if (categoryFieldId != null && categoryFieldId!.isNotEmpty)
          'categoryFieldId': categoryFieldId,
        'categoryIds': categoryIds,
        'sort': sort,
        'limit': limit,
        if (heading != null && heading!.isNotEmpty) 'heading': heading,
      };
}

class PageV2 {
  final String id;
  final String slug;
  final String title;
  final bool published;
  final DescriptionV2 description;
  final List<PageBlockV2> blocks;
  /// Optional navigation label when it differs from [title] (theme contract
  /// demo pages often have a short nav title such as "Home"/"About" while the
  /// page/hero title is longer). Null falls back to [title].
  final String? navTitle;
  /// Optional hero image for the home page (theme contract `heroImage`).
  final MediaRef? heroImage;
  /// BCP 47 language tag of this variant; empty means the site default
  /// language (legacy records). See [resolveLanguageTag].
  final String language;
  /// Stable identity shared by translations of the same logical page;
  /// empty means this record is its own group (its [id]).
  final String translationGroupId;

  const PageV2({
    required this.id,
    required this.slug,
    required this.title,
    required this.published,
    required this.description,
    required this.blocks,
    this.navTitle,
    this.heroImage,
    this.language = '',
    this.translationGroupId = '',
  });

  /// This page's translation group, resolved against its own id.
  String get resolvedTranslationGroupId =>
      resolveTranslationGroup(translationGroupId, id);

  PageV2 copyWith({
    String? id,
    String? slug,
    String? title,
    bool? published,
    DescriptionV2? description,
    List<PageBlockV2>? blocks,
    String? navTitle,
    bool clearNavTitle = false,
    MediaRef? heroImage,
    bool clearHeroImage = false,
    String? language,
    String? translationGroupId,
  }) =>
      PageV2(
        id: id ?? this.id,
        slug: slug ?? this.slug,
        title: title ?? this.title,
        published: published ?? this.published,
        description: description ?? this.description,
        blocks: blocks ?? this.blocks,
        navTitle: clearNavTitle ? null : (navTitle ?? this.navTitle),
        heroImage: clearHeroImage ? null : (heroImage ?? this.heroImage),
        language: language ?? this.language,
        translationGroupId: translationGroupId ?? this.translationGroupId,
      );

  factory PageV2.fromJson(Map<String, dynamic> json) {
    return PageV2(
      id: json['id'] as String? ?? newUuid(),
      slug: json['slug'] as String? ?? '',
      title: json['title'] as String? ?? '',
      published: json['published'] as bool? ?? false,
      description: DescriptionV2.fromJson(
        (json['description'] as Map<String, dynamic>?) ?? const {},
      ),
      blocks: (json['blocks'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PageBlockV2.fromJson)
          .toList(),
      navTitle: (json['navTitle'] as String?)?.trim().isNotEmpty == true
          ? (json['navTitle'] as String).trim()
          : null,
      heroImage: json['heroImage'] is Map<String, dynamic>
          ? MediaRef.fromJson(json['heroImage'] as Map<String, dynamic>)
          : null,
      language: normalizeLanguageTag(json['language'] as String?),
      translationGroupId:
          (json['translationGroupId'] as String?)?.trim() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'slug': slug,
        'title': title,
        'published': published,
        'description': description.toJson(),
        'blocks': blocks.map((b) => b.toJson()).toList(),
        if (navTitle != null && navTitle!.isNotEmpty) 'navTitle': navTitle,
        if (heroImage != null) 'heroImage': heroImage!.toJson(),
        if (language.isNotEmpty) 'language': language,
        if (translationGroupId.isNotEmpty)
          'translationGroupId': translationGroupId,
      };
}

class CollectionCategory {
  final String id;
  final String slug;
  final String name;

  const CollectionCategory({
    required this.id,
    required this.slug,
    required this.name,
  });

  factory CollectionCategory.fromJson(Map<String, dynamic> json) {
    return CollectionCategory(
      id: json['id'] as String? ?? newUuid(),
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'slug': slug, 'name': name};
}

class CollectionFieldV2 {
  final String id;
  final String type; // 'text' | 'category' | 'gallery' | 'link'
  final String label;
  final String? format; // 'plain' | 'rich' (for text)
  final List<CollectionCategory> categories; // for category
  final int maxItems; // for gallery

  const CollectionFieldV2({
    required this.id,
    required this.type,
    required this.label,
    this.format,
    this.categories = const [],
    this.maxItems = 20,
  });

  CollectionFieldV2 copyWith({
    String? id,
    String? type,
    String? label,
    String? format,
    List<CollectionCategory>? categories,
    int? maxItems,
  }) {
    return CollectionFieldV2(
      id: id ?? this.id,
      type: type ?? this.type,
      label: label ?? this.label,
      format: format ?? this.format,
      categories: categories ?? this.categories,
      maxItems: maxItems ?? this.maxItems,
    );
  }

  factory CollectionFieldV2.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String? ?? 'text';
    return CollectionFieldV2(
      id: json['id'] as String? ?? newUuid(),
      type: type,
      label: json['label'] as String? ?? '',
      format: type == 'text' ? (json['format'] as String? ?? 'plain') : null,
      categories: type == 'category'
          ? (json['categories'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(CollectionCategory.fromJson)
              .toList()
          : const [],
      maxItems:
          type == 'gallery' ? ((json['maxItems'] as num?)?.toInt() ?? 20) : 20,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'label': label,
        if (type == 'text') 'format': format ?? 'plain',
        if (type == 'category')
          'categories': categories.map((c) => c.toJson()).toList(),
        if (type == 'gallery') 'maxItems': maxItems,
      };
}

class CollectionV2 {
  final String id;
  final String slug;
  final String name;
  final String kind; // 'gallery' | 'content'
  final String listLayout; // 'grid' | 'list' | 'masonry'
  final String loading; // 'pagination' | 'show-more'
  final int pageSize;
  final String? presetId;
  final String routeBase;
  final List<CollectionFieldV2> fields;
  final String? excerptSourceFieldId;
  /// Optional navigation label when it differs from [name] (theme contract
  /// routes carry a short nav title such as "Projects" while the listing
  /// heading is "Sample Projects"). Null falls back to [name].
  final String? navTitle;
  /// Optional listing heading when it differs from [name] (theme contract
  /// route `heading`). Null falls back to [name].
  final String? heading;
  /// BCP 47 language tag of this variant; empty means the site default
  /// language (legacy records). Field ids/types are shared across variants
  /// of one translation group — only labels/categories/items localize.
  final String language;
  /// Stable identity shared by translations of the same logical collection;
  /// empty means this record is its own group (its [id]).
  final String translationGroupId;

  const CollectionV2({
    required this.id,
    required this.slug,
    required this.name,
    this.kind = 'content',
    this.listLayout = 'grid',
    this.loading = 'show-more',
    this.pageSize = 12,
    this.presetId,
    required this.routeBase,
    required this.fields,
    this.excerptSourceFieldId,
    this.navTitle,
    this.heading,
    this.language = '',
    this.translationGroupId = '',
  });

  /// This collection's translation group, resolved against its own id.
  String get resolvedTranslationGroupId =>
      resolveTranslationGroup(translationGroupId, id);

  CollectionV2 copyWith({
    String? id,
    String? slug,
    String? name,
    String? kind,
    String? listLayout,
    String? loading,
    int? pageSize,
    String? presetId,
    String? routeBase,
    List<CollectionFieldV2>? fields,
    String? excerptSourceFieldId,
    bool clearExcerptSource = false,
    String? navTitle,
    bool clearNavTitle = false,
    String? heading,
    bool clearHeading = false,
    String? language,
    String? translationGroupId,
  }) {
    return CollectionV2(
      id: id ?? this.id,
      slug: slug ?? this.slug,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      listLayout: listLayout ?? this.listLayout,
      loading: loading ?? this.loading,
      pageSize: pageSize ?? this.pageSize,
      presetId: presetId ?? this.presetId,
      routeBase: routeBase ?? this.routeBase,
      fields: fields ?? this.fields,
      excerptSourceFieldId: clearExcerptSource
          ? null
          : (excerptSourceFieldId ?? this.excerptSourceFieldId),
      navTitle: clearNavTitle ? null : (navTitle ?? this.navTitle),
      heading: clearHeading ? null : (heading ?? this.heading),
      language: language ?? this.language,
      translationGroupId: translationGroupId ?? this.translationGroupId,
    );
  }

  factory CollectionV2.fromJson(Map<String, dynamic> json) {
    return CollectionV2(
      id: json['id'] as String? ?? newUuid(),
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String? ?? '',
      kind: json['kind'] as String? ?? 'content',
      listLayout: json['listLayout'] as String? ?? 'grid',
      loading: json['loading'] as String? ?? 'show-more',
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 12,
      presetId: json['presetId'] as String?,
      routeBase: json['routeBase'] as String? ?? (json['slug'] as String? ?? ''),
      fields: (json['fields'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CollectionFieldV2.fromJson)
          .toList(),
      excerptSourceFieldId: json['excerptSourceFieldId'] as String?,
      navTitle: (json['navTitle'] as String?)?.trim().isNotEmpty == true
          ? (json['navTitle'] as String).trim()
          : null,
      heading: (json['heading'] as String?)?.trim().isNotEmpty == true
          ? (json['heading'] as String).trim()
          : null,
      language: normalizeLanguageTag(json['language'] as String?),
      translationGroupId:
          (json['translationGroupId'] as String?)?.trim() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'slug': slug,
        'name': name,
        'kind': kind,
        'listLayout': listLayout,
        'loading': loading,
        'pageSize': pageSize,
        if (presetId != null) 'presetId': presetId,
        'routeBase': routeBase,
        'fields': fields.map((f) => f.toJson()).toList(),
        if (excerptSourceFieldId != null)
          'excerptSourceFieldId': excerptSourceFieldId,
        if (navTitle != null && navTitle!.isNotEmpty) 'navTitle': navTitle,
        if (heading != null && heading!.isNotEmpty) 'heading': heading,
        if (language.isNotEmpty) 'language': language,
        if (translationGroupId.isNotEmpty)
          'translationGroupId': translationGroupId,
      };
}

class CollectionItemV2 {
  final String id;
  final String collectionId;
  final String slug;
  final bool published;
  final String? title;
  final MediaRef? coverImage;
  final DescriptionV2 description;
  final Map<String, dynamic> values;
  /// Optional eyebrow label for the item detail header (theme contract route
  /// `eyebrow`, e.g. "Sample Projects"). Null falls back to the collection name.
  final String? eyebrow;
  /// BCP 47 language tag of this variant; empty means the site default
  /// language (legacy records).
  final String language;
  /// Stable identity shared by translations of the same logical item;
  /// empty means this record is its own group (its [id]).
  final String translationGroupId;

  const CollectionItemV2({
    required this.id,
    required this.collectionId,
    required this.slug,
    required this.published,
    this.title,
    this.coverImage,
    required this.description,
    this.values = const {},
    this.eyebrow,
    this.language = '',
    this.translationGroupId = '',
  });

  /// This item's translation group, resolved against its own id.
  String get resolvedTranslationGroupId =>
      resolveTranslationGroup(translationGroupId, id);

  CollectionItemV2 copyWith({
    String? id,
    String? collectionId,
    String? slug,
    bool? published,
    String? title,
    MediaRef? coverImage,
    bool clearCoverImage = false,
    DescriptionV2? description,
    Map<String, dynamic>? values,
    String? eyebrow,
    bool clearEyebrow = false,
    String? language,
    String? translationGroupId,
  }) {
    return CollectionItemV2(
      id: id ?? this.id,
      collectionId: collectionId ?? this.collectionId,
      slug: slug ?? this.slug,
      published: published ?? this.published,
      title: title ?? this.title,
      coverImage: clearCoverImage ? null : (coverImage ?? this.coverImage),
      description: description ?? this.description,
      values: values ?? this.values,
      eyebrow: clearEyebrow ? null : (eyebrow ?? this.eyebrow),
      language: language ?? this.language,
      translationGroupId: translationGroupId ?? this.translationGroupId,
    );
  }

  factory CollectionItemV2.fromJson(Map<String, dynamic> json) {
    final rawValues = (json['values'] as Map<String, dynamic>?) ?? const {};
    return CollectionItemV2(
      id: json['id'] as String? ?? newUuid(),
      collectionId: json['collectionId'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      published: json['published'] as bool? ?? false,
      title: json['title'] as String?,
      coverImage: json['coverImage'] is Map<String, dynamic>
          ? MediaRef.fromJson(json['coverImage'] as Map<String, dynamic>)
          : null,
      description: DescriptionV2.fromJson(
        (json['description'] as Map<String, dynamic>?) ?? const {},
      ),
      values: Map<String, dynamic>.from(rawValues),
      eyebrow: (json['eyebrow'] as String?)?.trim().isNotEmpty == true
          ? (json['eyebrow'] as String).trim()
          : null,
      language: normalizeLanguageTag(json['language'] as String?),
      translationGroupId:
          (json['translationGroupId'] as String?)?.trim() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'collectionId': collectionId,
        'slug': slug,
        'published': published,
        if (title != null) 'title': title,
        if (coverImage != null) 'coverImage': coverImage!.toJson(),
        'description': description.toJson(),
        'values': values,
        if (eyebrow != null && eyebrow!.isNotEmpty) 'eyebrow': eyebrow,
        if (language.isNotEmpty) 'language': language,
        if (translationGroupId.isNotEmpty)
          'translationGroupId': translationGroupId,
      };
}

/// Optional contact/navigation link imported with a site snapshot.
class SiteLink {
  final String label;
  final String handle;
  final String url;
  final String icon;
  const SiteLink({required this.label, required this.url, this.handle = '', this.icon = ''});

  factory SiteLink.fromJson(Map<String, dynamic> json) => SiteLink(
    label: json['label'] as String? ?? '',
    handle: json['handle'] as String? ?? '',
    url: json['url'] as String? ?? '',
    icon: json['icon'] as String? ?? '',
  );
  Map<String, dynamic> toJson() => {
    'label': label, 'handle': handle, 'url': url, 'icon': icon,
  };
  static List<SiteLink> parse(Object? raw) => raw is List
      ? raw.whereType<Map<String, dynamic>>().map(SiteLink.fromJson).toList()
      : const [];
}

class SiteConfig {
  final String name;
  final String tagline;
  final String email;
  final String phone;
  /// Default content language (BCP 47). This is the legacy `language`
  /// field: existing readers keep working because [toJson] writes it
  /// alongside `defaultLanguage`.
  final String language;
  /// Enabled content languages (BCP 47 tags), including the default.
  /// Empty means unset (legacy files) — see [effectiveEnabledLanguages].
  final List<String> enabledLanguages;
  final String direction; // 'ltr' | 'rtl'
  /// Optional site logo src (theme contract `site.logo`, e.g. `/images/logo.svg`).
  final String logo;
  /// Optional favicon src (theme contract `site.favicon`, e.g. `/favicon.svg`).
  final String favicon;
  final List<SiteLink> links;

  const SiteConfig({
    required this.name,
    this.tagline = '',
    this.email = '',
    this.phone = '',
    this.language = 'en',
    this.enabledLanguages = const [],
    this.direction = 'ltr',
    this.logo = '',
    this.favicon = '',
    this.links = const [],
  });

  /// The site's default content language, normalized (legacy `language`
  /// field; falls back to `en` when empty).
  String get defaultLanguage {
    final normalized = normalizeLanguageTag(language);
    return normalized.isNotEmpty ? normalized : 'en';
  }

  /// Enabled content languages after normalization and de-duplication.
  /// Legacy configs without an explicit list resolve to just the default
  /// language, preserving single-language behavior and paths.
  List<String> get effectiveEnabledLanguages {
    final seen = <String>{};
    final result = <String>[];
    for (final tag in enabledLanguages) {
      final normalized = normalizeLanguageTag(tag);
      if (normalized.isNotEmpty && seen.add(normalized)) {
        result.add(normalized);
      }
    }
    if (result.isEmpty) result.add(defaultLanguage);
    return result;
  }

  SiteConfig copyWith({
    String? name,
    String? tagline,
    String? email,
    String? phone,
    String? language,
    List<String>? enabledLanguages,
    String? direction,
    String? logo,
    String? favicon,
    List<SiteLink>? links,
  }) =>
      SiteConfig(
        name: name ?? this.name,
        tagline: tagline ?? this.tagline,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        language: language ?? this.language,
        enabledLanguages: enabledLanguages ?? this.enabledLanguages,
        direction: direction ?? this.direction,
        logo: logo ?? this.logo,
        favicon: favicon ?? this.favicon,
        links: links ?? this.links,
      );

  factory SiteConfig.fromJson(Map<String, dynamic> json) {
    final legacyLanguage = json['language'] as String?;
    final defaultLanguage = json['defaultLanguage'] as String?;
    final rawEnabled = json['enabledLanguages'] as List<dynamic>?;
    return SiteConfig(
      name: json['name'] as String? ?? StudioLocalizations.current.t('app.title'),
      tagline: json['tagline'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      language: normalizeLanguageTag(defaultLanguage ?? legacyLanguage).isNotEmpty
          ? normalizeLanguageTag(defaultLanguage ?? legacyLanguage)
          : 'en',
      enabledLanguages: [
        for (final tag in rawEnabled ?? const [])
          normalizeLanguageTag(tag.toString()),
      ].where((tag) => tag.isNotEmpty).toList(),
      direction: json['direction'] as String? ?? 'ltr',
      logo: (json['logo'] as String? ?? '').trim(),
      favicon: ((json['favicon'] as String?) ?? (json['icon'] as String?) ?? '').trim(),
      links: SiteLink.parse(json['links']),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'tagline': tagline,
        'email': email,
        'phone': phone,
        // Legacy `language` (= default) is written alongside the new
        // fields so existing readers (backups, theme contract, Go
        // projection of older builds) keep working unchanged.
        'language': defaultLanguage,
        'defaultLanguage': defaultLanguage,
        'enabledLanguages': effectiveEnabledLanguages,
        'direction': direction,
        if (logo.isNotEmpty) 'logo': logo,
        if (favicon.isNotEmpty) 'favicon': favicon,
        if (links.isNotEmpty) 'links': links.map((link) => link.toJson()).toList(),
      };
}

class ContentV2 {
  final SiteConfig site;
  final List<PageV2> pages;
  final List<CollectionV2> collections;
  final List<CollectionItemV2> items;

  const ContentV2({
    required this.site,
    this.pages = const [],
    this.collections = const [],
    this.items = const [],
  });

  ContentV2 copyWith({
    SiteConfig? site,
    List<PageV2>? pages,
    List<CollectionV2>? collections,
    List<CollectionItemV2>? items,
  }) =>
      ContentV2(
        site: site ?? this.site,
        pages: pages ?? this.pages,
        collections: collections ?? this.collections,
        items: items ?? this.items,
      );

  factory ContentV2.empty() {
    final l10n = StudioLocalizations.current;
    return ContentV2(
      site: SiteConfig(
        name: l10n.isRtl ? 'استودیو' : 'Asan Studio',
        tagline: l10n.isRtl
            ? 'وب‌سایت استاتیک و گالری آثار'
            : 'Static Website & Portfolio',
        language: l10n.code,
        direction: l10n.isRtl ? 'rtl' : 'ltr',
      ),
    );
  }

  factory ContentV2.fromJson(Map<String, dynamic> json) {
    final site = SiteConfig.fromJson(
      (json['site'] as Map<String, dynamic>?) ?? const {},
    );
    // Migration-on-read (issue #26 P1): untagged legacy records become
    // variants of the site default language, each its own translation
    // group. Slugs/ids are untouched, so legacy paths are preserved.
    final defaultTag = site.defaultLanguage;
    return ContentV2(
      site: site,
      pages: (json['pages'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PageV2.fromJson)
          .map((p) => p.copyWith(
                language: resolveLanguageTag(p.language, defaultTag),
                translationGroupId: p.resolvedTranslationGroupId,
              ))
          .toList(),
      collections: (json['collections'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CollectionV2.fromJson)
          .map((c) => c.copyWith(
                language: resolveLanguageTag(c.language, defaultTag),
                translationGroupId: c.resolvedTranslationGroupId,
              ))
          .toList(),
      items: (json['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CollectionItemV2.fromJson)
          .map((i) => i.copyWith(
                language: resolveLanguageTag(i.language, defaultTag),
                translationGroupId: i.resolvedTranslationGroupId,
              ))
          .toList(),
    );
  }

  /// The site's default content language (normalized BCP 47 tag).
  String get defaultLanguage => site.defaultLanguage;

  /// Effective enabled content languages (see
  /// [SiteConfig.effectiveEnabledLanguages]).
  List<String> get enabledLanguages => site.effectiveEnabledLanguages;

  /// True when the site publishes more than one content language.
  bool get isMultilingual => enabledLanguages.length > 1;

  Map<String, dynamic> toJson() => {
        'site': site.toJson(),
        'pages': pages.map((p) => p.toJson()).toList(),
        'collections': collections.map((c) => c.toJson()).toList(),
        'items': items.map((i) => i.toJson()).toList(),
      };
}

String richTextToPlainText(RichTextDocumentV2 document) {
  return document.blocks.map((block) {
    if (block is RichGalleryBlock) return '';
    final formatted = block as RichFormattedBlock;
    return formatted.children
        .map((node) => node is RichTextNode ? node.text : '')
        .join('');
  }).join('\n\n');
}

String _safeExcerpt(String text) {
  final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  final runes = normalized.runes.toList();
  if (runes.length <= 1000) return normalized;
  var prefix = String.fromCharCodes(runes.take(999));
  final wordBoundary = prefix.lastIndexOf(' ');
  if (wordBoundary >= 800) prefix = prefix.substring(0, wordBoundary).trimRight();
  return '$prefix…';
}

String collectionItemDescription(CollectionV2 collection, CollectionItemV2 item) {
  if (item.description.source == 'manual') return item.description.value ?? '';
  final sourceId = collection.excerptSourceFieldId;
  if (sourceId == null) return '';
  final field = collection.fields.where((f) => f.id == sourceId).firstOrNull;
  final raw = item.values[sourceId];
  if (field?.type == 'text' && field?.format == 'rich' && raw is Map<String, dynamic>) {
    final doc = RichTextDocumentV2.fromJson(raw);
    return _safeExcerpt(richTextToPlainText(doc));
  }
  if (field?.type == 'text' && field?.format == 'plain' && raw is String) {
    return _safeExcerpt(raw);
  }
  return '';
}

List<CollectionFieldV2> tagFieldsForCollection(CollectionV2 collection) {
  final categories = collection.fields.where((f) => f.type == 'category').toList();
  final explicit = categories
      .where((f) =>
          f.label.contains('برچسب') || f.label.toLowerCase().contains('tag'))
      .toList();
  return explicit.isNotEmpty ? explicit : (categories.isNotEmpty ? [categories.first] : []);
}

MediaRef? itemThumbnail(CollectionV2 collection, CollectionItemV2 item) {
  if (item.coverImage != null) return item.coverImage;
  final galleryField = collection.fields.where((f) => f.type == 'gallery').firstOrNull;
  if (galleryField == null) return null;
  final raw = item.values[galleryField.id];
  if (raw is List && raw.isNotEmpty && raw.first is Map<String, dynamic>) {
    return MediaRef.fromJson(raw.first as Map<String, dynamic>);
  }
  return null;
}

Map<String, dynamic> defaultValuesForFields(List<CollectionFieldV2> fields) {
  final values = <String, dynamic>{};
  for (final field in fields) {
    if (field.type == 'category' || field.type == 'gallery') {
      values[field.id] = <dynamic>[];
    } else if (field.type == 'text') {
      values[field.id] = field.format == 'rich'
          ? RichTextDocumentV2.empty().toJson()
          : '';
    }
  }
  return values;
}

CollectionV2 makePresetCollection({
  required String kind, // 'gallery' | 'content'
  required String name,
  required String slug,
  required String routeBase,
  required String layout,
  required String loading,
}) {
  final id = newUuid();
  final tagsId = newUuid();
  final galleryId = newUuid();
  final richId = newUuid();
  final dateId = newUuid();
  final l10n = StudioLocalizations.current;
  final fields = <CollectionFieldV2>[
    CollectionFieldV2(
      id: tagsId,
      type: 'category',
      label: l10n.t('app.defaultTag'),
    ),
    CollectionFieldV2(
      id: galleryId,
      type: 'gallery',
      label: kind == 'gallery'
          ? (l10n.isRtl ? 'تصویر' : 'Image')
          : (l10n.isRtl ? 'گالری تصاویر' : 'Image Gallery'),
      maxItems: kind == 'gallery' ? 1 : 100,
    ),
    if (kind == 'content')
      CollectionFieldV2(
        id: richId,
        type: 'text',
        label: l10n.isRtl ? 'متن' : 'Body',
        format: 'rich',
      ),
    CollectionFieldV2(
      id: dateId,
      type: 'text',
      label: l10n.isRtl ? 'تاریخ' : 'Date',
      format: 'plain',
    ),
  ];
  return CollectionV2(
    id: id,
    slug: slug,
    routeBase: routeBase,
    name: name,
    kind: kind,
    listLayout: layout,
    loading: loading,
    pageSize: 12,
    presetId: kind,
    excerptSourceFieldId: kind == 'content' ? richId : null,
    fields: fields,
  );
}

class ContentValidationIssue {
  final String path;
  final String message;

  const ContentValidationIssue(this.path, this.message);
}

List<ContentValidationIssue> validateContentV2(ContentV2 content) {
  final l10n = StudioLocalizations.current;
  final issues = <ContentValidationIssue>[];

  if (content.site.name.trim().isEmpty) {
    issues.add(ContentValidationIssue('site.name', l10n.t('val.siteNameRequired')));
  }
  if (content.site.email.isNotEmpty && !_emailRegExp.hasMatch(content.site.email)) {
    issues.add(ContentValidationIssue('site.email', l10n.t('val.emailInvalid')));
  }

  for (var i = 0; i < content.site.links.length; i++) {
    final url = content.site.links[i].url.trim();
    final isLocal = url.startsWith('/') && !url.startsWith('//') && !url.contains(r'\');
    final uri = Uri.tryParse(url);
    final safeScheme = uri != null && ['http', 'https', 'mailto', 'tel'].contains(uri.scheme.toLowerCase());
    if (!isLocal && !safeScheme) issues.add(ContentValidationIssue('site.links.$i.url', l10n.t('val.linkInvalid')));
  }

  // --- Content languages (issue #26 P1, localized in P3) ---
  final defaultLang = content.site.defaultLanguage;
  final enabledLangs = content.site.effectiveEnabledLanguages;
  final enabledSet = enabledLangs.toSet();
  if (content.site.language.trim().isNotEmpty &&
      !isValidLanguageTag(content.site.language)) {
    issues.add(ContentValidationIssue(
      'site.language',
      l10n.tf('val.defaultLangInvalid', {'tag': content.site.language}),
    ));
  }
  {
    final normalizedRaw = [
      for (final tag in content.site.enabledLanguages)
        normalizeLanguageTag(tag),
    ];
    for (var i = 0; i < normalizedRaw.length; i++) {
      if (!isValidLanguageTag(normalizedRaw[i])) {
        issues.add(ContentValidationIssue(
          'site.enabledLanguages',
          l10n.tf('val.contentLangInvalid', {
            'tag': content.site.enabledLanguages[i],
          }),
        ));
      }
    }
    if (normalizedRaw.toSet().length != normalizedRaw.length) {
      issues.add(ContentValidationIssue(
        'site.enabledLanguages',
        l10n.t('val.duplicateContentLang'),
      ));
    }
  }
  if (!enabledSet.contains(defaultLang)) {
    issues.add(ContentValidationIssue(
      'site.enabledLanguages',
      l10n.tf('val.defaultLangNotEnabled', {'language': defaultLang}),
    ));
  }
  final nonDefaultTags = {
    for (final tag in enabledSet)
      if (tag != defaultLang) tag.toLowerCase(),
  };
  String langPrefix(String resolvedLang) =>
      resolvedLang == defaultLang ? '' : '/${resolvedLang.toLowerCase()}';
  String langOf(String tag) => resolveLanguageTag(tag, defaultLang);

  void checkRecordLanguage(
    String tag,
    String groupId,
    String recordId,
    String basePath,
    Set<String> variantKeys,
  ) {
    if (tag.trim().isNotEmpty && !isValidLanguageTag(tag)) {
      issues.add(ContentValidationIssue(
        '$basePath.language',
        l10n.tf('val.recordLangInvalid', {'tag': tag}),
      ));
    }
    final resolved = langOf(tag);
    if (!enabledSet.contains(resolved)) {
      issues.add(ContentValidationIssue(
        '$basePath.language',
        l10n.tf('val.recordLangNotEnabled', {'language': resolved}),
      ));
    }
    final group = resolveTranslationGroup(groupId, recordId);
    if (!variantKeys.add('$group|$resolved')) {
      issues.add(ContentValidationIssue(
        '$basePath.translationGroupId',
        l10n.tf('val.duplicateVariant', {
          'group': group,
          'language': resolved,
        }),
      ));
    }
  }

  final pageVariants = <String>{};
  final collectionVariants = <String>{};
  final itemVariants = <String>{};

  if (content.pages.length + content.items.length > 500) {
    issues.add(ContentValidationIssue('items', l10n.t('val.tooManyEntries')));
  }

  final ids = <String>{};
  final paths = <String, String>{};
  final collectionsById = {for (final c in content.collections) c.id: c};

  void addUniqueId(String id, String path) {
    if (!ids.add(id)) {
      issues.add(ContentValidationIssue(path, l10n.t('val.duplicateId')));
    }
  }

  void addPath(String urlPath, String errorPath, String owner) {
    final existing = paths[urlPath];
    if (existing != null) {
      issues.add(
        ContentValidationIssue(
          errorPath,
          l10n.tf('val.duplicatePath', {'path': urlPath, 'owner': existing}),
        ),
      );
    } else {
      paths[urlPath] = owner;
    }
  }

  for (var i = 0; i < content.pages.length; i++) {
    final page = content.pages[i];
    addUniqueId(page.id, 'pages.$i.id');
    checkRecordLanguage(page.language, page.translationGroupId, page.id,
        'pages.$i', pageVariants);
    if (page.title.trim().isEmpty) {
      issues.add(ContentValidationIssue('pages.$i.title', l10n.t('val.pageTitleRequired')));
    }
    if (!_slugRegExp.hasMatch(page.slug) || _reservedSlugs.contains(page.slug)) {
      issues.add(ContentValidationIssue('pages.$i.slug', l10n.t('val.pageSlugInvalid')));
    }
    if (nonDefaultTags.contains(page.slug)) {
      issues.add(ContentValidationIssue(
        'pages.$i.slug',
        l10n.tf('val.slugCollidesLangPrefix', {'slug': page.slug}),
      ));
    }
    addPath('${langPrefix(langOf(page.language))}/${page.slug}/',
        'pages.$i.slug', page.title);
  }

  for (var i = 0; i < content.collections.length; i++) {
    final c = content.collections[i];
    addUniqueId(c.id, 'collections.$i.id');
    checkRecordLanguage(c.language, c.translationGroupId, c.id,
        'collections.$i', collectionVariants);
    if (c.name.trim().isEmpty) {
      issues.add(ContentValidationIssue('collections.$i.name', l10n.t('val.collectionNameRequired')));
    }
    if (!_slugRegExp.hasMatch(c.slug) || _reservedSlugs.contains(c.slug)) {
      issues.add(ContentValidationIssue('collections.$i.slug', l10n.t('val.collectionSlugInvalid')));
    }
    if (nonDefaultTags.contains(c.slug)) {
      issues.add(ContentValidationIssue(
        'collections.$i.slug',
        l10n.tf('val.slugCollidesLangPrefix', {'slug': c.slug}),
      ));
    }
    addPath('${langPrefix(langOf(c.language))}/${c.slug}/',
        'collections.$i.slug', c.name);
    if (c.kind == 'content' && c.listLayout == 'masonry') {
      issues.add(ContentValidationIssue('collections.$i.listLayout', l10n.t('val.contentMasonryUnsupported')));
    }
    if (c.kind == 'gallery' && c.listLayout == 'list') {
      issues.add(ContentValidationIssue('collections.$i.listLayout', l10n.t('val.galleryListUnsupported')));
    }
  }

  for (var i = 0; i < content.items.length; i++) {
    final item = content.items[i];
    addUniqueId(item.id, 'items.$i.id');
    checkRecordLanguage(item.language, item.translationGroupId, item.id,
        'items.$i', itemVariants);
    final collection = collectionsById[item.collectionId];
    if (collection == null) {
      issues.add(ContentValidationIssue('items.$i.collectionId', l10n.t('val.collectionMissing')));
      continue;
    }
    final itemLanguage = langOf(item.language);
    final collectionLanguage = langOf(collection.language);
    if (itemLanguage != collectionLanguage) {
      issues.add(ContentValidationIssue(
        'items.$i.language',
        l10n.tf('val.itemCollectionLangMismatch', {
          'itemLanguage': itemLanguage,
          'collectionLanguage': collectionLanguage,
        }),
      ));
    }
    if (!_slugRegExp.hasMatch(item.slug)) {
      issues.add(ContentValidationIssue('items.$i.slug', l10n.t('val.itemSlugInvalid')));
    }
    if (collection.kind == 'content' && (item.title == null || item.title!.trim().isEmpty)) {
      issues.add(ContentValidationIssue('items.$i.title', l10n.t('val.itemTitleRequired')));
    }
    if (collection.kind == 'gallery' && item.published) {
      final imageField = collection.fields.where((f) => f.type == 'gallery').firstOrNull;
      final images = imageField != null ? item.values[imageField.id] : null;
      if (images is! List || images.isEmpty) {
        issues.add(ContentValidationIssue(
          'items.$i.values.${imageField?.id ?? ''}',
          l10n.t('val.galleryImageRequired'),
        ));
      }
    }
    if (item.coverImage != null &&
        (item.coverImage!.src.contains('..') ||
            !_mediaSrcRegExp.hasMatch(item.coverImage!.src))) {
      issues.add(ContentValidationIssue('items.$i.coverImage', l10n.t('val.coverInvalid')));
    }
    addPath(
        '${langPrefix(itemLanguage)}/${collection.routeBase}/${item.slug}/',
        'items.$i.slug',
        item.title ?? item.slug);

    for (final field in collection.fields) {
      final value = item.values[field.id];
      if (value == null) continue;
      if (field.type == 'link' && value is Map<String, dynamic>) {
        final href = (value['href'] as String? ?? '').trim();
        if (href.isNotEmpty) {
          final isLocal = href.startsWith('/') && !href.startsWith('//') && !href.contains(r'\');
          final uri = Uri.tryParse(href);
          final validScheme = uri != null && ['http', 'https', 'mailto', 'tel'].contains(uri.scheme);
          if (!isLocal && !validScheme) {
            issues.add(ContentValidationIssue(
              'items.$i.values.${field.id}',
              l10n.t('val.linkInvalid'),
            ));
          }
        }
      }
    }
  }

  return issues;
}
