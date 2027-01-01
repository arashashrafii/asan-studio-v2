import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asan_studio/main.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/screens/dashboard_shell.dart';
import 'package:asan_studio/screens/page_editor_screen.dart';
import 'package:asan_studio/screens/pages_screen.dart';
import 'package:asan_studio/services/ai_assistant_service.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/github_pages_publisher.dart';
import 'package:asan_studio/services/host_secret_store.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/state/studio_controller.dart';
import 'package:asan_studio/state/publishing_controller.dart';
import 'package:asan_studio/widgets/ai_field_chat_sheet.dart';
import 'package:asan_studio/widgets/help_dialog.dart';
import 'package:asan_studio/widgets/language_selector_button.dart';
import 'package:asan_studio/widgets/offline_preview_dialog.dart';
import 'package:asan_studio/widgets/search_bar_widget.dart';
import 'package:asan_studio/widgets/studio_ui.dart';

class _DelayedDraftStore extends OfflineStore {
  final started = Completer<void>();
  final release = Completer<void>();
  bool hold = true;
  @override
  Future<void> writeDraft(ContentV2? content) async {
    if (hold && content != null) {
      hold = false;
      started.complete();
      await release.future;
    }
    await super.writeDraft(content);
  }
}

class _WidgetPublishingApi extends StudioApiClient {
  _WidgetPublishingApi()
      : super(
          // Fake Hugo builder seam: the real engine returns null under
          // FLUTTER_TEST and there is no Pure-Dart renderer anymore.
          hugoBuilder:
              (contentJson, media, {String themeId = 'asan-starter'}) async => {
                'index.html':
                    Uint8List.fromList(utf8.encode(contentJson)),
              },
        );

  bool _connected = false;
  String? _authMode;
  String? _projectName;

  @override
  Future<CloudflareStatus> getCloudflareStatus() async => CloudflareStatus(
    authenticated: _connected,
    accounts: _connected
        ? const [CloudflareAccount(id: 'acc-1', name: 'Personal')]
        : const [],
    accountId: _connected ? 'acc-1' : null,
    accountName: _connected ? 'Personal' : null,
    projectName: _projectName,
    authMode: _authMode,
    connectionState: _connected ? 'connected' : 'disconnected',
  );

  @override
  Future<List<CloudflareProject>> getCloudflareProjects() async => const [];

  @override
  Future<CloudflareProject?> findCloudflareProject(String name) async => null;

  @override
  Future<void> connectCloudflareWithToken(String token) async {
    _connected = true;
    _authMode = 'api_token';
  }

  @override
  Future<CloudflareProject> createCloudflareProject(String projectName) async {
    _projectName = projectName;
    return CloudflareProject(name: projectName, productionBranch: 'main');
  }

  @override
  Future<CloudflarePublishResult> publishCloudflare(
    String environment, {
    void Function(String message)? onProgress,
  }) async {
    final name = _projectName ?? 'studio-demo';
    return CloudflarePublishResult(
      url: 'https://$name.pages.dev',
      verified: true,
      environment: environment,
      projectName: name,
    );
  }

  @override
  Future<void> disconnectCloudflare() async {
    _connected = false;
    _authMode = null;
    _projectName = null;
  }
}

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

