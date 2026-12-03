import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/services/content_mutations.dart';

void main() {
  test('createPage deduplicates slugs and preserves immutability', () {
    final initial = ContentV2.empty();
    final first = ContentMutations.createPage(initial, title: 'درباره', slug: 'about');
    final second = ContentMutations.createPage(
      first.content,
      title: 'درباره ۲',
      slug: 'about',
    );

    expect(initial.pages, isEmpty);
    expect(first.page.slug, 'about');
    expect(second.page.slug, 'about-2');
    expect(second.content.pages.length, 2);
  });

  test('deleteCollection blocks removal while items exist and cleans references once empty', () {
    final initial = ContentV2.empty();
    final colResult = ContentMutations.createCollection(
      initial,
      name: 'پروژه‌ها',
      slug: 'projects',
      kind: 'content',
      layout: 'grid',
      loading: 'show-more',
    );
    final itemResult = ContentMutations.createItem(
      colResult.content,
      colResult.collection.id,
      title: 'پروژه اول',
    );

    final blocked = ContentMutations.deleteCollection(
      itemResult.content,
      colResult.collection.id,
    );
    expect(blocked.error, isNotNull);
    expect(blocked.content, isNull);

    final afterItemDelete = ContentMutations.deleteItem(
      itemResult.content,
      itemResult.item.id,
    );
    final cleared = ContentMutations.deleteCollection(
      afterItemDelete.content,
      colResult.collection.id,
    );
    expect(cleared.error, isNull);
    expect(cleared.content?.collections, isEmpty);
  });

  test('addTagToCollection and deleteTagFromCollection enforce in-use guard', () {
    final initial = ContentV2.empty();
    final colResult = ContentMutations.createCollection(
      initial,
      name: 'مقالات',
      slug: 'posts',
      kind: 'content',
      layout: 'grid',
      loading: 'show-more',
    );
    final catField = colResult.collection.fields
        .firstWhere((f) => f.type == 'category');

    final withTag = ContentMutations.addTagToCollection(
      colResult.content,
      colResult.collection.id,
      catField.id,
      'معماری',
    );
    final updatedCatField = withTag.collections.first.fields
        .firstWhere((f) => f.id == catField.id);
    expect(updatedCatField.categories.length, 1);
    final categoryId = updatedCatField.categories.first.id;

    final itemResult = ContentMutations.createItem(
      withTag,
      colResult.collection.id,
      title: 'نمونه',
    );
    final linked = ContentMutations.updateItem(
      itemResult.content,
      itemResult.item.copyWith(
        values: {
          ...itemResult.item.values,
          catField.id: [categoryId],
        },
      ),
    );

    final blocked = ContentMutations.deleteTagFromCollection(
      linked,
      colResult.collection.id,
      catField.id,
      categoryId,
    );
    expect(blocked.error, isNotNull);

    final unlinked = ContentMutations.updateItem(
      linked,
      itemResult.item.copyWith(
        values: {
          ...itemResult.item.values,
          catField.id: <String>[],
        },
      ),
    );
    final removed = ContentMutations.deleteTagFromCollection(
      unlinked,
      colResult.collection.id,
      catField.id,
      categoryId,
    );
    expect(removed.error, isNull);
    expect(
      removed.content!.collections.first.fields
          .firstWhere((f) => f.id == catField.id)
          .categories,
      isEmpty,
    );
  });
}
