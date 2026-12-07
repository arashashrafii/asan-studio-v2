import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asan_studio/core/interfaces/studio_interfaces.dart';
import 'package:asan_studio/main.dart';
import 'package:asan_studio/models/theme_config.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/local_hugo_engine.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/services/pure_dart_zip.dart';
import 'package:asan_studio/state/studio_controller.dart';
import 'package:asan_studio/widgets/theme_settings_panel.dart';

String _validSha(Uint8List bytes) => sha256.convert(bytes).toString();

Uint8List _makeThemeZipBytes({String id = 'custom'}) => PureDartZip.encode({
  'theme.toml': utf8.encode('name = "$id"\n'),
  'layouts/index.html': utf8.encode('<html><body>{{ .Site.Title }}</body></html>'),
});

class _FakeThemeGateway implements ThemeGateway {
  ThemeStateInfo state;

  _FakeThemeGateway(this.state);

  @override
  Future<ThemeStateInfo> getThemeState() async => state;

  @override
  Future<InstalledTheme> installTheme(InstalledTheme theme) async {
    return theme.copyWith(status: 'installed');
  }

  @override
  Future<ThemeStateInfo> selectTheme(String themeId) async {
    final match = state.installedThemes.firstWhere((t) => t.id == themeId);
    state = ThemeStateInfo(
      selectedTheme: match,
      installedThemes: state.installedThemes,
      warnings: state.warnings,
      configAvailable: true,
    );
    return state;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GitHub public topic theme discovery', () {
    test(
      'discovers Corporate from topic:asan-studio-theme without requiring fork, reads default_branch theme.json, rejects invalid manifests, and dedupes IDs',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();
        final validZip = _makeThemeZipBytes(id: 'corporate');
        final validSha = _validSha(validZip);
        var forksCalled = false;

        final mockClient = MockClient((request) async {
          if (request.url.path.contains('/forks')) {
            forksCalled = true;
            return http.Response('{"message":"should not call forks"}', 500);
          }
          if (request.url.host == 'api.github.com' &&
              request.url.path == '/search/repositories') {
            expect(
              request.url.queryParameters['q'],
              contains('topic:asan-studio-theme'),
            );
            expect(request.url.queryParameters['q'], contains('is:public'));
            return http.Response(
              jsonEncode({
                'total_count': 6,
                'items': [
                  {
                    'full_name': 'arashashrafii/asan-theme-corporate',
                    'default_branch': 'release-main',
                    'fork': false,
                    'private': false,
                  },
                  {
                    'full_name': 'other/duplicate-corporate',
                    'default_branch': 'main',
                    'fork': false,
                    'private': false,
                  },
                  {
                    'full_name': 'other/incompatible-v2',
                    'default_branch': 'main',
                    'fork': false,
                    'private': false,
                  },
                  {
                    'full_name': 'other/bad-json',
                    'default_branch': 'main',
                    'fork': false,
                    'private': false,
                  },
                  {
                    'full_name': 'other/missing-sha',
                    'default_branch': 'main',
                    'fork': false,
                    'private': false,
                  },
                  {
                    'full_name': 'other/insecure-bundle',
                    'default_branch': 'main',
                    'fork': false,
                    'private': false,
                  },
                ],
              }),
              200,
            );
          }

          if (request.url.toString() ==
              'https://raw.githubusercontent.com/arashashrafii/asan-theme-corporate/release-main/theme.json') {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'id': 'corporate',
                  'name': 'Corporate',
                  'version': '2.1.0',
                  'description': 'قالب شرکتی',
                  'studioContractVersion': '1',
                  'categories': ['business', 'portfolio', 'company'],
                  'preview': 'assets/preview.png',
                  'bundle':
                      'https://github.com/arashashrafii/asan-theme-corporate/releases/download/v2.1.0/corporate.zip',
                  'bundleSha256': validSha,
                }),
              ),
              200,
              headers: const {'content-type': 'application/json; charset=utf-8'},
            );
          }

