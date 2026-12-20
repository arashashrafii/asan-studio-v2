// Issue #26 P5 (legacy migration review): pure detection of pre-phase-A
// `-<lang>` suffixed pairs, apply semantics (tags/groups/slugs/rewiring/
// enabledLanguages, atomic validation), controller integration, and the
// Settings review-dialog widget flow.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asan_studio/core/i18n/studio_localizations.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/screens/pages_screen.dart';
import 'package:asan_studio/screens/settings_screen.dart';
import 'package:asan_studio/services/ai_assistant_service.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/host_secret_store.dart';
import 'package:asan_studio/services/legacy_translation_migration.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/state/studio_controller.dart';

class _MemorySecretStore implements HostSecretStore {
  final Map<String, String> _data = {};

  @override
  Future<void> deleteSecret(String key) async => _data.remove(key);

  @override
  Future<String?> readSecret(String key) async => _data[key];

  @override
  Future<void> writeSecret(String key, String value) async =>
      _data[key] = value;
}

Future<StudioController> controllerWithContent(ContentV2 content) async {
  SharedPreferences.setMockInitialValues({});
  final store = OfflineStore();
  await store.writeOfflineContent(content);
  final mediaService = OfflineMediaService(store);
  final api = StudioApiClient(
    hugoBuilder:
        (contentJson, media, {String themeId = 'asan-starter'}) async => {
          'index.html': Uint8List.fromList(utf8.encode(contentJson)),
        },
  );
  final controller = StudioController(
    store: store,
    mediaService: mediaService,
    api: api,
    aiService: AiAssistantService(secretStore: _MemorySecretStore()),
  );
  addTearDown(controller.dispose);
  addTearDown(() => StudioLocalizations.setActive('en'));
  await controller.init();
  return controller;
}

