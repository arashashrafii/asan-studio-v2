import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/models/content_v2.dart';

PageV2 _page(
  String id,
  String slug, {
  String language = '',
  String group = '',
  bool published = true,
}) =>
    PageV2(
      id: id,
      slug: slug,
      title: 'Title $id',
      published: published,
      description: const DescriptionV2(source: 'manual', value: ''),
      blocks: const [],
      language: language,
      translationGroupId: group,
    );

void main() {
  group('ContentV2 models and validation', () {
    test('item language must match the resolved collection language', () {
      final content = ContentV2.fromJson({
        'site': {
          'name': 'Studio',
          'language': 'en',
          'enabledLanguages': ['en', 'fa'],
        },
        'collections': [
          {'id': 'projects', 'slug': 'projects', 'name': 'Projects'},
        ],
        'items': [
          {
            'id': 'project',
            'collectionId': 'projects',
            'slug': 'project',
            'title': 'Project',
            'published': true,
            'language': 'fa',
          },
        ],
      });

      final issues = validateContentV2(content);
      expect(issues.single.path, 'items.0.language');
      expect(
        validateContentV2(
          content.copyWith(items: [content.items.single.copyWith(language: '')]),
        ),
        isEmpty,
      );
    });

    test('slugify normalizes ASCII strings into URL-safe slugs', () {
      expect(slugify('Hello World! 2026'), 'hello-world-2026');
      expect(slugify('  --My  Project-- '), 'my-project');
    });

    test('language tag normalization, validity and direction inference', () {
      expect(normalizeLanguageTag('EN_us'), 'en-US');
      expect(normalizeLanguageTag('zh-hant-tw'), 'zh-Hant-TW');
      expect(normalizeLanguageTag(' FA '), 'fa');
      expect(normalizeLanguageTag(''), '');
      expect(isValidLanguageTag('en'), isTrue);
      expect(isValidLanguageTag('es-419'), isTrue);
      expect(isValidLanguageTag('e'), isFalse);
      expect(isValidLanguageTag('en-'), isFalse);
      expect(isValidLanguageTag('123'), isFalse);
      expect(directionForLanguage('fa'), 'rtl');
      expect(directionForLanguage('ar-EG'), 'rtl');
      expect(directionForLanguage('he'), 'rtl');
      expect(directionForLanguage('ckb'), 'rtl');
      expect(directionForLanguage('az-Arab'), 'rtl');
      expect(directionForLanguage('az-Latn'), 'ltr');
      expect(directionForLanguage('en'), 'ltr');
      expect(directionForLanguage('zh-Hant'), 'ltr');
      expect(directionForLanguage(''), 'ltr');
    });

    test('legacy single-language JSON migrates on read with stable ids', () {
      final content = ContentV2.fromJson({
        'site': {'name': 'Old', 'language': 'fa', 'direction': 'rtl'},
        'pages': [
          {
            'id': 'p1',
            'slug': 'about',
            'title': 'درباره',
            'published': true,
            'description': {'source': 'manual', 'value': ''},
            'blocks': [],
          },
        ],
        'collections': [],
        'items': [],
      });
      expect(content.site.defaultLanguage, 'fa');
      expect(content.enabledLanguages, ['fa']);
      expect(content.isMultilingual, isFalse);
      expect(content.pages.single.language, 'fa');
      expect(content.pages.single.translationGroupId, 'p1');
      // Legacy `language` is written alongside the new fields.
      final json = content.site.toJson();
      expect(json['language'], 'fa');
      expect(json['defaultLanguage'], 'fa');
      expect(json['enabledLanguages'], ['fa']);
    });

    test('new defaultLanguage field wins over legacy language on read', () {
      final site = SiteConfig.fromJson({
        'name': 'S',
        'language': 'fa',
        'defaultLanguage': 'en-US',
        'enabledLanguages': ['en-US', 'fa'],
      });
      expect(site.defaultLanguage, 'en-US');
      expect(site.effectiveEnabledLanguages, ['en-US', 'fa']);
    });

    test('bilingual variants round-trip language and group', () {
      final content = ContentV2(
        site: const SiteConfig(
          name: 'S',
          language: 'en',
          enabledLanguages: ['en', 'fa'],
        ),
        pages: [
          _page('page-about', 'about', language: 'en', group: 'page-about'),
          _page('page-about-fa', 'about',
              language: 'fa', group: 'page-about'),
        ],
      );
      final roundTrip = ContentV2.fromJson(content.toJson());
      expect(roundTrip.pages, hasLength(2));
      expect(roundTrip.pages[1].language, 'fa');
      expect(roundTrip.pages[1].translationGroupId, 'page-about');
      expect(roundTrip.enabledLanguages, ['en', 'fa']);
      expect(validateContentV2(roundTrip), isEmpty);
    });

    test('validation rejects duplicate variants and bad language config', () {
      ContentV2 build({
        List<String> enabled = const ['en', 'fa'],
        String language = 'en',
        List<PageV2> pages = const [],
      }) =>
          ContentV2(
            site: SiteConfig(
              name: 'S',
              language: language,
              enabledLanguages: enabled,
            ),
            pages: pages,
          );

      // Duplicate (group, language) variant.
      final dupIssues = validateContentV2(build(pages: [
        _page('p1', 'about', language: 'en', group: 'g1'),
        _page('p2', 'about-alt', language: 'en', group: 'g1'),
      ]));
      expect(
        dupIssues.map((i) => i.path),
        contains('pages.1.translationGroupId'),
      );

      // Same group in another language + same slug across languages is OK.
      final pairedIssues = validateContentV2(build(pages: [
        _page('p1', 'about', language: 'en', group: 'g1'),
        _page('p2', 'about', language: 'fa', group: 'g1'),
      ]));
      expect(pairedIssues, isEmpty);

      // Same slug in the same language still collides.
      final slugIssues = validateContentV2(build(pages: [
        _page('p1', 'about', language: 'en'),
        _page('p2', 'about', language: 'en'),
      ]));
      expect(slugIssues.map((i) => i.path), contains('pages.1.slug'));

      // Default language must be enabled.
      final defaultIssues = validateContentV2(
        build(enabled: ['fa'], language: 'en'),
      );
      expect(defaultIssues.map((i) => i.path),
          contains('site.enabledLanguages'));

      // Malformed tags (site and record).
      final tagIssues = validateContentV2(build(
        enabled: ['en', 'x'],
        pages: [_page('p1', 'about', language: 'not a tag')],
      ));
      final tagPaths = tagIssues.map((i) => i.path).toSet();
      expect(tagPaths, contains('site.enabledLanguages'));
      expect(tagPaths, contains('pages.0.language'));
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

    test('site links survive model edits and reject unsafe URLs', () {
      final doc = ContentV2(site: const SiteConfig(name: 'Test site', links: [
        SiteLink(label: 'Contact', handle: 'sample', url: 'https://example.test/contact', icon: 'link'),
      ]));
      final edited = doc.copyWith(site: doc.site.copyWith(name: 'Edited'));
      final roundtrip = ContentV2.fromJson(edited.toJson());
      expect(roundtrip.site.links.single.handle, 'sample');
      expect(roundtrip.site.links.single.url, 'https://example.test/contact');
      expect(validateContentV2(roundtrip), isEmpty);
      final unsafe = doc.copyWith(site: doc.site.copyWith(links: const [SiteLink(label: 'Unsafe', url: 'javascript:alert(1)')]));
      expect(validateContentV2(unsafe).map((i) => i.path), contains('site.links.0.url'));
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
