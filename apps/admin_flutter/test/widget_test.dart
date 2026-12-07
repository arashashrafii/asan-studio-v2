import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asan_studio/main.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/screens/dashboard_shell.dart';
import 'package:asan_studio/screens/pages_screen.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/services/personal_site_sample.dart';
import 'package:asan_studio/state/studio_controller.dart';
import 'package:asan_studio/widgets/account_signin_dialog.dart';
import 'package:asan_studio/widgets/ai_field_chat_sheet.dart';
import 'package:asan_studio/widgets/help_dialog.dart';
import 'package:asan_studio/widgets/language_selector_button.dart';
import 'package:asan_studio/widgets/offline_preview_dialog.dart';
import 'package:asan_studio/widgets/search_bar_widget.dart';
import 'package:asan_studio/widgets/studio_ui.dart';

class _WidgetPublishingApi extends StudioApiClient {
  bool _pending = false;
  bool _connected = false;
  String? _authMode;
  String? _projectName;

  @override
  bool get cloudflareOAuthConfigured => true;

  @override
  Future<bool> hasPendingCloudflareAuth() async => _pending;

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
  Future<void> connectCloudflare() async {
    _pending = true;
    throw const ApiException('Sign-in window closed.');
  }

  @override
  Future<void> connectCloudflareWithToken(String token) async {
    _pending = false;
    _connected = true;
    _authMode = 'api_token';
  }

  @override
  Future<void> completeCloudflareCallback(String callbackUrl) async {
    _pending = false;
    _connected = true;
    _authMode = 'oauth';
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
    _pending = false;
    _connected = false;
    _authMode = null;
    _projectName = null;
  }
}

