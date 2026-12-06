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
import 'package:asan_studio/widgets/offline_preview_dialog.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/services/personal_site_sample.dart';
import 'package:asan_studio/state/studio_controller.dart';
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
    throw const ApiException('پنجره ورود بسته شد.');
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
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(controller.needsSetup, isTrue);
      expect(find.text('راه‌اندازی Asan Studio').hitTestable(), findsOneWidget);
      expect(find.text('سایت خالی'), findsOneWidget);
      expect(find.text('داده نمونه'), findsOneWidget);
      final previews = find.byType(Image).hitTestable();
      expect(previews, findsNWidgets(2));
      expect(tester.getSize(previews.first).width, greaterThan(200));
      final atelier = find.widgetWithText(ListTile, 'Atelier');
      final corporate = find.widgetWithText(ListTile, 'Corporate');
      expect(atelier, findsOneWidget);
      expect(corporate, findsOneWidget);
      expect(tester.widget<ListTile>(atelier).selected, isFalse);
      expect(tester.widget<ListTile>(corporate).selected, isFalse);
      await tester.tap(atelier);
      await tester.pumpAndSettle();
      expect(tester.widget<ListTile>(atelier).selected, isTrue);
      final sample = withSample
          ? await tester.runAsync(createPersonalSiteSample)
          : null;
      final continueButton = find.text(withSample ? 'داده نمونه' : 'سایت خالی');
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

  testWidgets('Standalone saves locally without a sync warning', (
    tester,
  ) async {
    final controller = await createTestController();
    controller.createPage(title: 'Local draft', slug: 'local-draft');
    expect(await controller.saveContent(), isTrue);
    expect(controller.dirty, isFalse);
    expect(controller.pendingSync, isFalse);

    final store = OfflineStore();
    // Older app versions marked a standalone save as pending sync.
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
    expect(find.text('حالت آفلاین (تلاش مجدد)'), findsNothing);
  });

  testWidgets('Publishing supports both OAuth and domain-independent API token with token guidance', (
    tester,
  ) async {
    final controller = await createTestController();
    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('انتشار').first);
    await tester.pumpAndSettle();

    final connect = find.widgetWithText(FilledButton, 'Connect Cloudflare');
    expect(connect, findsOneWidget);
    expect(tester.widget<FilledButton>(connect).onPressed, isNotNull);
    expect(find.text('نام پروژه Cloudflare Pages'), findsNothing);
    expect(find.text('اتصال با توکن API (مستقل از دامنه)'), findsNothing);
    final advancedOptions = find.text('گزینه‌های پیشرفته');
    await tester.ensureVisible(advancedOptions);
    await tester.pumpAndSettle();
    await tester.tap(advancedOptions);
    await tester.pumpAndSettle();
    expect(find.text('ورود سریع (OAuth)'), findsOneWidget);
    expect(find.text('اتصال با توکن API (مستقل از دامنه)'), findsOneWidget);
    expect(find.text('تکمیل دستی بازگشت OAuth'), findsNothing);

    final tokenOption = find.widgetWithText(
      ChoiceChip,
      'اتصال با توکن API (مستقل از دامنه)',
    );
    await tester.ensureVisible(tokenOption);
    await tester.pumpAndSettle();
    await tester.tap(tokenOption);
    await tester.pumpAndSettle();

    expect(find.text('توکن API کلودفلر'), findsOneWidget);
    expect(find.text('راهنمای ساخت توکن Cloudflare (مستقل از دامنه)'), findsOneWidget);
    expect(find.text('ساخت توکن در Cloudflare'), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, 'اتصال با توکن Cloudflare'),
      findsOneWidget,
    );
  });

  testWidgets('PublishScreen completes OAuth, builds custom target, and reveals live URL after first publish', (
    tester,
  ) async {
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

    await tester.tap(find.text('انتشار').first);
    await tester.pumpAndSettle();

    expect(find.text('https://studio-demo.pages.dev'), findsNothing);
    expect(find.text('پروژه آمادهٔ ساخت: studio-demo'), findsOneWidget);
    final connectButton = find.widgetWithText(
      FilledButton,
      'Connect Cloudflare',
    );
    await tester.ensureVisible(connectButton);
    await tester.pumpAndSettle();
    await tester.tap(connectButton);
    await tester.pumpAndSettle();

    expect(find.text('تکمیل دستی بازگشت OAuth'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'https://asan-studio.raynab.ir/oauth/callback?code=abc&state=xyz',
    );
    await tester.ensureVisible(find.text('تکمیل اتصال'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تکمیل اتصال'));
    await tester.pumpAndSettle();

    expect(controller.cloudflareStatus?.authenticated, isTrue);
    expect(find.text('حساب فعال: Personal (OAuth)'), findsOneWidget);
    expect(find.text('قطع اتصال'), findsOneWidget);
    expect(find.text('تکمیل دستی بازگشت OAuth'), findsNothing);

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'انتشار در Cloudflare'),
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
          find.widgetWithText(FilledButton, 'انتشار در Cloudflare'),
        );
        await finished.future.timeout(const Duration(seconds: 5));
      } finally {
        controller.removeListener(onChange);
      }
    });
    await tester.pumpAndSettle();

    expect(find.text('پروژه آمادهٔ ساخت: studio-demo'), findsNothing);
    expect(find.text('نشانی زنده سایت در Cloudflare Pages'), findsOneWidget);
    expect(find.text('https://studio-demo.pages.dev'), findsWidgets);
    expect(find.text('باز کردن سایت منتشرشده'), findsOneWidget);
  });

  testWidgets('PublishScreen switches cleanly between all four hosting providers', (
    tester,
  ) async {
    final controller = await createTestController();
    await tester.pumpWidget(StudioAdminApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('انتشار').first);
    await tester.pumpAndSettle();

    expect(find.text('Cloudflare Pages'), findsWidgets);

    await tester.tap(find.widgetWithText(ChoiceChip, 'GitHub Pages'));
    await tester.pumpAndSettle();
    expect(find.text('اتصال به GitHub'), findsOneWidget);
    expect(find.text('نام مخزن GitHub'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'ابر آروان'));
    await tester.pumpAndSettle();
    expect(find.text('انتشار در ابر آروان'), findsOneWidget);
    final arvanConnect = find.text('اتصال به ابر آروان');
    await tester.ensureVisible(arvanConnect);
    await tester.pumpAndSettle();
    await tester.tap(arvanConnect);
    await tester.pumpAndSettle();
    expect(
      find.text('Access Key و Secret Key ابر آروان الزامی هستند.'),
      findsOneWidget,
    );

    final ftpProvider = find.widgetWithText(ChoiceChip, 'FTP / FTPS');
    await tester.ensureVisible(ftpProvider);
    await tester.pumpAndSettle();
    await tester.tap(ftpProvider);
    await tester.pumpAndSettle();
    expect(find.text('انتشار روی FTP'), findsOneWidget);
    final ftpConnect = find.text('بررسی و ذخیره اتصال');
    await tester.ensureVisible(ftpConnect);
    await tester.pumpAndSettle();
    await tester.tap(ftpConnect);
    await tester.pumpAndSettle();
    expect(
      find.text('آدرس سرور، نام کاربری و رمز عبور FTP الزامی هستند.'),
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
    await tester.tap(find.text('افزودن'));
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
          label: 'برچسب‌ها',
          categories: [
            CollectionCategory(id: 'c1', name: 'Sculpture', slug: 'sculpture'),
          ],
        ),
      );

      await tester.pumpWidget(StudioAdminApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byType(MaterialApp), findsOneWidget);
      expect(find.byType(DashboardShell), findsOneWidget);
      expect(find.text('تغییرات ذخیره‌نشده دارید (Ctrl+S)'), findsNothing);
      expect(find.byTooltip('ذخیره تغییرات (Ctrl+S)'), findsOneWidget);

      // Search bar button, header sitemap chevrons, and sidebar preview nav item are removed.
      expect(find.byType(StudioSearchButton), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('پیش‌نمایش سایت'),
        ),
        findsNothing,
      );
      final sidebar = find.byType(ListView).first;
      expect(
        find.descendant(of: sidebar, matching: find.text('تنظیمات')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sidebar, matching: find.text('انتشار')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sidebar, matching: find.text('نمای کلی')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sidebar, matching: find.text('صفحه‌ها')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sidebar, matching: find.text('مجموعه‌ها')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);

      // Full-height sidebar extends from y=0 to y=800 beside the AppBar.
      final sidebarTopLeft = tester.getTopLeft(find.byType(ListView));
      final appBarRect = tester.getRect(find.byType(AppBar));
      expect(appBarRect.height, 64);
      expect(sidebarTopLeft.dy, equals(64));

      // Top-right header preview button opens PreviewScreen without HTML export buttons.
      await tester.tap(find.byTooltip('پیش‌نمایش سایت'));
      await tester.pumpAndSettle();

      expect(find.text('کپی HTML'), findsNothing);
      expect(find.text('خروجی HTML'), findsNothing);
      expect(find.text('خروجی ZIP سایت'), findsOneWidget);
      expect(find.text('نمای تمام‌صفحه'), findsOneWidget);

      // Fullscreen dialog also omits HTML copy/export buttons.
      await tester.tap(find.text('نمای تمام‌صفحه'));
      await tester.pumpAndSettle();
      expect(find.byType(OfflinePreviewDialog), findsOneWidget);
      expect(find.text('کپی HTML'), findsNothing);
      expect(find.text('خروجی HTML'), findsNothing);
      expect(find.text('خروجی ZIP سایت'), findsWidgets);
      await tester.tap(find.byTooltip('بازگشت به استودیو'));
      await tester.pumpAndSettle();

      // Settings screen omits optional server sync card and renders framed bottom bar buttons.
      await tester.tap(find.text('تنظیمات'));
      await tester.pumpAndSettle();
      expect(
        find.text('اتصال به سرور همگام‌سازی و انتشار (اختیاری)'),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(StudioBottomBarContainer),
          matching: find.bySubtype<TextButton>(),
        ),
        findsNothing,
      );
      expect(find.byTooltip('بازگشت به صفحه قبل'), findsOneWidget);
      expect(find.byTooltip('لغو تغییرات ذخیره‌نشده'), findsOneWidget);
      expect(find.byTooltip('ذخیره تغییرات (Ctrl+S)'), findsOneWidget);

      // Collection settings uses tag terminology without "دسته‌بندی".
      controller.goTo('collection-settings:${col.id}');
      await tester.pumpAndSettle();
      expect(find.text('مدیریت برچسب‌ها'), findsOneWidget);
      expect(find.textContaining('دسته‌بندی'), findsNothing);
    },
  );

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
    await tester.tap(find.byTooltip('پیش‌نمایش سایت'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      isNull,
    );
    expect(find.text('خروجی ZIP سایت'), findsOneWidget);
  });

  testWidgets('Mobile menu retains all items with renamed settings/publish', (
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

    await tester.tap(find.byTooltip('منو'));
    await tester.pumpAndSettle();

    final drawer = find.byType(Drawer);
    expect(
      find.descendant(of: drawer, matching: find.text('تنظیمات')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('انتشار')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('نمای کلی')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('صفحه‌ها')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('مجموعه‌ها')),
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

    await tester.tap(find.text('تنظیمات').first);
    await tester.pumpAndSettle();

    expect(find.text('Atelier'), findsOneWidget);
    expect(find.text('Corporate'), findsOneWidget);

    await tester.tap(find.text('Corporate'));
    await tester.pumpAndSettle();

    final applyButton = find.widgetWithText(FilledButton, 'اعمال قالب');
    await tester.ensureVisible(applyButton);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(applyButton);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(controller.selectedTheme.id, 'corporate');
    expect((await OfflineStore().readOfflineTheme()).id, 'corporate');
    expect(controller.previewFiles, isNotNull);
  });
}
