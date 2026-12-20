import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asan_studio/core/i18n/studio_localizations.dart';
import 'package:asan_studio/main.dart';
import 'package:asan_studio/screens/setup_screen.dart';
import 'package:asan_studio/screens/settings_screen.dart';
import 'package:asan_studio/services/ai_assistant_service.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/github_pages_publisher.dart';
import 'package:asan_studio/services/host_secret_store.dart';
import 'package:asan_studio/services/local_hugo_engine.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/services/pure_dart_zip.dart';
import 'package:asan_studio/state/publishing_controller.dart';
import 'package:asan_studio/state/studio_controller.dart';
import 'package:asan_studio/widgets/account_signin_dialog.dart';
import 'package:asan_studio/widgets/gemini_api_key_field.dart';

class _MemorySecretStore implements HostSecretStore {
  final Map<String, String> _data = {};

  @override
  Future<void> deleteSecret(String key) async => _data.remove(key);

  @override
  Future<String?> readSecret(String key) async => _data[key];

  @override
  Future<void> writeSecret(String key, String value) async => _data[key] = value;
}

void main() {
  group('PureDartZip.decodeStoredFiles', () {
    test('round-trips multiple UTF-8 and binary entries', () {
      final original = <String, Uint8List>{
        'hugo.json': Uint8List.fromList(utf8.encode('{"baseURL":"/"}')),
        'theme.json': Uint8List.fromList(utf8.encode('{"id":"noir","name":"Noir"}')),
        'layouts/_default/baseof.html': Uint8List.fromList(
          utf8.encode('<!doctype html><html>{{ block "main" . }}{{ end }}</html>'),
        ),
        'layouts/index.html': Uint8List.fromList(
          utf8.encode('{{ define "main" }}<h1>سلام دنیا</h1>{{ end }}'),
        ),
      };

      final zipBytes = PureDartZip.encode(original);
      final decoded = PureDartZip.decodeStoredFiles(zipBytes);

      expect(decoded.keys.toSet(), original.keys.toSet());
      for (final entry in original.entries) {
        expect(decoded[entry.key], entry.value);
      }
    });

    test('rejects invalid or truncated ZIP payloads', () {
      expect(
        () => PureDartZip.decodeStoredFiles(Uint8List.fromList([1, 2, 3, 4])),
        throwsFormatException,
      );
      expect(
        () => PureDartZip.decodeStoredFiles(Uint8List(64)),
        throwsFormatException,
      );
    });
  });

  group('StudioLocaleRegistry world languages', () {
    test('registers 24 world languages with English default and RTL support', () {
      expect(StudioLocaleRegistry.defaultLocaleCode, 'en');
      expect(StudioLocaleRegistry.supported.length, 24);

      const expectedCodes = [
        'en', 'fa', 'ar', 'es', 'fr', 'de', 'pt', 'it', 'ru', 'tr', 'zh', 'ja',
        'ko', 'hi', 'ur', 'id', 'nl', 'pl', 'uk', 'vi', 'th', 'sv', 'bn', 'he',
      ];
      expect(
        StudioLocaleRegistry.supported.map((d) => d.code).toList(),
        containsAll(expectedCodes),
      );

      for (final rtlCode in ['fa', 'ar', 'ur', 'he']) {
        expect(
          StudioLocaleRegistry.resolve(rtlCode).textDirection,
          TextDirection.rtl,
          reason: '$rtlCode should be RTL',
        );
      }
      for (final ltrCode in ['en', 'es', 'fr', 'zh', 'ja', 'ru']) {
        expect(
          StudioLocaleRegistry.resolve(ltrCode).textDirection,
          TextDirection.ltr,
          reason: '$ltrCode should be LTR',
        );
      }
    });

    test('resolves translated strings and localized weekday abbreviations cleanly', () {
      final es = StudioLocalizations(StudioLocaleRegistry.resolve('es'));
      final fa = StudioLocalizations(StudioLocaleRegistry.resolve('fa'));
      final ja = StudioLocalizations(StudioLocaleRegistry.resolve('ja'));

      expect(es.t('nav.overview'), 'Resumen');
      expect(es.weekdayShort(DateTime.monday), isNotEmpty);
      expect(es.weekdayShort(DateTime.monday), isNot('Mon'));
      expect(fa.t('nav.overview'), 'نمای کلی');
      expect(ja.t('nav.overview'), '概要');
      expect(ja.weekdayShort(DateTime.monday), '月');
    });
  });

  group('GitHubPagesPublisher.backupSourceAndData', () {
    test('uploads theme source and CMS backup on main while preserving existing tree entries', () async {
      SharedPreferences.setMockInitialValues({});
      Map<String, dynamic>? postedTreeBody;
      Map<String, dynamic>? patchedRefBody;

      final mockClient = MockClient((req) async {
        final path = req.url.path;
        if (req.method == 'GET' && path == '/user') {
          return http.Response(jsonEncode({'login': 'artist-user'}), 200);
        }
        if (req.method == 'GET' && path == '/user/repos') {
          return http.Response(jsonEncode([]), 200);
        }
        if (req.method == 'GET' && path == '/repos/artist-user/my-studio-backup') {
          return http.Response(
            jsonEncode({
              'full_name': 'artist-user/my-studio-backup',
              'name': 'my-studio-backup',
              'private': true,
              'permissions': {'push': true},
              'default_branch': 'main',
            }),
            200,
          );
        }
        if (req.method == 'GET' && path == '/repos/artist-user/my-studio-backup/git/ref/heads/main') {
          return http.Response(
            jsonEncode({'object': {'sha': 'commit-1'}}),
            200,
          );
        }
        if (req.method == 'GET' && path == '/repos/artist-user/my-studio-backup/git/commits/commit-1') {
          return http.Response(
            jsonEncode({'tree': {'sha': 'tree-1'}}),
            200,
          );
        }
        if (req.method == 'GET' && path == '/repos/artist-user/my-studio-backup/git/trees/tree-1') {
          return http.Response(
            jsonEncode({
              'tree': [
                {'type': 'blob', 'path': 'README.md', 'sha': 'existing-readme-sha'},
              ],
            }),
            200,
          );
        }
        if (req.method == 'POST' && path == '/repos/artist-user/my-studio-backup/git/blobs') {
          return http.Response(jsonEncode({'sha': 'new-blob-sha'}), 201);
        }
        if (req.method == 'POST' && path == '/repos/artist-user/my-studio-backup/git/trees') {
          postedTreeBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'sha': 'tree-2'}), 201);
        }
        if (req.method == 'POST' && path == '/repos/artist-user/my-studio-backup/git/commits') {
          return http.Response(jsonEncode({'sha': 'commit-2'}), 201);
        }
        if (req.method == 'PATCH' && path == '/repos/artist-user/my-studio-backup/git/refs/heads/main') {
          patchedRefBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'object': {'sha': 'commit-2'}}), 200);
        }
        return http.Response(jsonEncode({'message': 'Unexpected: ${req.method} $path'}), 500);
      });

      final publisher = GitHubPagesPublisher(
        httpClient: mockClient,
        secretStore: _MemorySecretStore(),
      );
      await publisher.connect(token: 'ghp_test_token_1234567890');

      final res = await publisher.backupSourceAndData(
        derivedRepoSlug: 'my-studio-backup',
        repoNameOverride: 'artist-user/my-studio-backup',
        files: {
          'themes/noir/theme.json': Uint8List.fromList(utf8.encode('{"id":"noir"}')),
          'backup/studio-content.json': Uint8List.fromList(utf8.encode('{"site":{}}')),
        },
      );

      expect(res.verified, isTrue);
      expect(res.projectName, 'artist-user/my-studio-backup');
      expect(res.uploadedFiles, 2);
      expect(patchedRefBody?['sha'], 'commit-2');

      final entries = (postedTreeBody?['tree'] as List<dynamic>).cast<Map<String, dynamic>>();
      final paths = entries.map((e) => e['path']).toSet();
      expect(paths, containsAll(['README.md', 'themes/noir/theme.json', 'backup/studio-content.json']));
      expect(
        entries.firstWhere((e) => e['path'] == 'README.md')['sha'],
        'existing-readme-sha',
      );
    });
  });

  group('Onboarding, Connections, and Post-Theme GitHub Backup UI', () {
    Future<StudioController> buildController({
      bool initializeSite = false,
      MockClient? aiHttpClient,
    }) async {
      SharedPreferences.setMockInitialValues({});
      final store = OfflineStore();
      final api = StudioApiClient(
        httpClient: MockClient((_) async => http.Response('[]', 200)),
      );
      final publishing = PublishingController(
        api: api,
        gitHub: GitHubPagesPublisher(
          httpClient: MockClient((_) async => http.Response('{}', 404)),
          secretStore: _MemorySecretStore(),
        ),
      );
      final controller = StudioController(
        store: store,
        mediaService: OfflineMediaService(store),
        api: api,
        publishing: publishing,
        aiService: AiAssistantService(
          secretStore: _MemorySecretStore(),
          // Fake Hugo builder seam: AI theme validation requires the
          // embedded engine, which returns null under FLUTTER_TEST (there
          // is no Pure-Dart renderer anymore).
          hugoBuilder:
              (contentJson, media, {String themeId = 'asan-starter'}) async => {
                'index.html':
                    Uint8List.fromList(utf8.encode(contentJson)),
              },
          httpClient: aiHttpClient ??
              MockClient((req) async {
                if (req.url.path == '/api/ai/status') {
                  return http.Response(
                    jsonEncode({'available': true, 'model': 'gemini-4-hydrogen'}),
                    200,
                  );
                }
                return http.Response('{}', 404);
              }),
          baseUri: Uri.parse('http://localhost:3000'),
        ),
      );
      await controller.init();
      if (initializeSite) {
        await controller.initializeSite('new-site', siteName: 'Test Studio');
      }
      return controller;
    }

    testWidgets('SetupScreen stays simple without AI sign-in card or API key input', (tester) async {
      final controller = await buildController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(StudioAdminApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('setup_ai_onboarding_card')), findsNothing);
      expect(find.byKey(const ValueKey('setup_google_signin_btn')), findsNothing);
      expect(find.byType(TextField), findsOneWidget); // Only the Site Name field
    });

    testWidgets('Settings GitHub backup opens OAuth flow without a PAT field', (tester) async {
      final controller = await buildController(initializeSite: true);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SettingsScreen(controller: controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final backupButton = find.byKey(const ValueKey('settings_github_backup_btn'));
      await tester.ensureVisible(backupButton);
      await tester.tap(backupButton);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('github_backup_dialog')), findsOneWidget);
      expect(find.byKey(const ValueKey('gh_oauth_signin_btn')), findsOneWidget);
      expect(find.text('Access Token'), findsNothing);
      expect(find.textContaining('Personal Access Token'), findsNothing);
    });

    testWidgets('ensureAiAccess proceeds immediately for an already signed-in user without showing the API key dialog', (tester) async {
      final controller = await buildController();
      addTearDown(controller.dispose);
      await controller.setAccountEmail('creator@gmail.com');
      bool? lastGateResult;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  lastGateResult = await ensureAiAccess(context, controller);
                },
                child: const Text('Trigger AI'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger AI'));
      await tester.pumpAndSettle();

      // A user who is already signed in (e.g. for publishing) keeps working
      // through the deployment-provided key; no dialog is shown at all.
      expect(lastGateResult, isTrue);
      expect(find.byKey(const ValueKey('ai_gemini_key_input')), findsNothing);
      expect(find.byKey(const ValueKey('google_signin_oauth_button')), findsNothing);
    });

    testWidgets('ensureAiAccess AI form is API-key only (no Google sign-in), offers the Settings Gemini key form, tells the user on save, and unlocks AI', (tester) async {
      final controller = await buildController();
      addTearDown(controller.dispose);
      bool? lastGateResult;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  lastGateResult = await ensureAiAccess(context, controller);
                },
                child: const Text('Trigger AI'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger AI'));
      await tester.pumpAndSettle();

      // The AI login dialog is API-key only: the same personal-key form as
      // Settings, with no Google sign-in option at all.
      expect(find.byKey(const ValueKey('google_signin_oauth_button')), findsNothing);
      expect(find.text('Sign in with Google'), findsNothing);
      expect(find.byKey(const ValueKey('ai_gemini_key_input')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_gemini_key_guide_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_gemini_key_save_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_gemini_key_continue_btn')), findsNothing);

      await tester.ensureVisible(find.byKey(const ValueKey('ai_gemini_key_input')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('ai_gemini_key_input')),
        'test-user-key-123',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('ai_gemini_key_save_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ai_gemini_key_save_btn')));
      await tester.pumpAndSettle();

      // The user is told the key was saved, inline and via showMessage.
      expect(controller.hasGeminiApiKey, isTrue);
      expect(controller.message, 'Gemini API key saved on this device.');
      expect(find.byKey(const ValueKey('ai_gemini_key_feedback')), findsOneWidget);
      expect(find.text('Gemini API key saved on this device.'), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_gemini_key_continue_btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ai_gemini_key_continue_btn')));
      await tester.pumpAndSettle();

      // Saving a key unlocks AI without any Google sign-in.
      expect(lastGateResult, isTrue);
      expect(controller.accountEmail, isNull);

      // Subsequent AI calls proceed immediately without prompting again.
      lastGateResult = null;
      await tester.tap(find.text('Trigger AI'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('google_signin_oauth_button')), findsNothing);
      expect(find.byKey(const ValueKey('ai_gemini_key_input')), findsNothing);
      expect(lastGateResult, isTrue);
    });

    testWidgets('GeminiApiKeyField tells the user when a key is saved and removed', (tester) async {
      final controller = await buildController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: GeminiApiKeyField(controller: controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final saveButton = tester.widget<FilledButton>(
        find.byKey(const ValueKey('settings_gemini_key_save_btn')),
      );
      expect(saveButton.onPressed, isNull, reason: 'Save stays disabled for an empty key');

      await tester.enterText(
        find.byKey(const ValueKey('settings_gemini_key_input')),
        'test-user-key-123',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_gemini_key_save_btn')));
      await tester.pumpAndSettle();

      expect(controller.hasGeminiApiKey, isTrue);
      expect(controller.message, 'Gemini API key saved on this device.');
      expect(find.byKey(const ValueKey('settings_gemini_key_feedback')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings_gemini_key_clear_btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('settings_gemini_key_clear_btn')));
      await tester.pumpAndSettle();

      expect(controller.hasGeminiApiKey, isFalse);
      expect(controller.message, 'Gemini API key removed from this device.');
      expect(find.text('Gemini API key removed from this device.'), findsOneWidget);
      expect(find.byKey(const ValueKey('settings_gemini_key_clear_btn')), findsNothing);
    });

    testWidgets('AI Theme Generator gates on the API-key dialog (no Google sign-in) and uses GitHub username (no PAT token) for backup', (tester) async {
      final aiClient = MockClient((req) async {
        if (req.url.path == '/api/ai/status') {
          return http.Response(jsonEncode({'available': true, 'model': 'gemini-4-hydrogen'}), 200);
        }
        if (req.url.path == '/api/ai/generate-theme') {
          return http.Response(
            jsonEncode({
              'theme': {
                'id': 'noir-editorial',
                'name': 'Noir Editorial',
                'version': '1.0.0',
                'category': 'portfolio',
                'description': 'High contrast editorial theme.',
                'tokens': {
                  'background': '#f7f5f0',
                  'foreground': '#18181b',
                  'accent': '#9f1239',
                },
              },
              'files': {
                'hugo.json': '{"baseURL":"/","disableKinds":["taxonomy","term","RSS","sitemap","404"]}',
                'theme.json': '{"id":"noir-editorial","name":"Noir Editorial","version":"1.0.0","studioContractVersion":"1"}',
                'layouts/_default/baseof.html': '<!doctype html><html><body>{{ block "main" . }}{{ end }}</body></html>',
                'layouts/index.html': '{{ define "main" }}<h1>Home</h1>{{ end }}',
                'layouts/page/single.html': '{{ define "main" }}<article></article>{{ end }}',
                'layouts/collection/single.html': '{{ define "main" }}<section></section>{{ end }}',
                'layouts/item/single.html': '{{ define "main" }}<article></article>{{ end }}',
                'layouts/partials/studio-data.html': '{{ return (dict) }}',
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final controller = await buildController(initializeSite: true, aiHttpClient: aiClient);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(home: SetupScreen(controller: controller)),
      );

      // Tapping Theme AI without a saved key prompts the API-key-only
      // dialog first (no Google sign-in).
      final themeAiButton = find.byKey(const ValueKey('setup_ai_theme_btn'));
      await tester.ensureVisible(themeAiButton);
      await tester.tap(themeAiButton);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('google_signin_oauth_button')), findsNothing);
      expect(find.byKey(const ValueKey('ai_gemini_key_input')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const ValueKey('ai_gemini_key_input')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('ai_gemini_key_input')),
        'test-user-key-123',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('ai_gemini_key_save_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ai_gemini_key_save_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Gemini API key saved on this device.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ai_gemini_key_continue_btn')));
      await tester.pumpAndSettle();
      expect(controller.hasGeminiApiKey, isTrue);

      await tester.enterText(
        find.byKey(const ValueKey('ai_theme_chat_input')),
        'Warm editorial gallery theme',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ai_theme_submit_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('ai_theme_backup_guide_dialog')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_theme_download_zip_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_theme_connect_github_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_theme_done_btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ai_theme_connect_github_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('gh_oauth_signin_btn')), findsOneWidget);
      expect(find.text('Access Token'), findsNothing);
      expect(find.textContaining('Personal Access Token'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('ai_theme_done_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ai_theme_backup_guide_dialog')), findsNothing);
    });

    test('Full ZIP backup and restore round-trips both custom theme bundle and site content + media', () async {
      SharedPreferences.setMockInitialValues({});
      final store1 = OfflineStore();
      final api1 = StudioApiClient(
        httpClient: MockClient((_) async => http.Response('[]', 200)),
        store: store1,
        hugoBuilder: (contentJson, media, {String themeId = 'asan-starter'}) async => {
          'index.html': Uint8List.fromList(utf8.encode('<html>$themeId</html>')),
        },
      );
      final ctrl1 = StudioController(
        store: store1,
        mediaService: OfflineMediaService(store1),
        api: api1,
      );
      await ctrl1.init();
      await ctrl1.initializeSite('new-site', siteName: 'Studio Archive Test');
      ctrl1.createPage(title: 'Portfolio Page', slug: 'portfolio-page');
      final uploaded = await ctrl1.uploadImage(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
        ),
        alt: 'Test Art',
      );
      expect(await ctrl1.saveContent(), isTrue);

      final customZip = PureDartZip.encode({
        'theme.json': Uint8List.fromList(
          utf8.encode(
            jsonEncode({
              'id': 'archive-theme',
              'name': 'Archive Theme',
              'version': '1.0.0',
              'studioContractVersion': '1',
              'categories': ['portfolio'],
            }),
          ),
        ),
        'hugo.toml': Uint8List.fromList(utf8.encode("baseURL = '/'\n")),
        'layouts/index.html': Uint8List.fromList(utf8.encode('<html>Archive Theme</html>')),
      });
      final imported = await ctrl1.importThemeFromZipBytes(customZip);
      expect(ctrl1.selectedTheme.id, 'archive-theme');

      // Build the same backup payload and verify restore on a wiped clean store.
      final activeThemeFiles = await ctrl1.readInstalledThemeFiles(imported.id);
      final archiveFiles = <String, Uint8List>{
        for (final entry in activeThemeFiles.entries)
          'themes/${imported.id}/${entry.key}': entry.value,
        'backup/studio-content.json': Uint8List.fromList(
          utf8.encode(
            jsonEncode({
              'version': 2,
              'selectedTheme': ctrl1.selectedTheme.toJson(),
              'content': ctrl1.content!.toJson(),
              'offlineMedia': ctrl1.mediaService.exportMediaMap(),
            }),
          ),
        ),
        'asan-studio-backup.json': Uint8List.fromList(
          utf8.encode(
            jsonEncode({
              'version': 3,
              'selectedThemeId': ctrl1.selectedTheme.id,
              'selectedTheme': ctrl1.selectedTheme.toJson(),
              'themes': [ctrl1.selectedTheme.toJson()],
            }),
          ),
        ),
      };
      final backupZipBytes = PureDartZip.encode(archiveFiles);

      // Wipe storage completely to simulate restoring onto a new device.
      SharedPreferences.setMockInitialValues({});
      unregisterLocalThemeBundle('archive-theme');
      final store2 = OfflineStore();
      final media2 = OfflineMediaService(store2);
      final api2 = StudioApiClient(
        httpClient: MockClient((_) async => http.Response('[]', 200)),
        store: store2,
      );
      final ctrl2 = StudioController(
        store: store2,
        mediaService: media2,
        api: api2,
      );
      await ctrl2.init();
      await ctrl2.initializeSite('new-site', siteName: 'Blank Before Restore');
      expect(ctrl2.selectedTheme.id, 'asan-starter');

      await ctrl2.restoreBackup(backupZipBytes, 'asan-studio-backup.zip');

      expect(ctrl2.content?.site.name, 'Studio Archive Test');
      expect(ctrl2.content?.pages.map((p) => p.slug), contains('portfolio-page'));
      expect(ctrl2.mediaService.bytesForSrc(uploaded.src), isNotNull);
      expect(ctrl2.selectedTheme.id, 'archive-theme');
      expect(await store2.readInstalledThemeBundle('archive-theme'), isNotNull);
      expect((await store2.readCustomThemes()).map((t) => t.id), contains('archive-theme'));
    });
  });
}
