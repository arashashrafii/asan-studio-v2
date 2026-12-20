import '../core/i18n/studio_localizations.dart';
import '../models/content_v2.dart';

/// Pure immutable content mutation helpers (Single Responsibility Principle).
class ContentMutations {
  const ContentMutations._();

  static PageV2? pageVariant(
    ContentV2? current,
    String group,
    String language,
  ) {
    if (current == null) return null;
    for (final page in current.pages) {
      if (page.resolvedTranslationGroupId == group &&
          resolveLanguageTag(page.language, current.defaultLanguage) ==
              language) {
        return page;
      }
    }
    return null;
  }

  static CollectionV2? collectionVariant(
    ContentV2? current,
    String group,
    String language,
  ) {
    if (current == null) return null;
    for (final collection in current.collections) {
      if (collection.resolvedTranslationGroupId == group &&
          resolveLanguageTag(collection.language, current.defaultLanguage) ==
              language) {
        return collection;
      }
    }
    return null;
  }

  static CollectionItemV2? itemVariant(
    ContentV2? current,
    String group,
    String language,
  ) {
    if (current == null) return null;
    for (final item in current.items) {
      if (item.resolvedTranslationGroupId == group &&
          resolveLanguageTag(item.language, current.defaultLanguage) ==
              language) {
        return item;
      }
    }
    return null;
  }

  static ({ContentV2 content, PageV2 variant, String sourceTitle})?
  createPageTranslation(
    ContentV2 current,
    String sourcePageId,
    String editing,
  ) {
    final source = current.pages.where((p) => p.id == sourcePageId).firstOrNull;
    if (source == null) return null;
    final group = source.resolvedTranslationGroupId;
    if (pageVariant(current, group, editing) != null) return null;
    final variant = PageV2(
      id: newUuid(),
      slug: source.slug,
      title: '',
      published: false,
      description: const DescriptionV2(source: 'manual', value: ''),
      blocks: [
        RichTextPageBlock(
          placementId: newUuid(),
          document: RichTextDocumentV2.empty(),
        ),
      ],
      language: editing,
      translationGroupId: group,
    );
    return (
      content: current.copyWith(pages: [...current.pages, variant]),
      variant: variant,
      sourceTitle: source.title,
    );
  }

  static ({ContentV2 content, CollectionV2 variant, String sourceName})?
  createCollectionTranslation(
    ContentV2 current,
    String sourceCollectionId,
    String editing,
  ) {
    final source = current.collections
        .where((c) => c.id == sourceCollectionId)
        .firstOrNull;
    if (source == null) return null;
    final group = source.resolvedTranslationGroupId;
    if (collectionVariant(current, group, editing) != null) return null;
    final variant = CollectionV2(
      id: newUuid(),
      slug: source.slug,
      name: '',
      kind: source.kind,
      listLayout: source.listLayout,
      loading: source.loading,
      pageSize: source.pageSize,
      presetId: source.presetId,
      routeBase: source.routeBase,
      fields: [
        for (final field in source.fields)
          field.copyWith(
            label: '',
            categories: [
              for (final category in field.categories)
                CollectionCategory(
                  id: category.id,
                  slug: category.slug,
                  name: '',
                ),
            ],
          ),
      ],
      excerptSourceFieldId: source.excerptSourceFieldId,
      language: editing,
      translationGroupId: group,
    );
    return (
      content: current.copyWith(collections: [...current.collections, variant]),
      variant: variant,
      sourceName: source.name,
    );
  }

  static ({ContentV2 content, CollectionItemV2 variant, String collectionName})?
  createItemTranslation(
    ContentV2 current,
    String sourceItemId,
    String editing,
  ) {
    final source = current.items.where((i) => i.id == sourceItemId).firstOrNull;
    if (source == null) return null;
    final group = source.resolvedTranslationGroupId;
    if (itemVariant(current, group, editing) != null) return null;
    final sourceCollection = current.collections
        .where((c) => c.id == source.collectionId)
        .firstOrNull;
    if (sourceCollection == null) return null;
    final targetCollection = collectionVariant(
      current,
      sourceCollection.resolvedTranslationGroupId,
      editing,
    );
    if (targetCollection == null) return null;
    final variant = CollectionItemV2(
      id: newUuid(),
      collectionId: targetCollection.id,
      slug: source.slug,
      published: false,
      title: targetCollection.kind == 'gallery' ? null : '',
      description: const DescriptionV2(source: 'manual', value: ''),
      values: defaultValuesForFields(targetCollection.fields),
      language: editing,
      translationGroupId: group,
    );
    return (
      content: current.copyWith(items: [...current.items, variant]),
      variant: variant,
      collectionName: targetCollection.name,
    );
  }

