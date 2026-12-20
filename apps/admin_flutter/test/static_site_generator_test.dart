import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/services/media_reference_collector.dart';
import 'package:asan_studio/services/pure_dart_zip.dart';
import 'package:asan_studio/services/theme_sample_service.dart';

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

  // The Pure-Dart renderer was removed (docs/ISSUE_REMOVE_PURE_DART_RENDERER.md);
  // embedded Hugo is the only renderer. What remains in Dart is media
  // gathering for Hugo staging, covered here.
  group('MediaReferenceCollector', () {
    test('collects published /media/ refs and excludes drafts, unpublished items, and non-local srcs', () {
      const imgA = '/media/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.webp';
      const imgB = '/media/bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.webp';
      const imgHero = '/media/cccccccc-cccc-cccc-cccc-cccccccccccc.webp';
      const imgDraft = '/media/dddddddd-dddd-dddd-dddd-dddddddddddd.webp';
      const imgUnpublished = '/media/eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee.webp';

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
            heroImage: MediaRef(src: imgHero, alt: 'تصویر شاخص'),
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
                    RichGalleryBlock(
                      images: [
                        MediaRef(src: imgB, alt: 'عکس گالری'),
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
            blocks: [
              ImagePageBlock(
                media: MediaRef(src: imgDraft, alt: 'پیش‌نویس'),
              ),
            ],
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
            coverImage: MediaRef(src: imgA, alt: 'جلد'),
            values: {
              'f-cat': ['cat-1'],
              'f-img': [
                {'src': imgB, 'alt': 'عکس گالری'},
                {'src': 'https://example.com/remote.jpg', 'alt': 'دور'},
                {'src': r'/\media\evil.webp', 'alt': 'بد'},
              ],
              'f-link': {'label': 'XSS Link', 'href': 'javascript:alert(1)'},
            },
          ),
          CollectionItemV2(
            id: 'i-2',
            collectionId: 'c-gallery',
            slug: 'second-shot',
            published: false,
            title: 'عکس دوم',
            description: DescriptionV2(source: 'manual', value: ''),
            values: {
              'f-img': [
                {'src': imgUnpublished, 'alt': 'عکس دوم'},
              ],
            },
          ),
        ],
      );

      final referenced = MediaReferenceCollector.collectReferencedMedia(content);

      expect(referenced, {imgA, imgB, imgHero});
      expect(referenced, isNot(contains(imgDraft)));
      expect(referenced, isNot(contains(imgUnpublished)));
    });

    test('starter demo referenced media covers theme-static images, logo and favicon', () {
      final sampleJson = File(
        '../../apps/site/themes/asan-starter/assets/studio.json',
      ).readAsStringSync();
      final parsed = ThemeSampleService.parseSample(
        sampleJson,
        targetLang: 'en',
      );
      // Renaming during setup must not break the demo home/hero.
      final content = parsed.copyWith(
        site: parsed.site.copyWith(name: 'My Own Studio'),
      );

      // Referenced-media collection covers theme-static paths + branding:
      // these are the bytes the Hugo build stages into the shared file map.
      final referenced = MediaReferenceCollector.collectReferencedMedia(content);
      expect(
        referenced,
        containsAll({
          '/images/sample-hero.jpg',
          '/images/sample-1.jpg',
          '/images/sample-2.jpg',
          '/images/sample-3.jpg',
          '/images/logo.svg',
          '/favicon.svg',
        }),
      );
      // The starter demo references theme-static /images/ assets (not CMS
      // /media/ user media), which the Hugo build stages from the theme.
    });
  });
}