          if (request.url.toString() ==
              'https://raw.githubusercontent.com/other/duplicate-corporate/main/theme.json') {
            return http.Response(
              jsonEncode({
                'id': 'corporate',
                'name': 'Corporate Duplicate',
                'version': '9.9.9',
                'studioContractVersion': '1',
                'categories': ['business'],
                'bundle':
                    'https://github.com/other/duplicate-corporate/releases/download/v9.9.9/theme.zip',
                'bundleSha256': validSha,
              }),
              200,
            );
          }

          if (request.url.toString() ==
              'https://raw.githubusercontent.com/other/incompatible-v2/main/theme.json') {
            return http.Response(
              jsonEncode({
                'id': 'future-theme',
                'name': 'Future',
                'version': '1.0.0',
                'studioContractVersion': '2',
                'bundle': 'https://example.com/future.zip',
                'bundleSha256': validSha,
              }),
              200,
            );
          }

          if (request.url.toString() ==
              'https://raw.githubusercontent.com/other/bad-json/main/theme.json') {
            return http.Response('{broken json', 200);
          }

          if (request.url.toString() ==
              'https://raw.githubusercontent.com/other/missing-sha/main/theme.json') {
            return http.Response(
              jsonEncode({
                'id': 'no-sha',
                'name': 'No Sha',
                'version': '1.0.0',
                'studioContractVersion': '1',
                'bundle': 'https://example.com/nosha.zip',
              }),
              200,
            );
          }

          if (request.url.toString() ==
              'https://raw.githubusercontent.com/other/insecure-bundle/main/theme.json') {
            return http.Response(
              jsonEncode({
                'id': 'insecure',
                'name': 'Insecure',
                'version': '1.0.0',
                'studioContractVersion': '1',
                'bundle': 'http://example.com/insecure.zip',
                'bundleSha256': validSha,
              }),
              200,
            );
          }

