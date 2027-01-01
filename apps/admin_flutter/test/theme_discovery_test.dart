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
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/models/theme_config.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/github_pages_publisher.dart';
import 'package:asan_studio/services/host_secret_store.dart';
import 'package:asan_studio/services/local_hugo_engine.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/services/pure_dart_zip.dart';
import 'package:asan_studio/state/publishing_controller.dart';
import 'package:asan_studio/state/studio_controller.dart';
import 'package:asan_studio/widgets/theme_settings_panel.dart';

class _InMemorySecretStore implements HostSecretStore {
  final Map<String, String> _values = {};

  @override
  Future<void> deleteSecret(String key) async => _values.remove(key);

  @override
  Future<String?> readSecret(String key) async => _values[key];

  @override
  Future<void> writeSecret(String key, String value) async =>
      _values[key] = value;
}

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
      'omits retired embedded themes while preserving AsanStarter and installs',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();
        final installedAtelier = const InstalledTheme(
          id: 'atelier',
          name: 'Atelier',
          version: '1.0.0',
          bundleUrl: 'github://arashashrafii/atelier',
        );
        await store.writeCustomThemes([installedAtelier]);
        await store.writeInstalledThemeBundle(
          'atelier',
          base64Encode(_makeThemeZipBytes(id: 'atelier')),
        );

        final api = StudioApiClient(
          httpClient: MockClient((request) async {
            expect(
              request.url.queryParameters['q'],
              'topic:asan-studio-theme is:public',
            );
            return http.Response(jsonEncode({'total_count': 0, 'items': []}), 200);
          }),
          store: store,
          localThemeLister: () async => const [
            InstalledTheme(id: 'atelier', name: 'Atelier', version: '1.0.0'),
            InstalledTheme(id: 'corporate', name: 'Corporate', version: '1.0.0'),
            bundledAsanStarterTheme,
          ],
        );

        final state = await api.getThemeState();
        expect(state.installedThemes.map((theme) => theme.id), [
          'asan-starter',
          'atelier',
        ]);
        expect(state.installedThemes.last.status, 'installed');
      },
    );

    test(
      'discovers themes from topic:asan-studio-theme without requiring fork, excludes deleted corporate theme, rejects invalid manifests, and dedupes IDs',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();
        final validZip = _makeThemeZipBytes(id: 'editorial');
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
                'total_count': 7,
                'items': [
                  {
                    'full_name': 'arashashrafii/asan-theme-editorial',
                    'default_branch': 'release-main',
                    'fork': false,
                    'private': false,
                  },
                  {
                    'full_name': 'arashashrafii/asan-theme-corporate',
                    'default_branch': 'main',
                    'fork': false,
                    'private': false,
                  },
                  {
                    'full_name': 'other/duplicate-editorial',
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
              'https://raw.githubusercontent.com/arashashrafii/asan-theme-editorial/release-main/theme.json') {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'id': 'editorial',
                  'name': 'Editorial',
                  'version': '2.1.0',
                  'description': 'قالب تحریریه',
                  'studioContractVersion': '1',
                  'categories': ['editorial', 'portfolio', 'writing'],
                  'preview': 'assets/preview.png',
                  'bundle':
                      'https://github.com/arashashrafii/asan-theme-editorial/releases/download/v2.1.0/editorial.zip',
                  'bundleSha256': validSha,
                }),
              ),
              200,
              headers: const {'content-type': 'application/json; charset=utf-8'},
            );
          }

          if (request.url.toString() ==
              'https://raw.githubusercontent.com/arashashrafii/asan-theme-corporate/main/theme.json') {
            return http.Response(
              jsonEncode({
                'id': 'corporate',
                'name': 'Corporate',
                'version': '2.1.0',
                'studioContractVersion': '1',
                'bundle':
                    'https://github.com/arashashrafii/asan-theme-corporate/releases/download/v2.1.0/corporate.zip',
                'bundleSha256': validSha,
              }),
              200,
            );
          }

          if (request.url.toString() ==
              'https://raw.githubusercontent.com/other/duplicate-editorial/main/theme.json') {
            return http.Response(
              jsonEncode({
                'id': 'editorial',
                'name': 'Editorial Duplicate',
                'version': '9.9.9',
                'studioContractVersion': '1',
                'categories': ['editorial'],
                'bundle':
                    'https://github.com/other/duplicate-editorial/releases/download/v9.9.9/theme.zip',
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

        final streamed = <String>[];
        final result = await discoverThemeCatalogIncremental(
          httpClient: mockClient,
          store: store,
          onThemeDiscovered: (t) => streamed.add(t.id),
        );

        expect(forksCalled, isFalse);
        expect(result.fromCache, isFalse);
        expect(result.rateLimited, isFalse);
        expect(result.themes, hasLength(1));
        expect(streamed, ['editorial']);

        final editorial = result.themes.single;
        expect(editorial.id, 'editorial');
        expect(editorial.name, 'Editorial');
        expect(editorial.version, '2.1.0');
        expect(editorial.categories, ['editorial', 'portfolio', 'writing']);
        expect(
          editorial.previewUrl,
          'https://raw.githubusercontent.com/arashashrafii/asan-theme-editorial/release-main/assets/preview.png',
        );
        expect(editorial.bundleSha256, validSha);
        expect(editorial.compatible, isTrue);

        // Verify valid catalog was persisted for offline use without corporate.
        final cachedRaw = await store.readThemeCatalog();
        expect(cachedRaw, isNotNull);
        expect(cachedRaw, contains('editorial'));
        expect(cachedRaw, isNot(contains('corporate')));
      },
    );

    test(
      'preserves last valid catalog cache and installed private themes on 404/network/rate limits',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();
        final sha = _validSha(_makeThemeZipBytes(id: 'editorial'));

        // A remote 404 cannot distinguish a private repo from deletion. Installed bytes must remain.
        await store.writeCustomThemes([
          const InstalledTheme(
            id: 'deleted-repo-theme',
            name: 'Deleted Repo Theme',
            version: '1.0.0',
            repository: 'arashashrafii/deleted-repo-theme',
            status: 'installed',
          ),
        ]);

        final offlineBundle = base64Encode(_makeThemeZipBytes(id: 'deleted-repo-theme'));
        await store.writeInstalledThemeBundle('deleted-repo-theme', offlineBundle);
        await store.writeCustomThemeBundle(const InstalledTheme(
          id: 'corporate', name: 'Imported Corporate', version: '1',
          repository: 'test-owner/private-theme', status: 'installed',
        ), base64Encode(_makeThemeZipBytes(id: 'corporate')));

        final onlineClient = MockClient((request) async {
          if (request.url.path == '/search/repositories') {
            return http.Response(
              jsonEncode({
                'total_count': 1,
                'items': [
                  {
                    'full_name': 'arashashrafii/asan-theme-editorial',
                    'default_branch': 'main',
                    'private': false,
                  },
                ],
              }),
              200,
            );
          }
          if (request.url.path == '/repos/arashashrafii/deleted-repo-theme') {
            return http.Response('{"message":"Not Found"}', 404);
          }
          return http.Response(
            jsonEncode({
              'id': 'editorial',
              'name': 'Editorial',
              'version': '1.2.0',
              'studioContractVersion': '1',
              'categories': ['editorial'],
              'bundle': 'https://example.com/editorial.zip',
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
        expect(
          (await store.readCustomThemes()).map((t) => t.id),
          containsAll(['deleted-repo-theme', 'corporate']),
        );
        expect(await store.readInstalledThemeBundle('deleted-repo-theme'), offlineBundle);
        final localApi = StudioApiClient(httpClient: onlineClient, store: store, localThemeLister: () async => const [bundledAsanStarterTheme]);
        final localState = await localApi.getLocalAndCachedThemeState();
        expect(localState.installedThemes.map((t) => t.id), containsAll(['corporate', 'deleted-repo-theme']));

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
        expect(offlineResult.themes.first.id, 'editorial');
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
        expect(rateLimitResult.themes.first.id, 'editorial');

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
          localThemeLister: () async => const [bundledAsanStarterTheme],
          hugoBuilder: (contentJson, media, {String themeId = 'asan-starter'}) async {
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
        expect(controller.selectedTheme.id, 'asan-starter');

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
        expect(controller.selectedTheme.id, 'asan-starter');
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
          localThemeLister: () async => const [bundledAsanStarterTheme],
          hugoBuilder: (contentJson, media, {String themeId = 'asan-starter'}) async => {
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
      'first launch AsanStarter works completely offline with no network',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();
        final mediaService = OfflineMediaService(store);
        final offlineApi = StudioApiClient(
          httpClient: MockClient(
            (_) async => throw const SocketException('No internet'),
          ),
          store: store,
          localThemeLister: () async => const [bundledAsanStarterTheme],
        );
        final controller = StudioController(
          store: store,
          mediaService: mediaService,
          api: offlineApi,
        );

        await controller.init();
        expect(controller.needsSetup, isTrue);
        expect(controller.selectedTheme.id, 'asan-starter');
        expect(
          controller.installedThemes.map((t) => t.id),
          contains('asan-starter'),
        );
      },
    );

    test(
      'discovers and installs Contract v1 repo-tree themes without release bundle (e.g. asan-starter-theme)',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();
        final manifest = jsonEncode({
          'id': 'community-starter',
          'name': 'Community Starter',
          'version': '1.0.0',
          'description': 'Starter without release zip',
          'studioContractVersion': '1',
          'categories': ['starter', 'portfolio'],
          'preview': 'preview.png',
        });

        final parsed = parseValidatedGitHubThemeManifest(
          manifest,
          fullName: 'arashashrafii/asan-starter-theme',
          branch: 'main',
        );
        expect(parsed, isNotNull);
        expect(parsed!.bundleUrl, 'github://arashashrafii/asan-starter-theme@main');
        expect(parsed.bundleSha256, isNull);
        expect(
          parsed.previewUrl,
          'https://raw.githubusercontent.com/arashashrafii/asan-starter-theme/main/preview.png',
        );

        final api = StudioApiClient(
          httpClient: MockClient((_) async => http.Response('Not Found', 404)),
          store: store,
          localThemeLister: () async => const [bundledAsanStarterTheme],
          hugoBuilder: (contentJson, media, {String themeId = 'asan-starter'}) async => {
            'index.html': Uint8List.fromList(utf8.encode('<html>$themeId</html>')),
          },
        );

        final installed = await api.installTheme(
          parsed,
          repoFetcher: (fullName, {String? branch}) async {
            expect(fullName, 'arashashrafii/asan-starter-theme');
            expect(branch, 'main');
            return {
              'theme.json': Uint8List.fromList(utf8.encode(manifest)),
              'hugo.json': Uint8List.fromList(utf8.encode('{"baseURL":"/"}')),
              'layouts/index.html': Uint8List.fromList(utf8.encode('<html>Home</html>')),
            };
          },
        );
        expect(installed.status, 'installed');
        expect(await store.readInstalledThemeBundle('community-starter'), isNotNull);
      },
    );

    test(
      'imports Contract v1 custom theme from local ZIP (unwrapping wrapper directory) and rejects invalid archives',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();
        final api = StudioApiClient(
          httpClient: MockClient((_) async => http.Response('[]', 200)),
          store: store,
          localThemeLister: () async => const [bundledAsanStarterTheme],
          hugoBuilder: (contentJson, media, {String themeId = 'asan-starter'}) async => {
            'index.html': Uint8List.fromList(utf8.encode('<html>$themeId</html>')),
          },
        );

        final validZip = PureDartZip.encode({
          'custom-studio-main/theme.json': Uint8List.fromList(
            utf8.encode(
              jsonEncode({
                'id': 'atelier-custom',
                'name': 'Atelier Custom',
                'version': '1.4.0',
                'studioContractVersion': '1',
                'categories': ['portfolio', 'minimal'],
                'preview': 'preview.png',
                'tokens': {'background': '#ffffff', 'accent': '#111827'},
              }),
            ),
          ),
          'custom-studio-main/hugo.toml': Uint8List.fromList(utf8.encode("baseURL = '/'\n")),
          'custom-studio-main/layouts/index.html': Uint8List.fromList(utf8.encode('<html>Custom</html>')),
          'custom-studio-main/preview.png': Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
        });

        final imported = await api.importCustomThemeZip(validZip);
        expect(imported.id, 'atelier-custom');
        expect(imported.name, 'Atelier Custom');
        expect(imported.status, 'installed');
        expect(imported.previewBytes, isNotEmpty);
        expect(await store.readInstalledThemeBundle('atelier-custom'), isNotNull);
        expect((await store.readCustomThemes()).map((t) => t.id), contains('atelier-custom'));

        // Reject ZIP missing theme.json
        final missingManifestZip = PureDartZip.encode({
          'hugo.toml': Uint8List.fromList(utf8.encode("baseURL = '/'\n")),
          'layouts/index.html': Uint8List.fromList(utf8.encode('<html>Missing</html>')),
        });
        await expectLater(
          api.importCustomThemeZip(missingManifestZip),
          throwsA(isA<ApiException>()),
        );
      },
    );

    test(
      'connects GitHub account, lists private repositories, and imports a Contract v1 theme from a private repo',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = OfflineStore();

        String b64(String text) => base64Encode(utf8.encode(text));
        final mockClient = MockClient((req) async {
          final path = req.url.path;
          if (path == '/user') {
            return http.Response(jsonEncode({'login': 'theme-author'}), 200);
          }
          if (path == '/user/repos') {
            return http.Response(
              jsonEncode([
                {
                  'full_name': 'theme-author/secret-studio-theme',
                  'name': 'secret-studio-theme',
                  'owner': {'login': 'theme-author'},
                  'private': true,
                  'default_branch': 'main',
                  'description': 'Private Contract v1 Theme',
                },
              ]),
              200,
            );
          }
          if (path == '/repos/theme-author/secret-studio-theme') {
            expect(req.headers['Authorization'], 'Bearer ghp_private_token');
            return http.Response(
              jsonEncode({
                'full_name': 'theme-author/secret-studio-theme',
                'default_branch': 'main',
                'private': true,
                'permissions': {'push': true},
              }),
              200,
            );
          }
          if (path == '/repos/theme-author/secret-studio-theme/git/trees/main') {
            return http.Response(
              jsonEncode({
                'tree': [
                  {'type': 'blob', 'path': 'theme.json', 'sha': 'sha-manifest', 'size': 200},
                  {'type': 'blob', 'path': 'hugo.json', 'sha': 'sha-hugo', 'size': 40},
                  {'type': 'blob', 'path': 'layouts/index.html', 'sha': 'sha-index', 'size': 60},
                ],
              }),
              200,
            );
          }
          if (path == '/repos/theme-author/secret-studio-theme/git/blobs/sha-manifest') {
            return http.Response(
              jsonEncode({
                'encoding': 'base64',
                'content': b64(
                  jsonEncode({
                    'id': 'private-noir',
                    'name': 'Private Noir',
                    'version': '2.0.0',
                    'studioContractVersion': '1',
                    'categories': ['editorial'],
                  }),
                ),
              }),
              200,
            );
          }
          if (path == '/repos/theme-author/secret-studio-theme/git/blobs/sha-hugo') {
            return http.Response(
              jsonEncode({'encoding': 'base64', 'content': b64('{"baseURL":"/"}')}),
              200,
            );
          }
          if (path == '/repos/theme-author/secret-studio-theme/git/blobs/sha-index') {
            return http.Response(
              jsonEncode({'encoding': 'base64', 'content': b64('<html><body>Private Noir</body></html>')}),
              200,
            );
          }
          return http.Response('Not Found: $path', 404);
        });

        final api = StudioApiClient(
          httpClient: MockClient((_) async => http.Response('[]', 200)),
          store: store,
          localThemeLister: () async => const [bundledAsanStarterTheme],
          // Echo the content JSON so the preview built through the Hugo
          // seam below contains the edited item title (there is no
          // Pure-Dart renderer anymore).
          hugoBuilder: (contentJson, media, {String themeId = 'asan-starter'}) async => {
            'index.html': Uint8List.fromList(utf8.encode(contentJson)),
          },
        );
        final controller = StudioController(
          store: store,
          mediaService: OfflineMediaService(store),
          api: api,
          publishing: PublishingController(
            api: api,
            gitHub: GitHubPagesPublisher(
              httpClient: mockClient,
              secretStore: _InMemorySecretStore(),
            ),
          ),
        );
        await controller.init();
        await controller.initializeSite('new-site', siteName: 'My Studio');

        await controller.connectGitHub(token: 'ghp_private_token');
        final repos = await controller.listGitHubRepositories();
        expect(repos, hasLength(1));
        expect(repos.first.fullName, 'theme-author/secret-studio-theme');
        expect(repos.first.isPrivate, isTrue);

        final imported = await controller.importThemeFromGitHub(
          repoFullName: repos.first.fullName,
        );
        expect(imported.id, 'private-noir');
        expect(imported.name, 'Private Noir');
        expect(controller.selectedTheme.id, 'private-noir');
        expect(await store.readInstalledThemeBundle('private-noir'), isNotNull);
        expect(
          controller.gitHubBackupRepositoryName,
          'theme-author/secret-studio-theme',
          reason: 'A verified private writable source should bind as the initial backup destination.',
        );

        // Reimporting a theme must not replace the already bound backup destination.
        await controller.importThemeFromGitHub(repoFullName: repos.first.fullName);
        expect(
          controller.gitHubBackupRepositoryName,
          'theme-author/secret-studio-theme',
          reason: 'A later successful theme import must preserve the selected backup destination.',
        );

        // Theme installation does not seed customer content; create a test item
        // through the normal editor path before exercising local authoring.
        final collection = controller.createCollection(
          name: 'Projects',
          slug: 'projects',
          kind: 'content',
          layout: 'grid',
          loading: 'show-more',
        );
        final item = controller.createItem(collection.id, title: 'Original item');
        controller.updateItem(item.copyWith(published: true));
        final publishedItem = controller.findItem(item.id)!;
        controller.updateItem(publishedItem.copyWith(title: 'Edited locally'));
        final homePage = controller.createPage(title: 'Projects overview', slug: 'projects-overview');
        controller.updatePage(homePage.copyWith(
          published: true,
          blocks: [
            CollectionViewPageBlock(
              collectionId: collection.id,
              itemId: item.id,
            ),
          ],
        ));
        expect(await controller.saveContent(), isTrue);
        final saved = await store.readOfflineContent();
        expect(saved!.items.single.title, 'Edited locally');

        await controller.buildLocalSite();
        expect(controller.previewAvailable, isTrue);
        expect(controller.previewFiles, isNotNull);
        final previewHtml = controller.previewFiles!.values
            .map(utf8.decode)
            .join('\n');
        expect(previewHtml, contains('Edited locally'));

        // Provider access failures and incompatible themes remain distinguishable.
        final deniedClient = MockClient((req) async {
          if (req.url.path == '/user') {
            return http.Response(jsonEncode({'login': 'theme-author'}), 200);
          }
          if (req.url.path == '/user/repos') {
            return http.Response(jsonEncode([
              {
                'full_name': 'theme-author/private-theme',
                'name': 'private-theme',
                'owner': {'login': 'theme-author'},
                'private': true,
                'default_branch': 'main',
              },
            ]), 200);
          }
          return http.Response(jsonEncode({'message': 'Not Found'}), 404);
        });
        final deniedApi = StudioApiClient(
          httpClient: MockClient((_) async => http.Response('[]', 200)),
          store: store,
          localThemeLister: () async => const [bundledAsanStarterTheme],
          hugoBuilder: (contentJson, media, {String themeId = 'asan-starter'}) async => {
            'index.html': Uint8List.fromList(utf8.encode('<html>$themeId</html>')),
          },
        );
        final deniedController = StudioController(
          store: store,
          mediaService: OfflineMediaService(store),
          api: deniedApi,
          publishing: PublishingController(
            api: deniedApi,
            gitHub: GitHubPagesPublisher(
              httpClient: deniedClient,
              secretStore: _InMemorySecretStore(),
            ),
          ),
        );
        await deniedController.connectGitHub(token: 'synthetic_fake_token');
        String? deniedMessage;
        try {
          await deniedController.importThemeFromGitHub(
            repoFullName: 'theme-author/private-theme',
          );
        } on ApiException catch (error) {
          deniedMessage = error.message;
        }
        expect(deniedMessage, contains('404'));
        expect(deniedMessage, isNot(contains('studioContractVersion')));

        String? incompatibleMessage;
        try {
          await api.importCustomThemeFiles({
            'theme.json': Uint8List.fromList(utf8.encode(jsonEncode({
              'id': 'future-theme',
              'name': 'Future Theme',
              'studioContractVersion': '2',
            }))),
            'hugo.toml': Uint8List.fromList(utf8.encode('baseURL = "/"')),
            'layouts/index.html': Uint8List.fromList(utf8.encode('<html></html>')),
          });
        } on ApiException catch (error) {
          incompatibleMessage = error.message;
        }
        expect(incompatibleMessage, contains('Unsupported or missing studioContractVersion'));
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
    testWidgets('shows AsanStarter on first offline boot and creates site', (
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
        localThemeLister: () async => const [bundledAsanStarterTheme],
      );
      final controller = StudioController(
        store: store,
        mediaService: mediaService,
        api: api,
      );
      await controller.init();

      await tester.pumpWidget(StudioAdminApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('AsanStarter'), findsOneWidget);
    });
  });
}
