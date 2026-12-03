import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/services/offline_preview_builder.dart';

void main() {
  test('buildOfflinePreviewHtml escapes HTML and renders RTL published blocks', () {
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

    final html = buildOfflinePreviewHtml(
      data,
      resolveMediaSrc: (src) => 'data:image/png;base64,TEST#$src',
    );

    expect(html.contains('dir="rtl"'), isTrue);
    expect(html.contains('استودیو &lt;تست&gt;'), isTrue);
    expect(html.contains('<script>'), isFalse);
    expect(html.contains('data:image/png;base64,TEST#/media/aaaaaaaa'), isTrue);
    expect(html.contains('<strong>متن &lt;script&gt;alert(1)&lt;/script&gt;</strong>'), isTrue);
  });
}
