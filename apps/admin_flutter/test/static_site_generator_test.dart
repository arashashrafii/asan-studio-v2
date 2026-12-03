import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/services/pure_dart_zip.dart';
import 'package:asan_studio/services/static_site_generator.dart';

void main() {
  group('PureDartZip', () {
    test('computes standard IEEE CRC32', () {
      final bytes = Uint8List.fromList(utf8.encode('123456789'));
      expect(PureDartZip.crc32(bytes), 0xCBF43926);
    });

    test('encodes sorted PKZIP with local header, central directory, and EOCD', () {
      final zipBytes = PureDartZip.encode({
        'z/last.txt': Uint8List.fromList(utf8.encode('last')),
        'a/first.html': Uint8List.fromList(utf8.encode('<h1>سلام</h1>')),
      }, modifiedAt: DateTime.utc(2026, 1, 15, 10, 30, 0));

      // Local file header signature PK\x03\x04 at offset 0
      expect(zipBytes.sublist(0, 4), [0x50, 0x4B, 0x03, 0x04]);
      // Sorted: 'a/first.html' comes before 'z/last.txt'
      final firstIndex = utf8.decode(zipBytes, allowMalformed: true).indexOf('a/first.html');
      final lastIndex = utf8.decode(zipBytes, allowMalformed: true).indexOf('z/last.txt');
      expect(firstIndex, greaterThan(0));
      expect(lastIndex, greaterThan(firstIndex));

      // UTF-8 general purpose bit flag (0x0800) in local file header
      final bd = ByteData.sublistView(zipBytes);
      expect(bd.getUint16(6, Endian.little) & 0x0800, 0x0800);

      // End of central directory signature PK\x05\x06 near end (22 bytes)
      final eocdOffset = zipBytes.length - 22;
      expect(zipBytes.sublist(eocdOffset, eocdOffset + 4), [0x50, 0x4B, 0x05, 0x06]);
      expect(bd.getUint16(eocdOffset + 8, Endian.little), 2);
      expect(bd.getUint16(eocdOffset + 10, Endian.little), 2);
    });

    test('rejects path traversal and invalid archive entry paths', () {
      expect(() => PureDartZip.encode({'../secret.txt': Uint8List(1)}), throwsArgumentError);
      expect(() => PureDartZip.encode({'/leading.txt': Uint8List(1)}), throwsArgumentError);
      expect(() => PureDartZip.encode({r'win\path.txt': Uint8List(1)}), throwsArgumentError);
      expect(() => PureDartZip.encode({'': Uint8List(1)}), throwsArgumentError);
    });
  });

  group('StaticSiteGenerator', () {
    test('generates multi-page Atelier site, media extensions, sitemap, and XSS-safe HTML', () {
      const jpgHeader = [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10];
      const pngHeader = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

      const imgA = '/media/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.webp';
      const imgB = '/media/bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.webp';

      const content = ContentV2(
        site: SiteConfig(
          name: 'استودیو <تست>',
          tagline: 'معماری معاصر',
          email: 'info@example.com',
          phone: '+9821000000',
          language: 'fa',
          direction: 'rtl',
        ),
        pages: [
          PageV2(
            id: 'p-home',
            slug: 'home',
            title: 'خانه',
            published: true,
            description: DescriptionV2(source: 'manual', value: 'خوش آمدید'),
            blocks: [
              RichTextPageBlock(
                document: RichTextDocumentV2(
                  blocks: [
                    RichFormattedBlock(
                      type: 'paragraph',
                      children: [
                        RichTextNode(
                          text: 'متن <script>alert(1)</script>',
                          marks: ['bold'],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              ImagePageBlock(
                media: MediaRef(src: imgA, alt: 'نمای اصلی', title: 'تصویر خانه'),
              ),
            ],
          ),
          PageV2(
            id: 'p-draft',
            slug: 'draft-secret',
            title: 'پیش‌نویس',
            published: false,
            description: DescriptionV2(source: 'manual', value: ''),
            blocks: [],
          ),
        ],
        collections: [
          CollectionV2(
            id: 'c-gallery',
            slug: 'photos',
            routeBase: 'photo',
            name: 'گالری عکس',
            kind: 'gallery',
            listLayout: 'grid',
            loading: 'pagination',
            pageSize: 1,
            fields: [
              CollectionFieldV2(
                id: 'f-cat',
                type: 'category',
                label: 'برچسب‌ها',
                categories: [
                  CollectionCategory(id: 'cat-1', slug: 'interior', name: 'داخلی'),
                ],
              ),
              CollectionFieldV2(id: 'f-img', type: 'gallery', label: 'تصویر'),
              CollectionFieldV2(id: 'f-link', type: 'link', label: 'لینک'),
            ],
          ),
        ],
        items: [
          CollectionItemV2(
            id: 'i-1',
            collectionId: 'c-gallery',
            slug: 'first-shot',
            published: true,
            title: 'عکس اول',
            description: DescriptionV2(source: 'manual', value: 'توضیح اول'),
            values: {
              'f-cat': ['cat-1'],
              'f-img': [
                {'src': imgB, 'alt': 'عکس گالری'}
              ],
              'f-link': {'label': 'XSS Link', 'href': 'javascript:alert(1)'},
            },
          ),
          CollectionItemV2(
            id: 'i-2',
            collectionId: 'c-gallery',
            slug: 'second-shot',
            published: true,
            title: 'عکس دوم',
            description: DescriptionV2(source: 'manual', value: ''),
            values: {
              'f-img': [
                {'src': imgB, 'alt': 'عکس دوم'}
              ],
            },
          ),
        ],
      );

      final files = StaticSiteGenerator.generate(
        content,
        mediaBytes: {
          imgA: Uint8List.fromList(jpgHeader),
          imgB: Uint8List.fromList(pngHeader),
        },
        now: DateTime.utc(2026, 1, 1),
      );

      expect(files.containsKey('index.html'), isTrue);
      expect(files.containsKey('home/index.html'), isTrue);
      expect(files.containsKey('draft-secret/index.html'), isFalse);
      expect(files.containsKey('photos/index.html'), isTrue);
      expect(files.containsKey('photos/page/2/index.html'), isTrue);
      expect(files.containsKey('photo/first-shot/index.html'), isTrue);
      expect(files.containsKey('photo/second-shot/index.html'), isTrue);
      expect(files.containsKey('projects/index.html'), isTrue);
      expect(files.containsKey('404.html'), isTrue);
      expect(files.containsKey('assets/atelier.css'), isTrue);
      expect(files.containsKey('robots.txt'), isTrue);
      expect(files.containsKey('sitemap.xml'), isTrue);
      expect(files.containsKey('favicon.svg'), isTrue);

      // Media extensions normalized to match actual image bytes
      expect(files.containsKey('media/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.jpg'), isTrue);
      expect(files.containsKey('media/bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.png'), isTrue);

      final homeHtml = utf8.decode(files['index.html']!);
      expect(homeHtml.contains('dir="rtl"'), isTrue);
      expect(homeHtml.contains('استودیو &lt;تست&gt;'), isTrue);
      expect(homeHtml.contains('<script>alert(1)'), isFalse);
      expect(homeHtml.contains('/media/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.jpg'), isTrue);

      final item1Html = utf8.decode(files['photo/first-shot/index.html']!);
      expect(item1Html.contains('javascript:alert(1)'), isFalse);
      expect(item1Html.contains('href="/photo/second-shot/"'), isTrue);
      expect(item1Html.contains('/media/bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.png'), isTrue);

      final sitemap = utf8.decode(files['sitemap.xml']!);
      expect(sitemap.contains('<loc>/photos/page/2/</loc>'), isTrue);
      expect(sitemap.contains('<loc>/photo/first-shot/</loc>'), isTrue);
    });
  });
}
