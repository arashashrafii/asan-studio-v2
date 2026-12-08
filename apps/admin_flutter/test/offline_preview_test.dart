import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/services/local_hugo_engine.dart';
import 'package:asan_studio/services/static_site_generator.dart';
import 'package:asan_studio/widgets/hugo_preview_frame.dart';

void main() {
  test('listLocalHugoThemes discovers installed Hugo themes dynamically', () async {
    final themes = await listLocalHugoThemes();
    expect(themes.map((t) => t.id), containsAll(['asan-starter', 'corporate']));

    final corporate = themes.firstWhere((t) => t.id == 'corporate');
    expect(corporate.name, 'Corporate');
    expect(corporate.tokens['accent'], '#1e40af');
    expect(corporate.previewBytes, isNotNull);
    expect(corporate.previewBytes!.isNotEmpty, isTrue);
  });

  test('StaticSiteGenerator escapes HTML, renders RTL blocks, and applies theme tokens', () async {
    final themes = await listLocalHugoThemes();
    final corporate = themes.firstWhere((t) => t.id == 'corporate');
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

    final files = StaticSiteGenerator.generate(
      data,
      tokens: StaticSiteDesignTokens.fromTheme(corporate),
    );
    final html = utf8.decode(files['index.html']!);
    final css = utf8.decode(files['assets/atelier.css']!);

    expect(html.contains('dir="rtl"'), isTrue);
    expect(html.contains('استودیو &lt;تست&gt;'), isTrue);
    expect(html.contains('<script>'), isFalse);
    expect(html.contains('/media/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.webp'), isTrue);
    expect(html.contains('<strong>متن &lt;script&gt;alert(1)&lt;/script&gt;</strong>'), isTrue);
    expect(css.contains('#1e40af'), isTrue);
    expect(css.contains('#f8fafc'), isTrue);
  });

  testWidgets('HugoPreviewFrame renders unified output summary in headless test mode', (
    tester,
  ) async {
    final files = <String, Uint8List>{
      'index.html': Uint8List.fromList(
        utf8.encode('<html><head><title>Corporate Preview</title></head><body>Hi</body></html>'),
      ),
      'about/index.html': Uint8List.fromList(utf8.encode('<html><body>About</body></html>')),
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HugoPreviewFrame(files: files)),
      ),
    );
    await tester.pump();

    expect(find.text('Corporate Preview'), findsOneWidget);
    expect(find.textContaining('2 files, 2 HTML routes'), findsOneWidget);
  });
}
