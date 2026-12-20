// Issue #26 P3 (settings + editors): editing-language resolution and
// picker override, content-language settings rules, list filtering,
// missing-translation badges and the create-translation flow, and
// localization of the P1 validation messages.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asan_studio/core/i18n/studio_localizations.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/screens/collection_items_screen.dart';
import 'package:asan_studio/screens/collections_screen.dart';
import 'package:asan_studio/screens/pages_screen.dart';
import 'package:asan_studio/screens/settings_screen.dart';
import 'package:asan_studio/services/ai_assistant_service.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/host_secret_store.dart';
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

Future<StudioController> createTestController() async {
  SharedPreferences.setMockInitialValues({});
  final store = OfflineStore();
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
  await controller.initializeSite('new-site');
  return controller;
}

void enableEnFa(StudioController controller) {
  final error = controller.updateContentLanguages(
    enabledLanguages: ['en', 'fa'],
  );
  expect(error, isNull);
  expect(controller.content!.enabledLanguages, ['en', 'fa']);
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

void main() {
  group('editing-language resolution (Option C)', () {
    test('pure resolver: UI locale if enabled, else site default', () {
      expect(
        resolveEditingLanguageFor(
          uiLocale: 'fa',
          enabledLanguages: const ['en', 'fa'],
          defaultLanguage: 'en',
        ),
        'fa',
      );
      expect(
        resolveEditingLanguageFor(
          uiLocale: 'ar',
          enabledLanguages: const ['en', 'fa'],
          defaultLanguage: 'en',
        ),
        'en',
      );
      expect(
        resolveEditingLanguageFor(
          uiLocale: 'ar',
          enabledLanguages: const ['en', 'fa'],
          defaultLanguage: 'fa',
        ),
        'fa',
      );
      // Primary-subtag match: UI en resolves to enabled en-US.
      expect(
        resolveEditingLanguageFor(
          uiLocale: 'en',
          enabledLanguages: const ['en-US', 'fa'],
          defaultLanguage: 'en-US',
        ),
        'en-US',
      );
      // Manual override wins over the UI locale; a non-enabled override
      // is ignored.
      expect(
        resolveEditingLanguageFor(
          uiLocale: 'en',
          enabledLanguages: const ['en', 'fa'],
          defaultLanguage: 'en',
          override: 'fa',
        ),
        'fa',
      );
      expect(
        resolveEditingLanguageFor(
          uiLocale: 'fa',
          enabledLanguages: const ['en', 'fa'],
          defaultLanguage: 'en',
          override: 'de',
        ),
        'fa',
      );
    });

    test(
      'controller: follows UI locale, manual override persists across '
      'locale switches',
      () async {
        final controller = await createTestController();
        enableEnFa(controller);
        expect(controller.editingLanguage, 'en');

        await controller.setLocale('fa');
        expect(controller.editingLanguage, 'fa');

        await controller.setLocale('ar');
        expect(controller.editingLanguage, 'en'); // site default

        controller.setEditingLanguage('fa');
        expect(controller.hasEditingLanguageOverride, isTrue);
        await controller.setLocale('en');
        expect(controller.editingLanguage, 'fa'); // override persists

        controller.setEditingLanguage(null);
        expect(controller.hasEditingLanguageOverride, isFalse);
        expect(controller.editingLanguage, 'en');

        // Non-enabled tags are ignored by the picker setter.
        controller.setEditingLanguage('de');
        expect(controller.hasEditingLanguageOverride, isFalse);
      },
    );
  });

  group('content-language settings rules', () {
    test('default stays enabled; disabling a language in use is blocked', () async {
      final controller = await createTestController();
      enableEnFa(controller);
      final page = controller.createPage(title: 'About', slug: 'about');

      // Removing the default language is blocked.
      var error = controller.updateContentLanguages(
        enabledLanguages: const ['fa'],
      );
      expect(error, isNotNull);
      expect(controller.content!.enabledLanguages, containsAll(['en', 'fa']));
      expect(
        controller.content!.enabledLanguages,
        contains(controller.content!.defaultLanguage),
      );

      // Disabling a language without records works.
      error = controller.updateContentLanguages(enabledLanguages: const ['en']);
      expect(error, isNull);
      expect(controller.content!.enabledLanguages, ['en']);

      // Re-enable fa and create a fa variant, then disabling is blocked.
      enableEnFa(controller);
      controller.setEditingLanguage('fa');
      expect(controller.createPageTranslation(page.id), isNotNull);
      error = controller.updateContentLanguages(enabledLanguages: const ['en']);
      expect(error, isNotNull);
      expect(error, contains('fa'));
      expect(controller.content!.enabledLanguages, containsAll(['en', 'fa']));

      // Changing the default keeps default in enabled and never
      // renames/re-slugs existing records.
      error = controller.updateContentLanguages(
        defaultLanguage: 'fa',
        enabledLanguages: const ['en', 'fa'],
      );
      expect(error, isNull);
      expect(controller.content!.defaultLanguage, 'fa');
      expect(
        controller.content!.enabledLanguages,
        contains(controller.content!.defaultLanguage),
      );
      final source = controller.findPage(page.id)!;
      expect(source.slug, 'about');
      expect(source.title, 'About');
    });
  });

  group('create-translation flows', () {
    test('page: empty variant, same group, source untouched, no duplicate', () async {
      final controller = await createTestController();
      enableEnFa(controller);
      final page = controller.createPage(title: 'About', slug: 'about');
      controller.setEditingLanguage('fa');

      final created = controller.createPageTranslation(page.id);
      expect(created, isNotNull);
      expect(created!.language, 'fa');
      expect(
        created.translationGroupId,
        page.resolvedTranslationGroupId,
      );
      expect(created.slug, 'about'); // copied as editable draft
      expect(created.title, '');
      expect(created.published, isFalse);
      final block = created.blocks.single as RichTextPageBlock;
      expect(richTextToPlainText(block.document).trim(), isEmpty);

      final source = controller.findPage(page.id)!;
      expect(source.title, 'About');
      expect(controller.content!.pages, hasLength(2));

      // Duplicate (group, language) is impossible via the UI.
      expect(controller.createPageTranslation(page.id), isNull);
      expect(controller.createPageTranslation('missing-id'), isNull);

      // Editors resolving the group land on the editing variant.
      expect(controller.resolvePageForEditing(page.id)!.id, created.id);
    });

    test('collection + item: shared field ids, item needs collection variant first', () async {
      final controller = await createTestController();
      enableEnFa(controller);
      final collection = controller.createCollection(
        name: 'Projects',
        slug: 'projects',
        kind: 'content',
        layout: 'grid',
        loading: 'show-more',
      );
      final item = controller.createItem(collection.id, title: 'First');
      controller.setEditingLanguage('fa');

      // Item translation is impossible before the collection variant.
      expect(controller.createItemTranslation(item.id), isNull);

      final faCollection = controller.createCollectionTranslation(collection.id);
      expect(faCollection, isNotNull);
      expect(faCollection!.language, 'fa');
      expect(
        faCollection.translationGroupId,
        collection.resolvedTranslationGroupId,
      );
      expect(faCollection.name, '');
      expect(faCollection.slug, 'projects');
      expect(
        faCollection.fields.map((f) => f.id),
        collection.fields.map((f) => f.id),
      );
      expect(faCollection.fields.every((f) => f.label.isEmpty), isTrue);
      expect(controller.createCollectionTranslation(collection.id), isNull);

      final faItem = controller.createItemTranslation(item.id);
      expect(faItem, isNotNull);
      expect(faItem!.language, 'fa');
      expect(faItem.collectionId, faCollection.id);
      expect(faItem.translationGroupId, item.resolvedTranslationGroupId);
      expect(faItem.slug, item.slug);
      expect(faItem.title, '');
      expect(
        faItem.values.keys,
        collection.fields.map((f) => f.id),
      );
      expect(controller.createItemTranslation(item.id), isNull);

      expect(controller.findItem(item.id)!.title, 'First'); // source intact
      expect(
        controller.resolveCollectionForEditing(collection.id)!.id,
        faCollection.id,
      );
      expect(controller.resolveItemForEditing(item.id)!.id, faItem.id);
    });

    test('new records are tagged with the editing language', () async {
      final controller = await createTestController();
      enableEnFa(controller);
      controller.setEditingLanguage('fa');

      final page = controller.createPage(title: 'سلام', slug: 'salam');
      expect(page.language, 'fa');

      final collection = controller.createCollection(
        name: 'پروژه‌ها',
        slug: 'projects-fa',
        kind: 'content',
        layout: 'grid',
        loading: 'show-more',
      );
      expect(collection.language, 'fa');

      final item = controller.createItem(collection.id, title: 'مورد');
      expect(item.language, 'fa');
      expect(item.collectionId, collection.id);
    });
  });

  group('validation messages are localized', () {
    test('duplicate-variant message follows the active locale', () {
      ContentV2 build() => ContentV2(
        site: const SiteConfig(
          name: 'S',
          language: 'en',
          enabledLanguages: ['en', 'fa'],
        ),
        pages: [
          PageV2(
            id: 'p1',
            slug: 'about',
            title: 'About',
            published: true,
            description: const DescriptionV2(source: 'manual', value: ''),
            blocks: const [],
            language: 'en',
            translationGroupId: 'g1',
          ),
          PageV2(
            id: 'p2',
            slug: 'about-fa',
            title: 'درباره',
            published: true,
            description: const DescriptionV2(source: 'manual', value: ''),
            blocks: const [],
            language: 'en',
            translationGroupId: 'g1',
          ),
        ],
      );

      StudioLocalizations.setActive('en');
      final enIssue = validateContentV2(build()).singleWhere(
        (i) => i.path.contains('translationGroupId'),
      );
      expect(
        enIssue.message,
        StudioLocalizations.current.tf('val.duplicateVariant', {
          'group': 'g1',
          'language': 'en',
        }),
      );
      expect(enIssue.message, contains('Duplicate variant'));

      StudioLocalizations.setActive('fa');
      final faIssue = validateContentV2(build()).singleWhere(
        (i) => i.path.contains('translationGroupId'),
      );
      expect(faIssue.message, isNot(enIssue.message));
      expect(faIssue.message, contains('تکراری'));
    });
  });

  testWidgets(
    'pages list: filtering by editing language, missing badge, create flow',
    (tester) async {
      final controller = await createTestController();
      enableEnFa(controller);
      final page = controller.createPage(title: 'About', slug: 'about');
      controller.setEditingLanguage('fa');

      await pumpScreen(tester, controller, () => PagesScreen(controller: controller));

      // Only the en representative shows, flagged as missing fa.
      expect(find.text('About'), findsOneWidget);
      expect(find.text('Missing translation: fa'), findsOneWidget);
      final createKey = ValueKey(
        'create_page_translation_${page.resolvedTranslationGroupId}',
      );
      expect(find.byKey(createKey), findsOneWidget);

      await tester.tap(find.byKey(createKey));
      await tester.pumpAndSettle();

      final faPage = controller.content!.pages.singleWhere(
        (p) => p.language == 'fa',
      );
      expect(faPage.title, '');
      expect(controller.findPage(page.id)!.title, 'About'); // source intact
      // The create action opens the new variant's editor directly.
      expect(controller.currentRoute, 'page:${faPage.id}');

      controller.updatePage(faPage.copyWith(title: 'درباره ما'));
      await tester.pumpAndSettle();
      expect(find.text('درباره ما'), findsOneWidget);
      expect(find.text('About'), findsNothing);
      expect(find.text('Missing translation: fa'), findsNothing);
    },
  );

  testWidgets('picker override changes editing language only', (tester) async {
    final controller = await createTestController();
    enableEnFa(controller);
    controller.createPage(title: 'About', slug: 'about');
    controller.setEditingLanguage('fa');
    expect(controller.editingLanguage, 'fa');

    await pumpScreen(tester, controller, () => PagesScreen(controller: controller));
    expect(find.text('Missing translation: fa'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('editing_language_picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();

    expect(controller.editingLanguage, 'en');
    expect(controller.localeCode, 'en'); // dashboard chrome unchanged
    expect(controller.hasEditingLanguageOverride, isTrue);
    expect(find.text('Missing translation: fa'), findsNothing);
  });

  testWidgets(
    'collections + items lists: missing collection, then missing item',
    (tester) async {
      final controller = await createTestController();
      enableEnFa(controller);
      final collection = controller.createCollection(
        name: 'Projects',
        slug: 'projects',
        kind: 'content',
        layout: 'grid',
        loading: 'show-more',
      );
      final item = controller.createItem(collection.id, title: 'First');
      controller.setEditingLanguage('fa');

      // Collections list shows the en representative with a fa badge.
      await pumpScreen(
        tester,
        controller,
        () => CollectionsScreen(controller: controller),
      );
      expect(find.text('Projects'), findsOneWidget);
      expect(find.text('Missing translation: fa'), findsOneWidget);

      // Items list: collection variant missing first.
      await pumpScreen(
        tester,
        controller,
        () => CollectionItemsScreen(controller: controller, collectionId: collection.id),
      );
      expect(find.text('Missing translation: fa'), findsOneWidget);
      await tester.tap(
        find.byKey(
          ValueKey(
            'create_collection_translation_${collection.resolvedTranslationGroupId}',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final faCollection = controller.content!.collections.singleWhere(
        (c) => c.language == 'fa',
      );
      // Now the item row reports its own missing fa translation.
      expect(find.text('First'), findsOneWidget);
      await tester.tap(
        find.byKey(
          ValueKey(
            'create_item_translation_${item.resolvedTranslationGroupId}',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final faItem = controller.content!.items.singleWhere(
        (i) => i.language == 'fa',
      );
      expect(faItem.collectionId, faCollection.id);
      expect(faItem.slug, item.slug);
      expect(controller.findItem(item.id)!.title, 'First'); // source intact
    },
  );

  // Note: pumping PageEditorScreen standalone overflows the Quill
  // toolbar in an unbounded scroll view, so editor variant resolution
  // is asserted via resolve*ForEditing in the unit tests above, and
  // the create-translation navigation target is asserted below.

  testWidgets(
    'settings: disabling a language with records is blocked in the UI',
    (tester) async {
      final controller = await createTestController();
      enableEnFa(controller);
      final page = controller.createPage(title: 'About', slug: 'about');
      controller.setEditingLanguage('fa');
      expect(controller.createPageTranslation(page.id), isNotNull);
      controller.setEditingLanguage(null);

      await pumpScreen(
        tester,
        controller,
        () => SettingsScreen(controller: controller),
      );
      final chip = find.byKey(const ValueKey('content_lang_chip_fa'));
      await tester.scrollUntilVisible(
        chip,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();

      expect(controller.content!.enabledLanguages, containsAll(['en', 'fa']));
      expect(find.textContaining('Cannot disable fa'), findsOneWidget);
    },
  );
}
