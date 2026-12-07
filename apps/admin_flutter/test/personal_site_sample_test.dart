import 'package:asan_studio/services/personal_site_sample.dart';
import 'package:asan_studio/services/static_site_generator.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundles the Sara Rahanjam portfolio and its offline images', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    if (!manifest.listAssets().contains('assets/sample/sara_rahanjam.json')) {
      markTestSkipped('Private sample assets are not staged in this checkout.');
      return;
    }
    final sample = await createPersonalSiteSample();
    expect(sample.site.name, 'Sara Rahanjam');
    expect(sample.pages, isNotEmpty);
    expect(sample.items, isNotEmpty);

    final assets = manifest.listAssets().toSet();
    final media = StaticSiteGenerator.collectReferencedMedia(sample);
    expect(media, isNotEmpty);
    for (final src in media.where((src) => src.startsWith('/media/'))) {
      expect(assets, contains('assets/sample_media/${src.substring(7)}'));
    }
  });
}