  static ({ContentV2 content, PageV2 page}) createPage(
    ContentV2 current, {
    required String title,
    String? slug,
  }) {
    final cleanSlug = (slug != null && slug.trim().isNotEmpty)
        ? slugify(slug)
        : (slugify(title).isNotEmpty
            ? slugify(title)
            : 'page-${current.pages.length + 1}');
    // Slug uniqueness is per language (issue #26: paired variants share a
    // slug across languages and are prefixed at generation). New pages
    // are site-default language until the P3 editor picker exists.
    final defaultTag = current.site.defaultLanguage;
    final uniqueSlug = current.pages.any((p) =>
            p.slug == cleanSlug &&
            resolveLanguageTag(p.language, defaultTag) == defaultTag)
        ? '$cleanSlug-${current.pages.length + 1}'
        : cleanSlug;
    final page = PageV2(
      id: newUuid(),
      slug: uniqueSlug,
      title: title.trim().isEmpty
          ? StudioLocalizations.current.t('pages.newPage')
          : title.trim(),
      published: false,
      description: const DescriptionV2(source: 'manual', value: ''),
      blocks: [
        RichTextPageBlock(
          placementId: newUuid(),
          document: RichTextDocumentV2.empty(),
        ),
      ],
    );
    return (content: current.copyWith(pages: [...current.pages, page]), page: page);
  }

  static ContentV2 updatePage(ContentV2 current, PageV2 updated) {
    return current.copyWith(
      pages: current.pages.map((p) => p.id == updated.id ? updated : p).toList(),
    );
  }

  static ({ContentV2 content, PageV2? removed}) deletePage(
    ContentV2 current,
    String pageId,
  ) {
    final removed = current.pages.where((p) => p.id == pageId).firstOrNull;
    return (
      content: current.copyWith(
        pages: current.pages.where((p) => p.id != pageId).toList(),
      ),
      removed: removed,
    );
  }

  static ({ContentV2 content, CollectionV2 collection}) createCollection(
    ContentV2 current, {
    required String name,
    required String slug,
    required String kind,
    required String layout,
    required String loading,
  }) {
    final cleanSlug = slugify(slug).isNotEmpty
        ? slugify(slug)
        : 'collection-${current.collections.length + 1}';
    final collection = makePresetCollection(
      kind: kind,
      name: name.trim(),
      slug: cleanSlug,
      routeBase: cleanSlug,
      layout: layout,
      loading: loading,
    );
    return (
      content: current.copyWith(
        collections: [...current.collections, collection],
      ),
      collection: collection,
    );
  }

  static ContentV2 updateCollection(ContentV2 current, CollectionV2 updated) {
    return current.copyWith(
      collections: current.collections
          .map((c) => c.id == updated.id ? updated : c)
          .toList(),
    );
  }

  static ({ContentV2? content, CollectionV2? removed, String? error})
      deleteCollection(ContentV2 current, String collectionId) {
    final itemCount =
        current.items.where((i) => i.collectionId == collectionId).length;
    if (itemCount > 0) {
      return (
        content: null,
        removed: null,
        error: StudioLocalizations.current.isRtl
            ? 'این مجموعه هنوز $itemCount مورد دارد. ابتدا موارد آن را حذف کنید.'
            : 'This collection still contains $itemCount item(s). Remove them first.',
      );
    }

    final removed =
        current.collections.where((c) => c.id == collectionId).firstOrNull;
    final updatedPages = current.pages.map((page) {
      final filteredBlocks = page.blocks
          .where((b) =>
              !(b is CollectionViewPageBlock && b.collectionId == collectionId))
          .toList();
      return page.copyWith(blocks: filteredBlocks);
    }).toList();

    return (
      content: current.copyWith(
        collections:
            current.collections.where((c) => c.id != collectionId).toList(),
        pages: updatedPages,
      ),
      removed: removed,
      error: null,
    );
  }

  static ContentV2 addTagToCollection(
    ContentV2 current,
    String collectionId,
    String fieldId,
    String tagName,
  ) {
    final collection =
        current.collections.where((c) => c.id == collectionId).firstOrNull;
    if (collection == null) return current;
    final cleanName = tagName.trim();
    if (cleanName.isEmpty) return current;

    final slugBase = slugify(cleanName);
    final updatedFields = collection.fields.map((field) {
      if (field.id != fieldId) return field;
      if (field.categories
          .any((c) => c.name.toLowerCase() == cleanName.toLowerCase())) {
        return field;
      }
      final uniqueSlug = slugBase.isNotEmpty
          ? (field.categories.any((c) => c.slug == slugBase)
              ? '$slugBase-${field.categories.length + 1}'
              : slugBase)
          : 'tag-${field.categories.length + 1}';
      return field.copyWith(
        categories: [
          ...field.categories,
          CollectionCategory(id: newUuid(), slug: uniqueSlug, name: cleanName),
        ],
      );
    }).toList();

    return updateCollection(current, collection.copyWith(fields: updatedFields));
  }