Future<void> pumpScreen(
  WidgetTester tester,
  StudioController controller,
  Widget Function() builder,
) async {
  tester.view.physicalSize = const Size(1280, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      home: StudioLocalizationScope(
        localizations: controller.l10n,
        child: Directionality(
          textDirection: controller.l10n.textDirection,
          child: Scaffold(
            body: SingleChildScrollView(
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => builder(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _desc = DescriptionV2(source: 'manual', value: '');

PageV2 page(
  String id,
  String slug,
  String title, {
  List<PageBlockV2> blocks = const [],
  String language = '',
  String group = '',
}) => PageV2(
  id: id,
  slug: slug,
  title: title,
  published: true,
  description: _desc,
  blocks: blocks,
  language: language,
  translationGroupId: group,
);

const _field = CollectionFieldV2(id: 'fld-title', type: 'text', label: 'Title');

CollectionV2 col(
  String id,
  String slug,
  String name, {
  String? routeBase,
  String language = '',
  String group = '',
}) => CollectionV2(
  id: id,
  slug: slug,
  name: name,
  routeBase: routeBase ?? slug,
  fields: const [_field],
  language: language,
  translationGroupId: group,
);

CollectionItemV2 item(
  String id,
  String collectionId,
  String slug,
  String title, {
  String language = '',
  String group = '',
}) => CollectionItemV2(
  id: id,
  collectionId: collectionId,
  slug: slug,
  published: true,
  title: title,
  description: _desc,
  values: const {'fld-title': 'x'},
  language: language,
  translationGroupId: group,
);

ContentV2 legacySite({
  List<String> enabled = const [],
  String language = 'en',
  List<PageV2> pages = const [],
  List<CollectionV2> collections = const [],
  List<CollectionItemV2> items = const [],
}) => ContentV2(
  site: SiteConfig(name: 'S', language: language, enabledLanguages: enabled),
  pages: pages,
  collections: collections,
  items: items,
);

/// The canonical legacy fixture: home/about pages, projects collection and
/// one item, each with an `-fa` copy. Blocks deliberately cross-reference
/// the other language's records to exercise rewiring both ways.
ContentV2 basicLegacyContent() => legacySite(
  pages: [
    page(
      'page-home',
      'home',
      'Home',
      blocks: [
        const CollectionViewPageBlock(
          collectionId: 'col-projects-fa',
          itemId: 'item-sofa-fa',
          heading: 'Projects',
        ),
      ],
    ),
    page(
      'page-home-fa',
      'home-fa',
      'خانه',
      blocks: [
        const CollectionViewPageBlock(
          collectionId: 'col-projects',
          itemId: 'item-sofa',
        ),
      ],
    ),
    page('page-about', 'about', 'About'),
    page('page-about-fa', 'about-fa', 'درباره ما'),
  ],
  collections: [
    col('col-projects', 'projects', 'Projects'),
    col('col-projects-fa', 'projects-fa', 'پروژه‌ها'),
  ],
  items: [
    item('item-sofa', 'col-projects', 'sofa', 'Sofa'),
    item('item-sofa-fa', 'col-projects-fa', 'sofa-fa', 'مبل'),
  ],
);

LegacyTranslationPair pairByKey(
  LegacyMigrationDetection detection,
  String key,
) => detection.pairs.singleWhere((pair) => pair.key == key);

void main() {
  setUp(() => StudioLocalizations.setActive('en'));

  group('detection', () {
    test('paired page/collection/items are proposed unambiguously', () {
      final detection = detectLegacyTranslationPairs(basicLegacyContent());
      expect(detection.pairs, hasLength(4));
      expect(detection.pagePairs.map((p) => p.key), [
        'page:page-about-fa',
        'page:page-home-fa',
      ]);
      expect(detection.collectionPairs.map((p) => p.key), [
        'collection:col-projects-fa',
      ]);
      expect(detection.itemPairs.map((p) => p.key), ['item:item-sofa-fa']);
      for (final pair in detection.pairs) {
        expect(pair.isAmbiguous, isFalse, reason: pair.key);
        expect(pair.detectedLanguage, 'fa');
        expect(pair.candidatePrimaryIds, hasLength(1));
      }
      final about = pairByKey(detection, 'page:page-about-fa');
      expect(about.primaryId, 'page-about');
      expect(about.newSlug, 'about');
      expect(about.oldPath, '/about-fa/');
      expect(about.newPath, '/fa/about/');
      final colPair = pairByKey(detection, 'collection:col-projects-fa');
      expect(colPair.newSlug, 'projects');
      expect(colPair.newRouteBase, 'projects');
      expect(colPair.oldPath, '/projects-fa/');
      expect(colPair.newPath, '/fa/projects/');
      final itemPair = pairByKey(detection, 'item:item-sofa-fa');
      expect(itemPair.primaryId, 'item-sofa');
      expect(itemPair.newSlug, 'sofa');
      expect(itemPair.oldPath, '/projects-fa/sofa-fa/');
      expect(itemPair.newPath, '/fa/projects/sofa/');
    });

    test('unpaired suffix record without counterpart is not proposed', () {
      final content = legacySite(
        pages: [
          page('page-about', 'about', 'About'),
          page('page-about-fa', 'about-fa', 'درباره ما'),
          page('page-orphan-fa', 'orphan-fa', 'یتیم'),
        ],
      );
      final detection = detectLegacyTranslationPairs(content);
      expect(detection.pairs.map((p) => p.key), ['page:page-about-fa']);
    });

    test('already-tagged secondary is ignored', () {
      final content = legacySite(
        pages: [
          page(
            'page-about',
            'about',
            'About',
            language: 'en',
            group: 'page-about',
          ),
          page(
            'page-about-fa',
            'about-fa',
            'درباره ما',
            language: 'fa',
            group: 'page-about',
          ),
        ],
      );
      expect(detectLegacyTranslationPairs(content).pairs, isEmpty);
    });

    test('already-grouped primary blocks the proposal', () {
      final content = legacySite(
        pages: [
          page('page-about', 'about', 'About', language: 'en', group: 'g1'),
          page(
            'page-about-fa2',
            'about-fa2',
            'درباره',
            language: 'fa',
            group: 'g1',
          ),
          page('page-about-fa', 'about-fa', 'درباره ما'),
        ],
      );
      // The only slug/id base counterpart is the grouped primary, which
      // is not legacy-untagged, so nothing is proposed for about-fa.
      expect(detectLegacyTranslationPairs(content).pairs, isEmpty);
    });

    test('multiple slug candidates are ambiguous, id match preferred', () {
      final content = legacySite(
        pages: [
          page('page-about', 'about', 'About'),
          page('page-about-bis', 'about', 'About copy'),
          page('page-about-fa', 'about-fa', 'درباره ما'),
        ],
      );
      final detection = detectLegacyTranslationPairs(content);
      final pair = detection.pairs.single;
      expect(pair.isAmbiguous, isTrue);
      expect(
        pair.ambiguityReasons,
        contains(legacyAmbiguityMultipleCandidates),
      );
      expect(pair.candidatePrimaryIds, ['page-about', 'page-about-bis']);
      expect(pair.primaryId, 'page-about'); // id-base match wins
    });

    test('id/slug base disagreement is ambiguous', () {
      final content = legacySite(
        pages: [
          page('page-office', 'office', 'Office'),
          page('page-team', 'team', 'Team'),
          page('page-office-fa', 'team-fa', 'تیم'),
        ],
      );
      final pair = detectLegacyTranslationPairs(content).pairs.single;
      expect(pair.isAmbiguous, isTrue);
      expect(pair.primaryId, 'page-office');
      expect(pair.candidatePrimaryIds, ['page-office', 'page-team']);
      expect(pair.ambiguityReasons, contains(legacyAmbiguitySlugBaseMismatch));
    });

    test('suffix equal to the site default is ambiguous', () {
      final content = legacySite(
        pages: [
          page('page-about', 'about', 'About'),
          page('page-about-en', 'about-en', 'About EN'),
        ],
      );
      final pair = detectLegacyTranslationPairs(content).pairs.single;
      expect(pair.detectedLanguage, 'en');
      expect(pair.isAmbiguous, isTrue);
      expect(pair.ambiguityReasons, contains(legacyAmbiguityDetectedIsDefault));
    });

    test('item without a paired collection is not proposed', () {
      final content = legacySite(
        collections: [col('col-projects', 'projects', 'Projects')],
        items: [
          item('item-sofa', 'col-projects', 'sofa', 'Sofa'),
          item('item-sofa-fa', 'col-projects', 'sofa-fa', 'مبل'),
        ],
      );
      expect(detectLegacyTranslationPairs(content).pairs, isEmpty);
    });

    test('primary-only suffix resolves to the unique enabled tag', () {
      final content = legacySite(
        enabled: const ['en', 'pt-BR'],
        pages: [
          page('page-sobre', 'sobre', 'Sobre'),
          page('page-sobre-pt', 'sobre-pt', 'Sobre PT'),
        ],
      );
      final pair = detectLegacyTranslationPairs(content).pairs.single;
      expect(pair.detectedLanguage, 'pt-BR');
      expect(pair.isAmbiguous, isFalse);
      expect(pair.newPath, '/pt-br/sobre/');
    });

    test('chain primary (itself a legacy secondary) is marked ambiguous', () {
      final content = legacySite(
        pages: [
          page('page-about', 'about', 'About'),
          page('page-about-fa', 'about-fa', 'درباره'),
          page('page-about-fa-fa', 'about-fa-fa', 'دربارهٔ ما'),
        ],
      );
      final detection = detectLegacyTranslationPairs(content);
      final chain = pairByKey(detection, 'page:page-about-fa-fa');
      expect(chain.primaryId, 'page-about-fa');
      expect(chain.isAmbiguous, isTrue);
      expect(
        chain.ambiguityReasons,
        contains(legacyAmbiguityPrimaryIsSecondary),
      );
    });

    test('legacy JSON loads via migration-on-read and still detects', () {
      final content = ContentV2.fromJson({
        'site': {'name': 'S', 'language': 'en', 'direction': 'ltr'},
        'pages': [
          {
            'id': 'page-about',
            'slug': 'about',
            'title': 'About',
            'published': true,
            'description': {'source': 'manual', 'value': ''},
            'blocks': <dynamic>[],
          },
          {
            'id': 'page-about-fa',
            'slug': 'about-fa',
            'title': 'درباره ما',
            'published': true,
            'description': {'source': 'manual', 'value': ''},
            'blocks': <dynamic>[],
          },
        ],
        'collections': <dynamic>[],
        'items': <dynamic>[],
      });
      // Migration-on-read tags both as default-language own-group, which
      // is exactly the legacy-untagged predicate detection looks for.
      final detection = detectLegacyTranslationPairs(content);
      expect(detection.pairs, hasLength(1));
      expect(detection.pairs.single.isAmbiguous, isFalse);
      expect(detection.pairs.single.detectedLanguage, 'fa');
    });
  });

  group('apply', () {
    test('full apply: tags, groups, slugs, rewiring, enabled languages', () {
      final content = basicLegacyContent();
      final detection = detectLegacyTranslationPairs(content);
      final result = applyLegacyTranslationPairs(
        content,
        detection.pairs,
        detection.pairs.map((p) => p.key).toSet(),
      );
      expect(result.ok, isTrue, reason: '${result.issues}');
      expect(result.appliedPairs, hasLength(4));
      expect(result.addedLanguages, ['fa']);
      final next = result.content!;
      expect(validateContentV2(next), isEmpty);
      expect(next.enabledLanguages, ['en', 'fa']);

      final aboutFa = next.pages.singleWhere((p) => p.id == 'page-about-fa');
      expect(aboutFa.language, 'fa');
      expect(aboutFa.translationGroupId, 'page-about');
      expect(aboutFa.slug, 'about');
      expect(aboutFa.title, 'درباره ما'); // content unchanged

      final home = next.pages.singleWhere((p) => p.id == 'page-home');
      expect(home.language, 'en');
      expect(home.translationGroupId, 'page-home');
      final homeBlock = home.blocks.single as CollectionViewPageBlock;
      expect(homeBlock.collectionId, 'col-projects'); // rewired to en
      expect(homeBlock.itemId, 'item-sofa');
      expect(homeBlock.heading, 'Projects'); // other fields unchanged

      final homeFa = next.pages.singleWhere((p) => p.id == 'page-home-fa');
      final homeFaBlock = homeFa.blocks.single as CollectionViewPageBlock;
      expect(homeFaBlock.collectionId, 'col-projects-fa'); // rewired to fa
      expect(homeFaBlock.itemId, 'item-sofa-fa');

      final faCol = next.collections.singleWhere(
        (c) => c.id == 'col-projects-fa',
      );
      expect(faCol.language, 'fa');
      expect(faCol.translationGroupId, 'col-projects');
      expect(faCol.slug, 'projects');
      expect(faCol.routeBase, 'projects');
      expect(faCol.name, 'پروژه‌ها');

      final faItem = next.items.singleWhere((i) => i.id == 'item-sofa-fa');
      expect(faItem.language, 'fa');
      expect(faItem.translationGroupId, 'item-sofa');
      expect(faItem.slug, 'sofa');
      expect(faItem.collectionId, 'col-projects-fa');
      expect(faItem.title, 'مبل');

      // Ids never change and the input content is untouched.
      expect(next.pages.map((p) => p.id), content.pages.map((p) => p.id));
      final original = content.pages.singleWhere(
        (p) => p.id == 'page-about-fa',
      );
      expect(original.slug, 'about-fa');
      expect(original.language, '');
      expect(content.enabledLanguages, ['en']);
    });

    test('unselected pairs are untouched', () {
      final content = basicLegacyContent();
      final detection = detectLegacyTranslationPairs(content);
      final result = applyLegacyTranslationPairs(content, detection.pairs, {
        'page:page-about-fa',
      });
      expect(result.ok, isTrue, reason: '${result.issues}');
      final next = result.content!;
      final homeFa = next.pages.singleWhere((p) => p.id == 'page-home-fa');
      expect(homeFa.slug, 'home-fa');
      expect(homeFa.language, '');
      expect(homeFa.translationGroupId, '');
      final home = next.pages.singleWhere((p) => p.id == 'page-home');
      expect(home.language, '');
      final block = home.blocks.single as CollectionViewPageBlock;
      expect(block.collectionId, 'col-projects-fa'); // not rewired
      final faCol = next.collections.singleWhere(
        (c) => c.id == 'col-projects-fa',
      );
      expect(faCol.slug, 'projects-fa');
      expect(faCol.language, '');
    });

    test(
      'validation failure: existing fa variant collides, nothing applied',
      () {
        final content = legacySite(
          pages: [
            page('page-about', 'about', 'About'),
            page('page-about-fa', 'about-fa', 'درباره ما'),
            page(
              'page-about-ready',
              'about',
              'دربارهٔ آماده',
              language: 'fa',
              group: 'page-about',
            ),
          ],
        );
        final detection = detectLegacyTranslationPairs(content);
        expect(detection.pairs, hasLength(1));
        final result = applyLegacyTranslationPairs(content, detection.pairs, {
          'page:page-about-fa',
        });
        expect(result.ok, isFalse);
        expect(result.content, isNull);
        expect(result.issues, isNotEmpty);
        // Input untouched.
        expect(
          content.pages.singleWhere((p) => p.id == 'page-about-fa').slug,
          'about-fa',
        );
      },
    );

    test('confirmed item without its collection pair fails atomically', () {
      final content = basicLegacyContent();
      final detection = detectLegacyTranslationPairs(content);
      final result = applyLegacyTranslationPairs(content, detection.pairs, {
        'item:item-sofa-fa',
      });
      expect(result.ok, isFalse);
      expect(result.content, isNull);
      expect(
        result.issues.single.message,
        contains('no collection in its language'),
      );
    });

    test('empty confirmation returns the input unchanged', () {
      final content = basicLegacyContent();
      final detection = detectLegacyTranslationPairs(content);
      final result = applyLegacyTranslationPairs(
        content,
        detection.pairs,
        const {},
      );
      expect(result.ok, isTrue);
      expect(identical(result.content, content), isTrue);
      expect(result.appliedPairs, isEmpty);
    });
  });

  group('controller', () {
    test(
      'applyLegacyMigration updates content; failure writes nothing',
      () async {
        // Success path: confirm only the about page pair.
        final controller = await controllerWithContent(basicLegacyContent());
        expect(controller.legacyMigrationDetection!.hasProposals, isTrue);
        final error = controller.applyLegacyMigration({'page:page-about-fa'});
        expect(error, isNull);
        final migrated = controller.content!.pages.singleWhere(
          (p) => p.id == 'page-about-fa',
        );
        expect(migrated.language, 'fa');
        expect(migrated.slug, 'about');
        expect(controller.content!.enabledLanguages, contains('fa'));
        // Unconfirmed collection pair stays legacy.
        expect(
          controller.content!.collections
              .singleWhere((c) => c.id == 'col-projects-fa')
              .slug,
          'projects-fa',
        );

        // Failure path: collision with an existing fa variant.
        final failing = await controllerWithContent(
          legacySite(
            pages: [
              page('page-about', 'about', 'About'),
              page('page-about-fa', 'about-fa', 'درباره ما'),
              page(
                'page-about-ready',
                'about',
                'دربارهٔ آماده',
                language: 'fa',
                group: 'page-about',
              ),
            ],
          ),
        );
        final failure = failing.applyLegacyMigration({'page:page-about-fa'});
        expect(failure, isNotNull);
        expect(
          failing.content!.pages
              .singleWhere((p) => p.id == 'page-about-fa')
              .slug,
          'about-fa',
        );
        expect(failing.content!.enabledLanguages, ['en']);
      },
    );
  });

  testWidgets(
    'settings review dialog: open, ambiguous unchecked, apply, picker fa',
    (tester) async {
      final content = legacySite(
        pages: [
          ...basicLegacyContent().pages,
          page('page-office', 'office', 'Office'),
          page('page-team', 'team', 'Team'),
          page('page-office-fa', 'team-fa', 'تیم'),
        ],
        collections: basicLegacyContent().collections,
        items: basicLegacyContent().items,
      );
      final controller = await controllerWithContent(content);

      await pumpScreen(
        tester,
        controller,
        () => SettingsScreen(controller: controller),
      );
      final reviewBtn = find.byKey(
        const ValueKey('legacy_migration_review_btn'),
      );
      expect(reviewBtn, findsOneWidget);
      await tester.scrollUntilVisible(
        reviewBtn,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(reviewBtn);
      await tester.pumpAndSettle();

      expect(find.text('Link legacy translations'), findsOneWidget);
      final ambiguousTile = tester.widget<CheckboxListTile>(
        find.byKey(const ValueKey('migration_pair_page:page-office-fa')),
      );
      expect(ambiguousTile.value, isFalse); // ambiguous starts unchecked
      expect(find.text('Needs review'), findsWidgets);
      final clearTile = tester.widget<CheckboxListTile>(
        find.byKey(const ValueKey('migration_pair_page:page-about-fa')),
      );
      expect(clearTile.value, isTrue); // unambiguous starts checked

      await tester.tap(find.byKey(const ValueKey('migration_apply_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('migration_apply_btn')), findsNothing);
      expect(controller.message, contains('Linked'));
      final migrated = controller.content!.pages.singleWhere(
        (p) => p.id == 'page-about-fa',
      );
      expect(migrated.language, 'fa');
      expect(migrated.translationGroupId, 'page-about');
      expect(migrated.slug, 'about');
      expect(controller.content!.enabledLanguages, contains('fa'));
      // Ambiguous pair was not confirmed and stays untouched.
      expect(
        controller.content!.pages
            .singleWhere((p) => p.id == 'page-office-fa')
            .slug,
        'team-fa',
      );

      // The picker now lists fa variants and the pages list filters to fa.
      controller.setEditingLanguage('fa');
      await pumpScreen(
        tester,
        controller,
        () => PagesScreen(controller: controller),
      );
      expect(find.text('درباره ما'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('editing_language_picker')));
      await tester.pumpAndSettle();
      expect(find.text('فارسی'), findsWidgets);
    },
  );

  testWidgets('settings hides the review entry without proposals', (
    tester,
  ) async {
    final controller = await controllerWithContent(
      legacySite(pages: [page('page-about', 'about', 'About')]),
    );
    await pumpScreen(
      tester,
      controller,
      () => SettingsScreen(controller: controller),
    );
    expect(
      find.byKey(const ValueKey('legacy_migration_review_btn')),
      findsNothing,
    );
  });
}
