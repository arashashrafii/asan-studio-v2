import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:asan_studio/core/interfaces/studio_interfaces.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/local_hugo_engine.dart';
import 'package:asan_studio/services/media_reference_collector.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/state/studio_controller.dart';
import 'package:asan_studio/widgets/hugo_preview_frame.dart';

class _FakeMediaStorage implements OfflineMediaStorage {
  @override
  Future<Map<String, String>> readOfflineMediaMap() async => {};

  @override
  Future<void> writeOfflineMediaMap(Map<String, String> map) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Builds a controller whose Hugo builder is the injected test seam
  /// (the Pure-Dart renderer no longer exists; under FLUTTER_TEST the real
  /// embedded engine returns null by design).
  Future<({StudioController controller, OfflineMediaService mediaService})>
      buildController(HugoSiteBuilder builder) async {
    SharedPreferences.setMockInitialValues({});
    final store = OfflineStore();
    final mediaService = OfflineMediaService(store);
    final api = StudioApiClient(
      store: store,
      httpClient: MockClient((_) async => http.Response('[]', 200)),
    );
    final controller = StudioController(
      store: store,
      mediaService: mediaService,
      api: api,
      hugoBuilder: builder,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.initializeSite('new-site', siteName: 'Seam Studio');
    return (controller: controller, mediaService: mediaService);
  }

  test('listLocalHugoThemes discovers installed Hugo themes dynamically without deleted corporate', () async {
    final themes = await listLocalHugoThemes();
    expect(themes.map((t) => t.id), contains('asan-starter'));
    expect(themes.map((t) => t.id), isNot(contains('corporate')));

    final starter = themes.firstWhere((t) => t.id == 'asan-starter');
    expect(starter.name, 'AsanStarter');
    expect(starter.tokens['accent'], '#9b4937');
    expect(starter.previewBytes, isNotNull);
    expect(starter.previewBytes!.isNotEmpty, isTrue);
  });

  test('MediaReferenceCollector collects rich-image and page /media/ refs for Hugo staging', () async {
    const data = ContentV2(
      site: SiteConfig(
        name: 'استودیو <تست>',
        tagline: 'معرفی کوتاه',
        language: 'fa',
        direction: 'rtl',
      ),
      pages: [
        PageV2(
          id: 'p1',
          slug: 'home',
          title: 'خانه',
          published: true,
          description: DescriptionV2(source: 'manual', value: ''),
          blocks: [
            RichTextPageBlock(
              document: RichTextDocumentV2(
                blocks: [
                  RichFormattedBlock(
                    children: [
                      RichTextNode(text: 'متن <script>alert(1)</script>', marks: ['bold']),
                      RichImageNode(
                        media: MediaRef(
                          src: '/media/bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.webp',
                          alt: 'درون متن',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ImagePageBlock(
              media: MediaRef(
                src: '/media/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.webp',
                alt: 'تصویر',
              ),
            ),
          ],
        ),
      ],
    );

    expect(MediaReferenceCollector.collectReferencedMedia(data), {
      '/media/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.webp',
      '/media/bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.webp',
    });
  });

  test('Hugo builder seam: successful build caches files and stages /media/ bytes', () async {
    Map<String, Uint8List>? capturedMedia;
    String? capturedThemeId;
    final built = await buildController((
      contentJson,
      media, {
      String themeId = 'asan-starter',
    }) async {
      capturedMedia = media;
      capturedThemeId = themeId;
      return {
        'index.html': Uint8List.fromList(
          utf8.encode('<html><body>Seam OK</body></html>'),
        ),
      };
    });

    const mediaSrc = '/media/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.webp';
    built.mediaService.registerThemeStaticAssets({
      mediaSrc: Uint8List.fromList([0xFF, 0xD8, 0xFF]),
    });
    final page = built.controller.createPage(title: 'Home', slug: 'home');
    built.controller.updatePage(
      page.copyWith(
        published: true,
        blocks: const [
          ImagePageBlock(
            media: MediaRef(src: mediaSrc, alt: 'تصویر'),
          ),
        ],
      ),
    );

    await built.controller.buildLocalSite();

    expect(built.controller.messageIsError, isFalse);
    expect(built.controller.previewAvailable, isTrue);
    expect(
      utf8.decode(built.controller.previewFiles!['index.html']!),
      contains('Seam OK'),
    );
    expect(capturedMedia!.keys, contains(mediaSrc));
    expect(capturedThemeId, 'asan-starter');
  });

  test('Hugo builder seam: null engine result is a loud localized error and caches nothing', () async {
    final built = await buildController((
      contentJson,
      media, {
      String themeId = 'asan-starter',
    }) async =>
        null);

    await built.controller.buildLocalSite();

    expect(built.controller.previewAvailable, isFalse);
    expect(built.controller.previewFiles, isNull);
    expect(built.controller.messageIsError, isTrue);
    expect(
      built.controller.message,
      contains('Embedded Hugo engine unavailable'),
    );
  });

  test('Hugo builder seam: engine throw is wrapped as a localized build failure', () async {
    final built = await buildController((
      contentJson,
      media, {
      String themeId = 'asan-starter',
    }) async =>
        throw StateError('engine exploded'));

    await built.controller.buildLocalSite();

    expect(built.controller.previewAvailable, isFalse);
    expect(built.controller.previewFiles, isNull);
    expect(built.controller.messageIsError, isTrue);
    expect(built.controller.message, contains('Embedded Hugo build failed'));
    expect(built.controller.message, contains('engine exploded'));
  });

  test('theme-static assets resolve through OfflineMediaService registry', () {
    final service = OfflineMediaService(_FakeMediaStorage());
    final jpg = Uint8List.fromList([0xFF, 0xD8, 0xFF]);
    final logo = Uint8List.fromList(utf8.encode('<svg/>'));

    // Before registration, /images/ srcs are not bundled CMS media.
    expect(service.bytesForSrc('/images/sample-1.jpg'), isNull);
    expect(service.bundledAssetForSrc('/images/sample-1.jpg'), isNull);

    service.registerThemeStaticAssets({
      '/images/sample-1.jpg': jpg,
      '/images/logo.svg': logo,
    });

    expect(service.bytesForSrc('/images/sample-1.jpg'), jpg);
    expect(service.themeStaticBytesForSrc('/images/logo.svg'), logo);
    // User-media behavior is unchanged.
    expect(service.bytesForSrc('/media/unknown.webp'), isNull);
  });

  testWidgets('HugoPreviewFrame renders unified output summary in headless test mode', (
    tester,
  ) async {
    final files = <String, Uint8List>{
      'index.html': Uint8List.fromList(
        utf8.encode('<html><head><title>AsanStarter Preview</title></head><body>Hi</body></html>'),
      ),
      'about/index.html': Uint8List.fromList(utf8.encode('<html><body>About</body></html>')),
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HugoPreviewFrame(files: files)),
      ),
    );
    await tester.pump();

    expect(find.text('AsanStarter Preview'), findsOneWidget);
    expect(find.textContaining('2 files, 2 HTML routes'), findsOneWidget);
  });
}
