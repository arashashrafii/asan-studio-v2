import 'dart:convert';
import 'dart:io';

import 'package:asan_studio/services/theme_sample_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ThemeSampleService', () {
    test('parses Contract v1 studio.json into rich ContentV2', () {
      final sampleJson = File('../../apps/site/themes/asan-starter/assets/studio.json').readAsStringSync();
      final content = ThemeSampleService.parseSample(sampleJson, targetLang: 'en');

      expect(content.site.name, 'AsanStarter');
      expect(content.site.language, 'en');
      expect(content.site.direction, 'ltr');

      // Pages
      expect(content.pages.length, greaterThanOrEqualTo(3));
      final pageSlugs = content.pages.map((p) => p.slug).toList();
      expect(pageSlugs, containsAll(['home', 'about', 'contact']));

      // Collections
      expect(content.collections.length, 1);
      final col = content.collections.first;
      expect(col.slug, 'projects');
      expect(col.listLayout, 'grid');
      expect(col.fields.any((f) => f.type == 'category'), isTrue);

      // Items
      expect(content.items.length, 3);
      final itemSlugs = content.items.map((i) => i.slug).toList();
      expect(itemSlugs, containsAll(['page-structure', 'collection-layout', 'offline-assets']));
      expect(content.items.every((i) => i.coverImage != null), isTrue);
    });

    test('parses Contract v1 studio.fa.json into Persian ContentV2', () {
      final sampleJson = File('../../apps/site/themes/asan-starter/assets/studio.fa.json').readAsStringSync();
      final content = ThemeSampleService.parseSample(sampleJson, targetLang: 'fa');

      expect(content.site.name, 'AsanStarter');
      expect(content.site.language, 'fa');
      expect(content.site.direction, 'rtl');

      // Pages
      expect(content.pages.length, greaterThanOrEqualTo(3));
      final pageSlugs = content.pages.map((p) => p.slug).toList();
      expect(pageSlugs, containsAll(['home', 'about', 'contact']));

      // Collections
      expect(content.collections.length, 1);
      final col = content.collections.first;
      expect(col.slug, 'projects');
      expect(col.fields.any((f) => f.type == 'category'), isTrue);

      // Items
      expect(content.items.length, 3);
      final itemSlugs = content.items.map((i) => i.slug).toList();
      expect(itemSlugs, containsAll(['page-structure', 'collection-layout', 'offline-assets']));
    });
  });
}