  static ({ContentV2? content, String? error}) deleteTagFromCollection(
    ContentV2 current,
    String collectionId,
    String fieldId,
    String categoryId,
  ) {
    final collection =
        current.collections.where((c) => c.id == collectionId).firstOrNull;
    if (collection == null) {
      return (
        content: null,
        error: StudioLocalizations.current.t('collections.notFound'),
      );
    }
    final inUse = current.items.any((item) {
      if (item.collectionId != collectionId) return false;
      final val = item.values[fieldId];
      return val is List && val.contains(categoryId);
    });
    if (inUse) {
      return (
        content: null,
        error: StudioLocalizations.current.isRtl
            ? 'این برچسب در یک یا چند مورد استفاده شده است. ابتدا آن را از موارد جدا کنید.'
            : 'This tag is used by one or more items. Remove it from items first.',
      );
    }
    final updatedFields = collection.fields.map((field) {
      if (field.id != fieldId) return field;
      return field.copyWith(
        categories: field.categories.where((c) => c.id != categoryId).toList(),
      );
    }).toList();

    return (
      content:
          updateCollection(current, collection.copyWith(fields: updatedFields)),
      error: null,
    );
  }

  static ContentV2 addFieldToCollection(
    ContentV2 current,
    String collectionId,
    CollectionFieldV2 field,
  ) {
    final collection =
        current.collections.where((c) => c.id == collectionId).firstOrNull;
    if (collection == null) return current;
    return updateCollection(
      current,
      collection.copyWith(fields: [...collection.fields, field]),
    );
  }

  static ContentV2 removeFieldFromCollection(
    ContentV2 current,
    String collectionId,
    String fieldId,
  ) {
    final collection =
        current.collections.where((c) => c.id == collectionId).firstOrNull;
    if (collection == null) return current;
    final updatedCollection = collection.copyWith(
      fields: collection.fields.where((f) => f.id != fieldId).toList(),
      clearExcerptSource: collection.excerptSourceFieldId == fieldId,
    );
    final updatedItems = current.items.map((item) {
      if (item.collectionId != collectionId) return item;
      final nextValues = Map<String, dynamic>.from(item.values)..remove(fieldId);
      return item.copyWith(values: nextValues);
    }).toList();

    return current.copyWith(
      collections: current.collections
          .map((c) => c.id == collectionId ? updatedCollection : c)
          .toList(),
      items: updatedItems,
    );
  }

  static ({ContentV2 content, CollectionItemV2 item, CollectionV2 collection})
      createItem(ContentV2 current, String collectionId, {String? title}) {
    final collection =
        current.collections.firstWhere((c) => c.id == collectionId);
    final sameCount =
        current.items.where((i) => i.collectionId == collectionId).length;
    final defaultTitle = title?.trim().isNotEmpty == true
        ? title!.trim()
        : (collection.kind == 'gallery'
            ? (StudioLocalizations.current.isRtl
                ? 'تصویر ${sameCount + 1}'
                : 'Image ${sameCount + 1}')
            : (StudioLocalizations.current.isRtl
                ? 'مورد ${sameCount + 1}'
                : 'Item ${sameCount + 1}'));
    var candidateSlug = slugify(defaultTitle);
    if (candidateSlug.isEmpty) candidateSlug = 'item-${sameCount + 1}';
    if (current.items
        .any((i) => i.collectionId == collectionId && i.slug == candidateSlug)) {
      candidateSlug = '$candidateSlug-${sameCount + 1}';
    }

    final item = CollectionItemV2(
      id: newUuid(),
      collectionId: collectionId,
      slug: candidateSlug,
      published: false,
      title: collection.kind == 'gallery' ? null : defaultTitle,
      description: const DescriptionV2(source: 'auto'),
      values: defaultValuesForFields(collection.fields),
    );
    return (
      content: current.copyWith(items: [...current.items, item]),
      item: item,
      collection: collection,
    );
  }

  static ContentV2 updateItem(ContentV2 current, CollectionItemV2 updated) {
    return current.copyWith(
      items: current.items.map((i) => i.id == updated.id ? updated : i).toList(),
    );
  }

  static ({ContentV2 content, CollectionItemV2? removed}) deleteItem(
    ContentV2 current,
    String itemId,
  ) {
    final removed = current.items.where((i) => i.id == itemId).firstOrNull;
    return (
      content: current.copyWith(
        items: current.items.where((i) => i.id != itemId).toList(),
      ),
      removed: removed,
    );
  }
}