void main() {
  Future<StudioController> createTestController({
    bool fresh = false,
    http.Client? httpClient,
    GitHubPagesPublisher? gitHubPublisher,
    OfflineStore? overrideStore,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final store = overrideStore ?? OfflineStore();
    final mediaService = OfflineMediaService(store);
    final api = StudioApiClient(
      httpClient: httpClient,
      // Fake Hugo builder seam: the real engine returns null under
      // FLUTTER_TEST and there is no Pure-Dart renderer anymore.
      hugoBuilder: (contentJson, media, {String themeId = 'asan-starter'}) async => {
        'index.html': Uint8List.fromList(utf8.encode(contentJson)),
      },
    );
    final controller = StudioController(
      store: store,
      mediaService: mediaService,
      api: api,
      publishing: gitHubPublisher == null
          ? null
          : PublishingController(api: api, gitHub: gitHubPublisher),
      aiService: AiAssistantService(secretStore: _MemorySecretStore()),
    );
    addTearDown(controller.dispose);
    await controller.init();
    if (!fresh) await controller.initializeSite('new-site');
    return controller;
  }

  test(
    'discard waits for an in-flight draft and fences a queued stale draft',
    () async {
      final storage = _DelayedDraftStore();
      final controller = await createTestController(overrideStore: storage);
      final original = controller.content!.site.name;
      controller.updateSiteConfig(
        controller.content!.site.copyWith(name: 'first unsaved'),
      );
      final first = controller.flushDraft();
      await storage.started.future;
      controller.updateSiteConfig(
        controller.content!.site.copyWith(name: 'second unsaved'),
      );
      final second = controller.flushDraft();
      final discard = controller.discardChanges();
      storage.release.complete();
      await Future.wait([first, second, discard]);
      expect(controller.content!.site.name, original);
      expect(await storage.readDraft(), isNull);
      expect(await OfflineStore().readDraft(), isNull);
    },
  );

  test('Start with Theme re-fetches consecutive and post-reset samples', () async {
    String sample(String title, String language) => jsonEncode({
      'site': {'name': 'AsanStarter', 'language': language, 'direction': language == 'fa' ? 'rtl' : 'ltr'},
      'pages': [{'id': 'home', 'slug': 'home', 'title': title, 'published': true}],
      'collections': [],
    });
    final versions = {
      'en': [sample('Setup Version One', 'en'), sample('Setup Version Two', 'en'), sample('Setup Version After Reset', 'en')],
      'fa': [sample('Persian Version One', 'fa'), sample('Persian Version Two', 'fa'), sample('Persian Version After Reset', 'fa')],
    };
    final requests = <String>[];
    var enCount = 0;
    var faCount = 0;
    final client = MockClient((request) async {
      if (request.url.host != 'raw.githubusercontent.com') return http.Response('', 404);
      requests.add(request.url.path);
      if (request.url.path.endsWith('/assets/studio.fa.json')) {
        final body = versions['fa']![faCount++];
        return http.Response(body, 200);
      }
      if (request.url.path.endsWith('/assets/studio.json')) {
        final body = versions['en']![enCount++];
        return http.Response(body, 200);
      }
      return http.Response('', 404);
    });
    final controller = await createTestController(fresh: true, httpClient: client);

    await controller.initializeSite('sample');
    expect(await OfflineStore().readOfflineContent(), isNotNull, reason: '${controller.message}; en=$enCount fa=$faCount');
    expect((await OfflineStore().readOfflineContent())!.pages.map((p) => p.title), contains('Setup Version One'), reason: '${controller.message}; en=$enCount fa=$faCount');
    await controller.initializeSite('sample');
    expect((await OfflineStore().readOfflineContent())!.pages.map((p) => p.title), contains('Setup Version Two'));
    expect(enCount, 2);
    expect(faCount, 2);

    await controller.resetSiteData();
    await controller.initializeSite('sample');
    expect((await OfflineStore().readOfflineContent())!.pages.map((p) => p.title), contains('Setup Version After Reset'));
    expect(enCount, 3);
    expect(faCount, 3);
    expect(requests, hasLength(6));
  });

  test('Settings sample imports fetch each version and preserve content on failure', () async {
    final versions = [
      '{"site":{"name":"Sample","language":"en"},"pages":[{"id":"p1","slug":"home","title":"Settings Version One","published":true}],"collections":[]}',
      '{"site":{"name":"Sample","language":"en"},"pages":[{"id":"p1","slug":"home","title":"Settings Version Two","published":true}],"collections":[]}',
      '{"site":{"name":"Sample","language":"en"},"pages":[{"id":"p1","slug":"home","title":"Settings Version After Reset","published":true}],"collections":[]}',
    ];
    var requestCount = 0;
    var fail = false;
    final client = MockClient((request) async {
      if (request.url.host != 'raw.githubusercontent.com') return http.Response('', 404);
      if (fail) return http.Response('', 404);
      final body = versions[requestCount.clamp(0, versions.length - 1).toInt()];
      requestCount++;
      return http.Response(body, 200);
    });
    final controller = await createTestController(
      httpClient: client,
      gitHubPublisher: GitHubPagesPublisher(httpClient: client),
    );

    expect(await controller.importThemeExampleData(githubRepo: 'public-owner/sample-repo'), isTrue);
    expect((await OfflineStore().readOfflineContent())!.pages.map((p) => p.title), contains('Settings Version One'));
    expect(await controller.importThemeExampleData(githubRepo: 'public-owner/sample-repo'), isTrue);
    expect(requestCount, 2);
    expect((await OfflineStore().readOfflineContent())!.pages.map((p) => p.title), contains('Settings Version Two'));

    fail = true;
    final previous = (await OfflineStore().readOfflineContent())!.toJson();
    expect(await controller.importThemeExampleData(githubRepo: 'private-owner/sample-repo'), isFalse);
    expect(controller.messageIsError, isTrue);
    expect((await OfflineStore().readOfflineContent())!.toJson(), previous);

    fail = false;
    await controller.resetSiteData();
    expect(await OfflineStore().readOfflineContent(), isNull);
    expect(await controller.importThemeExampleData(githubRepo: 'public-owner/sample-repo'), isTrue);
    expect(requestCount, 3);
    expect((await OfflineStore().readOfflineContent())!.pages.map((p) => p.title), contains('Settings Version After Reset'));
  });

  test('Settings private imports authenticate and save the latest sample', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const secretChannel = MethodChannel('com.asanstudio/cloudflare_oauth');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(secretChannel, (call) async {
      final args = call.arguments as Map? ?? const {};
      if (call.method == 'secure.read' && args['key'] == 'github.pages.token') {
        return 'mock-private-token';
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(secretChannel, null);
      debugDefaultTargetPlatformOverride = previousPlatform;
    });

    String sample(String title) => jsonEncode({
      'site': {'name': 'Private Sample', 'language': 'en'},
      'pages': [{'id': 'home', 'slug': 'home', 'title': title, 'published': true}],
      'collections': [],
    });
    final versions = [sample('Private Version One'), sample('Private Version Two')];
    var blobRequestCount = 0;
    final apiRequests = <http.Request>[];
    final client = MockClient((request) async {
      if (request.url.host == 'raw.githubusercontent.com') return http.Response('', 404);
      apiRequests.add(request);
      if (request.url.path == '/repos/private-owner/sample-repo') {
        return http.Response('{"default_branch":"main"}', 200);
      }
      if (request.url.path == '/repos/private-owner/sample-repo/git/trees/main') {
        final index = blobRequestCount;
        return http.Response(jsonEncode({
          'tree': [
            {
              'path': 'assets/studio.json',
              'type': 'blob',
              'sha': 'sample-$index',
              'size': utf8.encode(versions[index]).length,
            },
          ],
        }), 200);
      }
      if (request.url.path.startsWith('/repos/private-owner/sample-repo/git/blobs/')) {
        final content = versions[blobRequestCount++];
        return http.Response(jsonEncode({
          'encoding': 'base64',
          'content': base64Encode(utf8.encode(content)),
        }), 200);
      }
      return http.Response('', 404);
    });
    final controller = await createTestController(
      httpClient: client,
      gitHubPublisher: GitHubPagesPublisher(httpClient: client),
    );

    expect(await controller.importThemeExampleData(githubRepo: 'private-owner/sample-repo'), isTrue);
    expect((await OfflineStore().readOfflineContent())!.pages.map((page) => page.title), contains('Private Version One'));
    expect(await controller.importThemeExampleData(githubRepo: 'private-owner/sample-repo'), isTrue);
    expect(blobRequestCount, 2);
    expect((await OfflineStore().readOfflineContent())!.pages.map((page) => page.title), contains('Private Version Two'));
    expect(apiRequests, isNotEmpty);
    expect(apiRequests.every((request) => request.headers['authorization'] == 'Bearer mock-private-token'), isTrue);
  });

  test('Settings invalid JSON import preserves content and reports an error', () async {
    const valid = '{"site":{"name":"Sample","language":"en"},"pages":[{"id":"p1","slug":"home","title":"Kept Version","published":true}],"collections":[]}';
    var invalid = false;
    final client = MockClient((request) async {
      if (request.url.host != 'raw.githubusercontent.com') {
        return http.Response('{"message":"Not Found"}', 404);
      }
      return invalid ? http.Response('not json{{{', 200) : http.Response(valid, 200);
    });
    final controller = await createTestController(
      httpClient: client,
      gitHubPublisher: GitHubPagesPublisher(httpClient: client),
    );

    expect(await controller.importThemeExampleData(githubRepo: 'owner/sample-repo'), isTrue);
    final previous = (await OfflineStore().readOfflineContent())!.toJson();

    invalid = true;
    expect(await controller.importThemeExampleData(githubRepo: 'owner/sample-repo'), isFalse);
    expect(controller.messageIsError, isTrue);
    expect(controller.message, contains('invalid sample file'));
    expect((await OfflineStore().readOfflineContent())!.toJson(), previous);
  });

  test('AsanStarter invalid GitHub sample stops setup without saving a site', () async {
    final client = MockClient((_) async => http.Response('not json{{{', 200));
    final controller = await createTestController(fresh: true, httpClient: client);

    await controller.initializeSite('sample', themeId: 'asan-starter');

    expect(await OfflineStore().readOfflineContent(), isNull);
    expect(controller.needsSetup, isTrue);
    expect(controller.message, contains('invalid sample file'));
    expect(controller.messageIsError, isTrue);
  });

  test('AsanStarter uses the bundled samples when GitHub is unreachable', () async {
    final client = MockClient((_) async => throw http.ClientException('Offline'));
    final controller = await createTestController(fresh: true, httpClient: client);

    await controller.initializeSite('sample', themeId: 'asan-starter');

    final saved = (await OfflineStore().readOfflineContent())!;
    expect(saved.pages.map((page) => page.title), containsAll([
      'About This Starter Site',
      'دربارهٔ این سایت نمونه',
    ]));
    expect(controller.message, contains('included AsanStarter sample'));
    expect(controller.messageIsError, isFalse);
  });

  test('AsanStarter reports a missing GitHub sample without saving a site', () async {
    final sample = File('../../apps/site/themes/asan-starter/assets/studio.json')
        .readAsBytesSync();
    final client = MockClient((request) async {
      return request.url.path.endsWith('/assets/studio.json')
          ? http.Response.bytes(sample, 200)
          : http.Response('', 404);
    });
    final controller = await createTestController(fresh: true, httpClient: client);

    await controller.initializeSite('sample', themeId: 'asan-starter');

    expect(await OfflineStore().readOfflineContent(), isNull);
    expect(controller.needsSetup, isTrue);
    expect(controller.message, contains('studio.fa.json'));
    expect(controller.messageIsError, isTrue);
  });

  testWidgets('Default UI language is English (LTR) and switches dynamically to Persian (RTL) across screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final controller = await createTestController(fresh: true);
    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    expect(controller.localeCode, 'en');
    expect(controller.l10n.textDirection, TextDirection.ltr);
    expect(find.text('Set Up Asan Studio'), findsOneWidget);

    await tester.tap(find.byType(LanguageSelectorButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('فارسی (Persian)').last);
    await tester.pumpAndSettle();

    expect(controller.localeCode, 'fa');
    expect(controller.l10n.textDirection, TextDirection.rtl);
    expect(controller.message, isNull);
    expect(find.text('راه‌اندازی Asan Studio'), findsOneWidget);
    expect(await OfflineStore().readLocaleCode(), 'fa');

    await controller.initializeSite('new-site', siteName: 'My Studio');
    controller.clearMessage();
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSelectorButton), findsOneWidget);
    expect(find.text('نمای کلی'), findsWidgets);

    await tester.tap(find.byType(LanguageSelectorButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();

    expect(controller.localeCode, 'en');
    expect(controller.l10n.textDirection, TextDirection.ltr);
    expect(controller.message, isNull);
    expect(find.text('Overview'), findsWidgets);
  });

  testWidgets('Standalone saves locally without a sync warning', (
    tester,
  ) async {
    final controller = await createTestController();
    controller.createPage(title: 'Local draft', slug: 'local-draft');
    expect(await controller.saveContent(), isTrue);
    expect(controller.dirty, isFalse);
    expect(controller.pendingSync, isFalse);

    final store = OfflineStore();
    await store.writeDraft(controller.content);
    await store.writePendingSync(true);
    var serverRequests = 0;
    final reopened = StudioController(
      store: store,
      mediaService: OfflineMediaService(store),
      api: StudioApiClient(
        httpClient: MockClient((_) async {
          serverRequests++;
          return http.Response('{}', 503);
        }),
      ),
    );
    await reopened.init();
    expect(serverRequests, 0);
    expect(reopened.content!.pages.single.title, 'Local draft');
    expect(reopened.dirty, isFalse);
    expect(reopened.pendingSync, isFalse);
    expect(await store.readPendingSync(), isFalse);

    await tester.pumpWidget(StudioAdminApp(controller: reopened));
    await tester.pumpAndSettle();
    expect(find.text('Offline mode (retry)'), findsNothing);
  });

  testWidgets('Publishing supports API token connection and Google username fallback without OAuth UI', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final controller = await createTestController();
    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Publish').first);
    await tester.pumpAndSettle();

    // Google fallback publish card is present for unconfigured Cloudflare; the token field stays collapsed until Advanced Options is expanded.
    expect(find.byKey(const ValueKey('cf_fallback_publish_btn')), findsOneWidget);
    expect(find.text('Cloudflare Pages Project Name'), findsNothing);
    expect(find.text('Connect with API Token'), findsNothing);

    final advancedOptions = find.text('Advanced Options');
    await tester.ensureVisible(advancedOptions);
    await tester.pumpAndSettle();
    await tester.tap(advancedOptions);
    await tester.pumpAndSettle();

    // API token is the only Cloudflare connection method: no OAuth UI at all.
    expect(find.text('Connect Cloudflare (OAuth)'), findsNothing);
    expect(find.text('Quick Sign-In (OAuth)'), findsNothing);
    expect(find.text('Complete OAuth Callback Manually'), findsNothing);
    final connect = find.widgetWithText(FilledButton, 'Connect with API Token');
    expect(connect, findsOneWidget);
    expect(tester.widget<FilledButton>(connect).onPressed, isNotNull);

    expect(find.text('API Token'), findsWidgets);
    expect(find.text('Cloudflare API Token Guide (domain-independent)'), findsOneWidget);
    expect(find.text('Create Token in Cloudflare'), findsOneWidget);
  });

  testWidgets('PublishScreen connects with API token, builds custom target, and reveals live URL after first publish', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    SharedPreferences.setMockInitialValues({});
    final store = OfflineStore();
    final api = _WidgetPublishingApi();
    final controller = StudioController(
      store: store,
      mediaService: OfflineMediaService(store),
      api: api,
    );
    await controller.init();
    await controller.initializeSite('new-site', siteName: 'Studio Demo');

    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Publish').first);
    await tester.pumpAndSettle();

    expect(find.text('https://studio-demo.pages.dev'), findsNothing);
    expect(find.text('Project ready to create: studio-demo'), findsOneWidget);
    final advancedOptions = find.text('Advanced Options');
    await tester.ensureVisible(advancedOptions);
    await tester.pumpAndSettle();
    await tester.tap(advancedOptions);
    await tester.pumpAndSettle();

    final tokenField = find.widgetWithText(TextField, 'API Token');
    expect(tokenField, findsOneWidget);
    await tester.ensureVisible(tokenField);
    await tester.pumpAndSettle();
    await tester.enterText(tokenField, 'cf-test-token');
    await tester.pumpAndSettle();
    final connectButton = find.widgetWithText(
      FilledButton,
      'Connect with API Token',
    );
    await tester.ensureVisible(connectButton);
    await tester.pumpAndSettle();
    await tester.tap(connectButton);
    await tester.pumpAndSettle();

    expect(controller.cloudflareStatus?.authenticated, isTrue);
    expect(find.text('Active account: Personal (API Token)'), findsOneWidget);
    expect(find.text('Disconnect'), findsOneWidget);
    expect(find.text('Connect with API Token'), findsNothing);

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Publish Production'),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final finished = Completer<void>();
      void onChange() {
        if (!controller.busy &&
            controller.publishedUrlForProvider('cloudflare-pages') != null &&
            !finished.isCompleted) {
          finished.complete();
        }
      }

      controller.addListener(onChange);
      try {
        await tester.tap(
          find.widgetWithText(FilledButton, 'Publish Production'),
        );
        await finished.future.timeout(const Duration(seconds: 5));
      } finally {
        controller.removeListener(onChange);
      }
    });
    await tester.pumpAndSettle();

    expect(find.text('Project ready to create: studio-demo'), findsNothing);
    expect(find.text('Live Site URL on Cloudflare Pages'), findsOneWidget);
    expect(find.text('https://studio-demo.pages.dev'), findsWidgets);
    expect(find.text('Open Live Site'), findsOneWidget);
  });

  testWidgets('PublishScreen switches cleanly between all four hosting providers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final controller = await createTestController();
    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Publish').first);
    await tester.pumpAndSettle();

    expect(find.text('Cloudflare Pages'), findsWidgets);

    await tester.tap(find.widgetWithText(ChoiceChip, 'GitHub Pages'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('gh_oauth_signin_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('gh_username_input')), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Access Token'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'ArvanCloud Object Storage'));
    await tester.pumpAndSettle();
    expect(find.text('Publish to ArvanCloud'), findsOneWidget);
    final arvanConnect = find.text('Verify & Connect ArvanCloud');
    await tester.ensureVisible(arvanConnect);
    await tester.pumpAndSettle();
    await tester.tap(arvanConnect);
    await tester.pumpAndSettle();
    expect(
      find.text('ArvanCloud Access Key and Secret Key are required.'),
      findsOneWidget,
    );

    final ftpProvider = find.widgetWithText(ChoiceChip, 'FTP / FTPS Server');
    await tester.ensureVisible(ftpProvider);
    await tester.pumpAndSettle();
    await tester.tap(ftpProvider);
    await tester.pumpAndSettle();
    expect(find.text('Upload via FTP'), findsOneWidget);
    final ftpConnect = find.text('Save & Test FTP');
    await tester.ensureVisible(ftpConnect);
    await tester.pumpAndSettle();
    await tester.tap(ftpConnect);
    await tester.pumpAndSettle();
    expect(
      find.text('FTP host, username, and password are required.'),
      findsOneWidget,
    );
  });

  testWidgets('Create page dialog closes without a controller error', (
    tester,
  ) async {
    final controller = await createTestController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  PagesScreen.showCreatePageDialog(context, controller),
              child: const Text('Open dialog'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'About us');
    await tester.enterText(find.byType(TextField).last, 'about-us');
    await tester.tap(find.text('Add'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
    final page = controller.content!.pages.singleWhere(
      (page) => page.slug == 'about-us',
    );
    expect(page.title, 'About us');
  });

  testWidgets(
    'DashboardShell renders full-height sidebar, clean header, uniform bottom bar, and clean preview/settings',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final controller = await createTestController();
      controller.updateSiteConfig(
        controller.content!.site.copyWith(name: 'My Studio'),
      );
      controller.createPage(title: 'About', slug: 'about');
      final col = controller.createCollection(
        name: 'Portfolio',
        slug: 'portfolio',
        kind: 'content',
        layout: 'grid',
        loading: 'show-more',
      );
      controller.addFieldToCollection(
        col.id,
        const CollectionFieldV2(
          id: 'tags-1',
          type: 'category',
          label: 'Tags',
          categories: [
            CollectionCategory(id: 'c1', name: 'Sculpture', slug: 'sculpture'),
          ],
        ),
      );

      await controller.flushDraft();
      await tester.pumpWidget(StudioAdminApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byType(MaterialApp), findsOneWidget);
      expect(find.byType(DashboardShell), findsOneWidget);
      expect(find.text('Unsaved changes'), findsNothing);
      expect(find.byTooltip('Save changes (Ctrl+S)'), findsOneWidget);
      expect(find.byType(LanguageSelectorButton), findsOneWidget);
      expect(find.byType(AiHelpAppBarButton), findsOneWidget);

      // Search bar button, header sitemap chevrons, and sidebar preview nav item are removed.
      expect(find.byType(StudioSearchButton), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('Preview'),
        ),
        findsNothing,
      );
      final sidebar = find.byType(ListView).first;
      expect(
        find.descendant(of: sidebar, matching: find.text('Settings')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sidebar, matching: find.text('Publish')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sidebar, matching: find.text('Overview')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sidebar, matching: find.text('Pages')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sidebar, matching: find.text('Collections')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);

      // Full-height sidebar extends from y=64 below AppBar.
      final sidebarTopLeft = tester.getTopLeft(find.byType(ListView));
      final appBarRect = tester.getRect(find.byType(AppBar));
      expect(appBarRect.height, 64);
      expect(sidebarTopLeft.dy, equals(64));

      // Top-right header preview button opens PreviewScreen without HTML export buttons.
      await tester.tap(find.byTooltip('Open live site preview'));
      await tester.pumpAndSettle();

      expect(find.text('Copy HTML'), findsNothing);
      expect(find.text('Export HTML'), findsNothing);
      expect(find.text('Export Static ZIP'), findsOneWidget);
      expect(find.text('Open Fullscreen'), findsOneWidget);

      // Fullscreen dialog also omits HTML copy/export buttons.
      await tester.tap(find.text('Open Fullscreen'));
      await tester.pumpAndSettle();
      expect(find.byType(OfflinePreviewDialog), findsOneWidget);
      expect(find.text('Copy HTML'), findsNothing);
      expect(find.text('Export HTML'), findsNothing);
      expect(find.text('Export Static ZIP'), findsWidgets);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      // Settings screen exposes AI field assistant buttons and clean bottom bar.
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(AiFieldButton), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(StudioBottomBarContainer),
          matching: find.bySubtype<TextButton>(),
        ),
        findsNothing,
      );
      expect(find.byTooltip('Go back'), findsOneWidget);
      expect(find.byTooltip('Discard unsaved changes'), findsOneWidget);
      expect(find.byTooltip('Save changes (Ctrl+S)'), findsOneWidget);

      // Collection settings uses tag terminology.
      controller.goTo('collection-settings:${col.id}');
      await tester.pumpAndSettle();
      expect(find.text('Tags'), findsWidgets);
    },
  );

  testWidgets('AppBar Help Guide opens complete guide and triggers the API-key-only dialog when asking AI', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final controller = await createTestController();
    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    // Open global Guide & AI Help dialog
    await tester.tap(find.byType(AiHelpAppBarButton));
    await tester.pumpAndSettle();
    expect(find.text('Asan Studio Guide & AI Assistant'), findsOneWidget);
    expect(find.byKey(const ValueKey('complete_studio_guide_tile')), findsOneWidget);
    expect(find.text('Ask AI Assistant'), findsOneWidget);

    // Asking AI without a saved key prompts the API-key-only inline dialog
    // (no Google sign-in).
    final questionField = find.byKey(const ValueKey('ai_help_question_input'));
    await tester.ensureVisible(questionField);
    await tester.enterText(
      questionField,
      'How do I add a portfolio collection?',
    );
    final sendBtn = find.byKey(const ValueKey('ai_help_send_btn'));
    await tester.ensureVisible(sendBtn);
    await tester.tap(sendBtn);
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

    expect(controller.hasGeminiApiKey, isTrue);
    expect(controller.message, 'Gemini API key saved on this device.');
    expect(find.byKey(const ValueKey('ai_gemini_key_feedback')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ai_gemini_key_continue_btn')));
    await tester.pumpAndSettle();

    // The key alone unlocks the AI ask; no Google sign-in happened.
    expect(controller.accountEmail, isNull);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('Tablet NavigationRail handles preview route cleanly', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(768, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final controller = await createTestController();
    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).destinations,
      hasLength(5),
    );
    await tester.tap(find.byTooltip('Open live site preview'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      isNull,
    );
    expect(find.text('Export Static ZIP'), findsOneWidget);
  });

  testWidgets('Mobile menu retains all items and language selector without AccountBadgeButton', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final controller = await createTestController();
    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    final navigationBar = tester.widget<NavigationBar>(
      find.byType(NavigationBar),
    );
    expect(navigationBar.destinations, hasLength(4));
    expect(find.byType(LanguageSelectorButton), findsOneWidget);

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();

    final drawer = find.byType(Drawer);
    expect(
      find.descendant(of: drawer, matching: find.text('Settings')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('Publish')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('Overview')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('Pages')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('Collections')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.byIcon(Icons.dark_mode_outlined)),
      findsOneWidget,
    );
  });

  testWidgets('ThemeSettingsPanel hides deleted corporate theme and exposes Page Editor AI button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final controller = await createTestController();
    controller.createPage(title: 'Home Story', slug: 'home-story');
    final page = controller.content!.pages.first;
    PageEditorScreen.addBlockToPage(controller, page, 'richText');
    await controller.flushDraft();

    expect(controller.selectedTheme.id, 'asan-starter');

    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    // Check Settings theme panel
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    expect(find.text('AsanStarter'), findsOneWidget);
    expect(find.text('Corporate'), findsNothing);
    expect(find.text('Create Theme with AI'), findsOneWidget);

    // Check Page Editor exposes AI writing & image button inside RichDocumentEditor
    controller.goTo('page:${page.id}');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rich_editor_ai_btn')), findsAtLeastNWidgets(1));
  });
}