void main() {
  Future<StudioController> createTestController({bool fresh = false}) async {
    SharedPreferences.setMockInitialValues({});
    final store = OfflineStore();
    final mediaService = OfflineMediaService(store);
    final api = StudioApiClient();
    final controller = StudioController(
      store: store,
      mediaService: mediaService,
      api: api,
    );
    addTearDown(controller.dispose);
    await controller.init();
    if (!fresh) await controller.initializeSite('new-site');
    return controller;
  }

  for (final withSample in [false, true]) {
    testWidgets('Offline setup persists the site (sample: $withSample)', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(393, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = await createTestController(fresh: true);
      await tester.pumpWidget(StudioAdminApp(controller: controller));
      await tester.pump();
      for (final w in find.descendant(of: find.byType(AppBar), matching: find.byType(IconButton)).evaluate()) {
        debugPrint('AppBar IconButton size=${w.size} tooltip=${(w.widget as IconButton).tooltip}');
      }
      for (final w in find.descendant(of: find.byType(AppBar), matching: find.byType(LanguageSelectorButton)).evaluate()) {
        debugPrint('AppBar Lang size=${w.size}');
      }
      for (final w in find.descendant(of: find.byType(AppBar), matching: find.byType(AccountBadgeButton)).evaluate()) {
        debugPrint('AppBar Account size=${w.size}');
      }
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(controller.needsSetup, isTrue);
      expect(controller.localeCode, 'en');
      expect(find.byType(LanguageSelectorButton), findsOneWidget);
      expect(find.text('Set Up Asan Studio').hitTestable(), findsOneWidget);
      expect(find.text('Empty Site'), findsOneWidget);
      expect(find.text('Sample Data'), findsOneWidget);

      final previews = find.byType(Image).hitTestable();
      expect(previews, findsAtLeastNWidgets(1));
      expect(tester.getSize(previews.first).width, greaterThan(200));
      final atelier = find.widgetWithText(ListTile, 'Atelier');
      final corporate = find.widgetWithText(ListTile, 'Corporate');
      expect(atelier, findsOneWidget);
      expect(corporate, findsOneWidget);
      expect(tester.widget<ListTile>(atelier).selected, isFalse);
      expect(tester.widget<ListTile>(corporate).selected, isFalse);
      await tester.ensureVisible(atelier);
      await tester.tap(atelier);
      await tester.pumpAndSettle();
      expect(tester.widget<ListTile>(atelier).selected, isTrue);
      final sample = withSample
          ? await tester.runAsync(createPersonalSiteSample)
          : null;
      final continueButton = find.text(withSample ? 'Sample Data' : 'Empty Site');
      await tester.ensureVisible(continueButton);
      await tester.runAsync(() async {
        final finished = Completer<void>();
        void onChange() {
          if (!controller.busy && !finished.isCompleted) finished.complete();
        }

        controller.addListener(onChange);
        try {
          await tester.tap(continueButton);
          await finished.future.timeout(const Duration(seconds: 5));
        } finally {
          controller.removeListener(onChange);
        }
      });
      await tester.pumpAndSettle();

      expect(controller.needsSetup, isFalse);
      final saved = (await OfflineStore().readOfflineContent())!;
      if (sample != null) {
        expect(saved.toJson(), sample.toJson());
      } else {
        expect(saved.pages, isEmpty);
        expect(saved.collections, isEmpty);
        expect(saved.items, isEmpty);
      }
      expect(validateContentV2(saved), isEmpty);
      await controller.init();
      expect(controller.needsSetup, isFalse);
      expect(controller.content!.toJson(), saved.toJson());
    });
  }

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
    expect(controller.localizations.textDirection, TextDirection.rtl);
    expect(find.text('راه‌اندازی Asan Studio'), findsOneWidget);
    expect(await OfflineStore().readUiLanguage(), 'fa');

    await controller.initializeSite('new-site', siteName: 'My Studio');
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSelectorButton), findsOneWidget);
    expect(find.text('نمای کلی'), findsWidgets);

    await tester.tap(find.byType(LanguageSelectorButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();

    expect(controller.localeCode, 'en');
    expect(controller.localizations.textDirection, TextDirection.ltr);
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

  testWidgets('Publishing supports OAuth, API token, and Google username fallback without API key UI', (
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

    // Google fallback publish card is present for unconfigured Cloudflare.
    expect(find.byKey(const ValueKey('cf_fallback_publish_btn')), findsOneWidget);

    final connect = find.widgetWithText(FilledButton, 'Connect Cloudflare (OAuth)');
    expect(connect, findsOneWidget);
    expect(tester.widget<FilledButton>(connect).onPressed, isNotNull);
    expect(find.text('Cloudflare Pages Project Name'), findsNothing);
    expect(find.text('API Token (domain-independent)'), findsNothing);

    final advancedOptions = find.text('Advanced Options');
    await tester.ensureVisible(advancedOptions);
    await tester.pumpAndSettle();
    await tester.tap(advancedOptions);
    await tester.pumpAndSettle();
    expect(find.text('Quick Sign-In (OAuth)'), findsOneWidget);
    expect(find.text('API Token (domain-independent)'), findsOneWidget);
    expect(find.text('Complete OAuth Callback Manually'), findsNothing);

    final tokenOption = find.widgetWithText(
      ChoiceChip,
      'API Token (domain-independent)',
    );
    await tester.ensureVisible(tokenOption);
    await tester.pumpAndSettle();
    await tester.tap(tokenOption);
    await tester.pumpAndSettle();

    expect(find.text('API Token'), findsWidgets);
    expect(find.text('Cloudflare API Token Guide (domain-independent)'), findsOneWidget);
    expect(find.text('Create Token in Cloudflare'), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, 'Connect with API Token'),
      findsOneWidget,
    );
  });

  testWidgets('PublishScreen completes OAuth, builds custom target, and reveals live URL after first publish', (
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
    final connectButton = find.widgetWithText(
      FilledButton,
      'Connect Cloudflare (OAuth)',
    );
    await tester.ensureVisible(connectButton);
    await tester.pumpAndSettle();
    await tester.tap(connectButton);
    await tester.pumpAndSettle();

    expect(find.text('Complete OAuth Callback Manually'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'https://asan-studio.raynab.ir/oauth/callback?code=abc&state=xyz',
    );
    await tester.ensureVisible(find.text('Complete Connection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete Connection'));
    await tester.pumpAndSettle();

    expect(controller.cloudflareStatus?.authenticated, isTrue);
    expect(find.text('Active account: Personal (OAuth)'), findsOneWidget);
    expect(find.text('Disconnect'), findsOneWidget);
    expect(find.text('Complete OAuth Callback Manually'), findsNothing);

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
    expect(find.text('Connect GitHub'), findsOneWidget);
    expect(find.byKey(const ValueKey('gh_fallback_publish_btn')), findsOneWidget);
    expect(find.text('Repository Name (optional)'), findsNothing);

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
      expect(find.byType(AccountBadgeButton), findsOneWidget);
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

  testWidgets('Google Sign-In session and AI Help Q&A dialogs work from AppBar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final controller = await createTestController();
    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    // Open Google Account session dialog
    await tester.tap(find.byType(AccountBadgeButton));
    await tester.pumpAndSettle();
    expect(find.text('Google Account Session'), findsOneWidget);
    expect(find.textContaining('API key'), findsWidgets);
    await tester.enterText(
      find.byType(TextField).last,
      'artist@gmail.com',
    );
    await tester.tap(find.text('Use This Account'));
    await tester.pumpAndSettle();

    expect(controller.accountEmail, 'artist@gmail.com');
    expect(find.text('artist'), findsOneWidget);

    // Open global AI Guide & Help dialog
    await tester.tap(find.byType(AiHelpAppBarButton));
    await tester.pumpAndSettle();
    expect(find.text('Asan Studio AI Guide'), findsOneWidget);
    expect(find.text('Ask AI Assistant'), findsOneWidget);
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

  testWidgets('Mobile menu retains all items, language selector, and sign-in', (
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
      find.descendant(of: drawer, matching: find.byType(AccountBadgeButton)),
      findsOneWidget,
    );
  });

  testWidgets('ThemeSettingsPanel lists Hugo themes dynamically and switches active theme', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final controller = await createTestController();
    expect(controller.selectedTheme.id, 'atelier');

    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();

    expect(find.text('Atelier'), findsOneWidget);
    expect(find.text('Corporate'), findsOneWidget);
    expect(find.text('Create New Theme with AI'), findsOneWidget);

    final corporateOption = find.text('Corporate');
    await tester.ensureVisible(corporateOption);
    await tester.pumpAndSettle();
    await tester.tap(corporateOption);
    await tester.pumpAndSettle();

    final applyButton = find.widgetWithText(FilledButton, 'Apply theme');
    await tester.ensureVisible(applyButton);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(applyButton);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(controller.selectedTheme.id, 'corporate');
    expect(find.text('Theme "Corporate" is now active.'), findsOneWidget);
    expect((await OfflineStore().readOfflineTheme()).id, 'corporate');
    expect(controller.previewFiles, isNotNull);
  });
}
