import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/models/content_v2.dart';

void main() {
  group('ContentV2 models and validation', () {
    test('slugify normalizes ASCII strings into URL-safe slugs', () {
      expect(slugify('Hello World! 2026'), 'hello-world-2026');
      expect(slugify('  --My  Project-- '), 'my-project');
    });

    test('makePresetCollection creates content and gallery schemas correctly', () {
      final contentCol = makePresetCollection(
        kind: 'content',
        name: 'پروژه‌ها',
        slug: 'projects',
        routeBase: 'projects',
        layout: 'grid',
        loading: 'show-more',
      );
      expect(contentCol.kind, 'content');
      expect(contentCol.fields.any((f) => f.type == 'text' && f.format == 'rich'), isTrue);
      expect(contentCol.excerptSourceFieldId, isNotNull);

      final galleryCol = makePresetCollection(
        kind: 'gallery',
        name: 'گالری',
        slug: 'photos',
        routeBase: 'photos',
        layout: 'masonry',
        loading: 'pagination',
      );
      expect(galleryCol.kind, 'gallery');
      expect(galleryCol.excerptSourceFieldId, isNull);
    });

    test('ContentV2 serializes and deserializes cleanly', () {
      final col = makePresetCollection(
        kind: 'content',
        name: 'آثار',
        slug: 'works',
        routeBase: 'works',
        layout: 'grid',
        loading: 'show-more',
      );
      final item = CollectionItemV2(
        id: 'item-1',
        collectionId: col.id,
        slug: 'first-work',
        published: true,
        title: 'اثر اول',
        description: const DescriptionV2(source: 'manual', value: 'توضیح کوتاه'),
        values: defaultValuesForFields(col.fields),
      );
      final original = ContentV2(
        site: const SiteConfig(name: 'استودیو نمونه', email: 'hi@example.com'),
        pages: [
          PageV2(
            id: 'p-1',
            slug: 'about',
            title: 'درباره ما',
            published: true,
            description: const DescriptionV2(source: 'manual', value: 'معرفی'),
            blocks: [
              RichTextPageBlock(
                placementId: 'blk-1',
                document: RichTextDocumentV2.empty(),
              ),
              CollectionViewPageBlock(
                placementId: 'blk-2',
                collectionId: col.id,
              ),
            ],
          ),
        ],
        collections: [col],
        items: [item],
      );

      final roundtrip = ContentV2.fromJson(original.toJson());
      expect(roundtrip.site.name, 'استودیو نمونه');
      expect(roundtrip.pages.length, 1);
      expect(roundtrip.pages.first.blocks.length, 2);
      expect(roundtrip.collections.length, 1);
      expect(roundtrip.items.first.title, 'اثر اول');
    });

    test('validateContentV2 catches reserved slugs, duplicates, and unsafe links', () {
      const col = CollectionV2(
        id: 'c1',
        slug: 'projects',
        routeBase: 'projects',
        name: 'پروژه‌ها',
        kind: 'content',
        listLayout: 'masonry', // invalid for content
        fields: [
          CollectionFieldV2(id: 'f-link', type: 'link', label: 'لینک'),
        ],
      );
      final doc = ContentV2(
        site: const SiteConfig(name: 'سایت', email: 'bad-email'),
        pages: [
          const PageV2(
            id: 'p1',
            slug: 'api', // reserved
            title: '',
            published: true,
            description: DescriptionV2(source: 'manual', value: ''),
            blocks: [],
          ),
        ],
        collections: [col],
        items: [
          CollectionItemV2(
            id: 'i1',
            collectionId: col.id,
            slug: 'Bad Slug',
            published: true,
            title: '',
            description: const DescriptionV2(source: 'auto'),
            values: const {
              'f-link': {'label': 'XSS', 'href': 'javascript:alert(1)'},
            },
          ),
        ],
      );

      final issues = validateContentV2(doc);
      final paths = issues.map((e) => e.path).toSet();
      expect(paths.contains('site.email'), isTrue);
      expect(paths.contains('pages.0.title'), isTrue);
      expect(paths.contains('pages.0.slug'), isTrue);
      expect(paths.contains('collections.0.listLayout'), isTrue);
      expect(paths.contains('items.0.slug'), isTrue);
      expect(paths.contains('items.0.title'), isTrue);
      expect(paths.contains('items.0.values.f-link'), isTrue);
    });
  });
}
