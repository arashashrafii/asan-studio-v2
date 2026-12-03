import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/services/rich_text_quill_adapter.dart';

void main() {
  group('RichTextQuillAdapter', () {
    test('round-trips an empty document cleanly', () {
      final ops = RichTextQuillAdapter.toDeltaOps(RichTextDocumentV2.empty());
      expect(ops, [
        {'insert': '\n'},
      ]);

      final restored = RichTextQuillAdapter.fromDeltaOps(ops);
      expect(restored.blocks.length, 1);
      final block = restored.blocks.first as RichFormattedBlock;
      expect(block.type, 'paragraph');
      expect(block.children, isEmpty);
    });

    test('round-trips headings (h2-h4), inline marks, sizes, and RTL alignment',
        () {
      const original = RichTextDocumentV2(
        blocks: [
          RichFormattedBlock(
            type: 'heading',
            level: 2,
            align: 'center',
            children: [
              RichTextNode(text: 'عنوان اصلی', marks: ['bold']),
            ],
          ),
          RichFormattedBlock(
            type: 'paragraph',
            align: 'end',
            children: [
              RichTextNode(text: 'متن عادی '),
              RichTextNode(text: 'مورب', marks: ['italic'], size: 'large'),
              RichTextNode(text: ' کوچک', size: 'small'),
            ],
          ),
        ],
      );

      final ops = RichTextQuillAdapter.toDeltaOps(original, isRtl: true);
      final restored = RichTextQuillAdapter.fromDeltaOps(ops, isRtl: true);

      expect(restored.blocks.length, 2);

      final h = restored.blocks[0] as RichFormattedBlock;
      expect(h.type, 'heading');
      expect(h.level, 2);
      expect(h.align, 'center');
      expect(h.children.length, 1);
      expect((h.children.first as RichTextNode).text, 'عنوان اصلی');
      expect((h.children.first as RichTextNode).isBold, isTrue);

      final p = restored.blocks[1] as RichFormattedBlock;
      expect(p.type, 'paragraph');
      expect(p.align, 'end');
      expect(p.children.length, 3);
      final second = p.children[1] as RichTextNode;
      expect(second.isItalic, isTrue);
      expect(second.size, 'large');
      final third = p.children[2] as RichTextNode;
      expect(third.size, 'small');
    });

    test('maps LTR end alignment symmetrically', () {
      const doc = RichTextDocumentV2(
        blocks: [
          RichFormattedBlock(
            type: 'paragraph',
            align: 'end',
            children: [RichTextNode(text: 'Right aligned')],
          ),
        ],
      );

      final ops = RichTextQuillAdapter.toDeltaOps(doc, isRtl: false);
      expect(ops.last['attributes'], {'align': 'right'});

      final restored = RichTextQuillAdapter.fromDeltaOps(ops, isRtl: false);
      final block = restored.blocks.first as RichFormattedBlock;
      expect(block.align, 'end');
    });

    test('round-trips inline image and gallery embeds losslessly', () {
      const doc = RichTextDocumentV2(
        blocks: [
          RichFormattedBlock(
            type: 'paragraph',
            children: [
              RichTextNode(text: 'قبل '),
              RichImageNode(
                media: MediaRef(
                  src: '/media/abc-123.webp',
                  alt: 'نمونه',
                  title: 'زیرنویس',
                  placement: 'wrap-start',
                ),
              ),
              RichTextNode(text: ' بعد'),
            ],
          ),
          RichGalleryBlock(
            images: [
              MediaRef(src: '/media/img-1.webp', alt: 'اول'),
              MediaRef(src: '/media/img-2.webp', alt: 'دوم'),
            ],
          ),
        ],
      );

      final ops = RichTextQuillAdapter.toDeltaOps(doc);
      final restored = RichTextQuillAdapter.fromDeltaOps(ops);

      expect(restored.blocks.length, 2);
      final p = restored.blocks[0] as RichFormattedBlock;
      expect(p.children.length, 3);
      final img = p.children[1] as RichImageNode;
      expect(img.media.src, '/media/abc-123.webp');
      expect(img.media.alt, 'نمونه');
      expect(img.media.title, 'زیرنویس');
      expect(img.media.placement, 'wrap-start');

      final gallery = restored.blocks[1] as RichGalleryBlock;
      expect(gallery.images.length, 2);
      expect(gallery.images[0].src, '/media/img-1.webp');
      expect(gallery.images[1].alt, 'دوم');
    });
  });
}