          return http.Response('Not Found', 404);
        });

        final result = await discoverThemeCatalogWithStatus(
          httpClient: mockClient,
          store: store,
        );

        expect(forksCalled, isFalse);
        expect(result.fromCache, isFalse);
        expect(result.rateLimited, isFalse);
        expect(result.themes, hasLength(1));

        final corporate = result.themes.single;
        expect(corporate.id, 'corporate');
        expect(corporate.name, 'Corporate');
        expect(corporate.version, '2.1.0');
        expect(corporate.categories, ['business', 'portfolio', 'company']);
        expect(
          corporate.previewUrl,
          'https://raw.githubusercontent.com/arashashrafii/asan-theme-corporate/release-main/assets/preview.png',
        );
        expect(corporate.bundleSha256, validSha);
        expect(corporate.compatible, isTrue);

        // Verify valid catalog was persisted for offline use.
        final cachedRaw = await store.readThemeCatalog();
        expect(cachedRaw, isNotNull);
        expect(cachedRaw, contains('corporate'));
      },
    );

    test(
      'preserves last valid catalog cache on network errors and GitHub rate limits (403/429)',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();
        final sha = _validSha(_makeThemeZipBytes(id: 'corporate'));

        final onlineClient = MockClient((request) async {
          if (request.url.path == '/search/repositories') {
            return http.Response(
              jsonEncode({
                'total_count': 1,
                'items': [
                  {
                    'full_name': 'arashashrafii/asan-theme-corporate',
                    'default_branch': 'main',
                    'private': false,
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'id': 'corporate',
              'name': 'Corporate',
              'version': '1.2.0',
              'studioContractVersion': '1',
              'categories': ['business'],
              'bundle': 'https://example.com/corporate.zip',
              'bundleSha256': sha,
            }),
            200,
          );
        });

        final initial = await discoverThemeCatalogWithStatus(
          httpClient: onlineClient,
          store: store,
        );
        expect(initial.themes, hasLength(1));

        // 1. Network error fallback
        final offlineClient = MockClient(
          (_) async => throw const SocketException('Network unreachable'),
        );
        final offlineResult = await discoverThemeCatalogWithStatus(
          httpClient: offlineClient,
          store: store,
        );
        expect(offlineResult.fromCache, isTrue);
        expect(offlineResult.rateLimited, isFalse);
        expect(offlineResult.warning, isNotNull);
        expect(offlineResult.themes, hasLength(1));
        expect(offlineResult.themes.first.id, 'corporate');
        expect(offlineResult.themes.first.version, '1.2.0');

        // 2. GitHub 403 rate limit fallback
        final rateLimit403Client = MockClient(
          (_) async => http.Response(
            '{"message":"API rate limit exceeded"}',
            403,
            headers: const {'x-ratelimit-remaining': '0'},
          ),
        );
        final rateLimitResult = await discoverThemeCatalogWithStatus(
          httpClient: rateLimit403Client,
          store: store,
        );
        expect(rateLimitResult.fromCache, isTrue);
        expect(rateLimitResult.rateLimited, isTrue);
        expect(rateLimitResult.warning, contains('GitHub'));
        expect(rateLimitResult.themes, hasLength(1));
        expect(rateLimitResult.themes.first.id, 'corporate');

        // 3. GitHub 429 rate limit fallback
        final rateLimit429Client = MockClient(
          (_) async => http.Response('Too Many Requests', 429),
        );
        final rateLimit429Result = await discoverThemeCatalogWithStatus(
          httpClient: rateLimit429Client,
          store: store,
        );
        expect(rateLimit429Result.fromCache, isTrue);
        expect(rateLimit429Result.rateLimited, isTrue);
        expect(rateLimit429Result.themes, hasLength(1));
      },
    );
  });

  group('Package verification, Hugo compatibility check, and rollback', () {
    test(
      'rejects bad SHA-256 and Hugo build failures without changing active theme or site content',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();
        final mediaService = OfflineMediaService(store);
        final zipBytes = _makeThemeZipBytes(id: 'editorial');
        final goodSha = _validSha(zipBytes);
        final wrongSha = 'a' * 64;

        var hugoShouldFail = false;
        final mockHttp = MockClient((request) async {
          if (request.url.toString() == 'https://example.com/editorial.zip') {
            return http.Response.bytes(zipBytes, 200);
          }
          throw const SocketException('Offline');
        });

        final api = StudioApiClient(
          httpClient: mockHttp,
          store: store,
          localThemeLister: () async => const [bundledAtelierTheme],
          hugoBuilder: (contentJson, media, {String themeId = 'atelier'}) async {
            if (hugoShouldFail || themeId == 'broken-hugo') {
              return null;
            }
            return {
              'index.html': Uint8List.fromList(
                utf8.encode('<html><body>$themeId</body></html>'),
              ),
            };
          },
        );

        final controller = StudioController(
          store: store,
          mediaService: mediaService,
          api: api,
        );
        await controller.init();
        await controller.initializeSite('new-site', siteName: 'سایت آزمایشی');
        controller.createPage(title: 'صفحه نخست من', slug: 'home-custom');
        expect(await controller.saveContent(), isTrue);
        final originalContentJson = jsonEncode(controller.content!.toJson());

        // 1. Wrong SHA-256 fails before Hugo or persistence.
        final badHashTheme = InstalledTheme(
          id: 'editorial',
          name: 'Editorial',
          version: '1.0.0',
          categories: const ['editorial'],
          bundleUrl: 'https://example.com/editorial.zip',
          bundleSha256: wrongSha,
          compatible: true,
          status: 'available',
        );
        await expectLater(
          api.installTheme(badHashTheme),
          throwsA(isA<ApiException>()),
        );
        expect(await store.readInstalledThemeBundle('editorial'), isNull);
        expect(controller.selectedTheme.id, 'atelier');

        // 2. Valid SHA-256, but Hugo engine rejects the theme -> bundle unregistered, active theme + content preserved.
        hugoShouldFail = true;
        final validHashTheme = badHashTheme.copyWith(
          bundleSha256: goodSha,
        );
        await expectLater(
          api.installTheme(validHashTheme),
          throwsA(isA<ApiException>()),
        );
        expect(await store.readInstalledThemeBundle('editorial'), isNull);
        expect(hasRegisteredLocalThemeBundle('editorial'), isFalse);
        expect(controller.selectedTheme.id, 'atelier');
        expect(
          jsonEncode(controller.content!.toJson()),
          originalContentJson,
        );

        // 3. Passing Hugo build installs cleanly, persists bundle, and switching preserves site content.
        hugoShouldFail = false;
        final installed = await api.installTheme(validHashTheme);
        expect(installed.status, 'installed');
        expect(await store.readInstalledThemeBundle('editorial'), isNotNull);
        expect(hasRegisteredLocalThemeBundle('editorial'), isTrue);

        // Cache editorial in catalog so selectTheme can find it
        await store.writeThemeCatalog(jsonEncode([installed.toJson()]));
        final selectedState = await controller.selectTheme('editorial');
        expect(selectedState.selectedTheme.id, 'editorial');
        expect(controller.selectedTheme.id, 'editorial');
        expect(
          jsonEncode(controller.content!.toJson()),
          originalContentJson,
        );
      },
    );

    test(
      'validates Hugo directory structure standard (hugo.toml, config/, layouts/, assets/, data/, i18n/, static/) and rejects archives missing layouts',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();

        final invalidStructureZip = PureDartZip.encode({
          'README.md': utf8.encode('Not a hugo theme'),
          'index.html': utf8.encode('<html></html>'),
        });
        final invalidSha = _validSha(invalidStructureZip);

        final standardHugoZip = PureDartZip.encode({
          'hugo.toml': utf8.encode("baseURL = '/'\n"),
          'layouts/baseof.html': utf8.encode('<html>{{ block "main" . }}{{ end }}</html>'),
          'layouts/home.html': utf8.encode('{{ define "main" }}Home{{ end }}'),
          'archetypes/default.md': utf8.encode('---\ntitle: ""\n---\n'),
          'assets/css/main.css': utf8.encode('body{}'),
          'data/nav.json': utf8.encode('[]'),
          'i18n/fa.toml': utf8.encode('[home]\nother = "خانه"\n'),
          'static/favicon.ico': utf8.encode('ico'),
        });
        final standardSha = _validSha(standardHugoZip);

        final mockHttp = MockClient((request) async {
          if (request.url.toString() == 'https://example.com/bad-structure.zip') {
            return http.Response.bytes(invalidStructureZip, 200);
          }
          if (request.url.toString() == 'https://example.com/standard-hugo.zip') {
            return http.Response.bytes(standardHugoZip, 200);
          }
          return http.Response('Not Found', 404);
        });

        final api = StudioApiClient(
          httpClient: mockHttp,
          store: store,
          localThemeLister: () async => const [bundledAtelierTheme],
          hugoBuilder: (contentJson, media, {String themeId = 'atelier'}) async => {
            'index.html': Uint8List.fromList(utf8.encode('<html>$themeId</html>')),
          },
        );

        await expectLater(
          api.installTheme(
            InstalledTheme(
              id: 'bad-structure',
              name: 'Bad Structure',
              version: '1.0.0',
              bundleUrl: 'https://example.com/bad-structure.zip',
              bundleSha256: invalidSha,
              compatible: true,
              status: 'available',
            ),
          ),
          throwsA(isA<ApiException>()),
        );
        expect(await store.readInstalledThemeBundle('bad-structure'), isNull);

        final installed = await api.installTheme(
          InstalledTheme(
            id: 'standard-hugo',
            name: 'Standard Hugo',
            version: '1.0.0',
            categories: const ['editorial', 'minimal'],
            bundleUrl: 'https://example.com/standard-hugo.zip',
            bundleSha256: standardSha,
            compatible: true,
            status: 'available',
          ),
        );
        expect(installed.status, 'installed');
      },
    );

    test(
      'first launch Atelier works completely offline with no network',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();
        final mediaService = OfflineMediaService(store);
        final offlineApi = StudioApiClient(
          httpClient: MockClient(
            (_) async => throw const SocketException('No internet'),
          ),
          store: store,
          localThemeLister: () async => const [bundledAtelierTheme],
        );
        final controller = StudioController(
          store: store,
          mediaService: mediaService,
          api: offlineApi,
        );

        await controller.init();
        expect(controller.needsSetup, isTrue);
        expect(controller.selectedTheme.id, 'atelier');
        expect(
          controller.installedThemes.map((t) => t.id),
          contains('atelier'),
        );
      },
    );
  });

  group('ThemeSettingsPanel pagination & multi-category filtering', () {
    List<InstalledTheme> buildCatalog(int count) {
      return List.generate(count, (i) {
        final idx = (i + 1).toString().padLeft(2, '0');
        final cats = switch (i) {
          0 => const ['portfolio'],
          21 => const ['business', 'editorial'],
          _ => const ['minimal', 'blog'],
        };
        return InstalledTheme(
          id: 'theme-$idx',
          name: 'Theme $idx',
          version: '1.$i.0',
          description: 'Description $idx',
          categories: cats,
          previewUrl: 'https://example.com/previews/$idx.png',
          bundleUrl: 'https://example.com/bundles/$idx.zip',
          bundleSha256: 'b' * 64,
          compatible: true,
          status: i == 0 ? 'installed' : 'available',
        );
      });
    }

    testWidgets(
      'loads 10 themes initially, loads 10 more on scroll, and filters across all results with multi-category support',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();
        final themes = buildCatalog(25);
        final gateway = _FakeThemeGateway(
          ThemeStateInfo(
            selectedTheme: themes.first,
            installedThemes: themes,
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ThemeSettingsPanel(
                  themeGateway: gateway,
                  themeStorage: store,
                  serverAvailable: false,
                  activeThemeId: themes.first.id,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initial page renders only the first 10 themes (+ 1 load-more footer).
        int currentListItemCount() {
          final listView = tester.widget<ListView>(
            find.descendant(
              of: find.byType(ThemeSettingsPanel),
              matching: find.byType(ListView),
            ),
          );
          final delegate =
              listView.childrenDelegate as SliverChildBuilderDelegate;
          return delegate.childCount ?? 0;
        }

        expect(currentListItemCount(), 11);
        expect(find.text('Theme 01'), findsOneWidget);
        expect(find.text('Theme 11'), findsNothing);

        // Scroll down to trigger loading 10 more (total 20 + 1 footer = 21).
        final listFinder = find.descendant(
          of: find.byType(ThemeSettingsPanel),
          matching: find.byType(ListView),
        );
        await tester.drag(listFinder, const Offset(0, -1400));
        await tester.pumpAndSettle();

        expect(currentListItemCount(), 21);
        expect(find.text('Theme 10'), findsOneWidget);
        expect(find.text('Theme 21'), findsNothing);

        // Scroll again to load remaining 5 (total 25, no footer).
        await tester.drag(listFinder, const Offset(0, -1800));
        await tester.pumpAndSettle();
        expect(currentListItemCount(), 25);
        await tester.drag(listFinder, const Offset(0, -1800));
        await tester.pumpAndSettle();
        expect(find.text('Theme 25'), findsOneWidget);

        // Category filter searches ALL 25 results regardless of 10-item paging!
        // Reset first by searching or directly opening category dropdown while on fresh load.
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('editorial').last);
        await tester.pumpAndSettle();

        expect(find.text('Theme 22'), findsOneWidget);
        expect(find.text('Theme 01'), findsNothing);

        // Reset category to All and test search across all 25 themes (Theme 24 at index 23).
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All').last);
        await tester.pumpAndSettle();

        expect(find.text('Theme 24'), findsNothing); // reset to first 10
        await tester.enterText(find.byType(TextField).first, 'Theme 24');
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(ListView),
            matching: find.text('Theme 24'),
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('SetupScreen offline boot', () {
    testWidgets('shows Atelier on first offline boot and creates site', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final store = OfflineStore();
      final mediaService = OfflineMediaService(store);
      final api = StudioApiClient(
        httpClient: MockClient(
          (_) async => throw const SocketException('Offline'),
        ),
        store: store,
        localThemeLister: () async => const [bundledAtelierTheme],
      );
      final controller = StudioController(
        store: store,
        mediaService: mediaService,
        api: api,
      );
      await controller.init();

      await tester.pumpWidget(StudioAdminApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('Atelier'), findsOneWidget);
    });
  });
}
