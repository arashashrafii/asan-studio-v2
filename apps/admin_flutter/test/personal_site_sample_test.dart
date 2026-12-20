import 'package:asan_studio/services/personal_site_sample.dart';
import 'package:asan_studio/services/media_reference_collector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'bundles the Sara Rahanjam portfolio and its offline images',
    () async {
      final sample = await createPersonalSiteSample();
      expect(sample.site.name, 'Sara Rahanjam');
      expect(sample.pages, isNotEmpty);
      expect(sample.items, isNotEmpty);

      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets().toSet();
      final media = MediaReferenceCollector.collectReferencedMedia(sample);
      expect(media, isNotEmpty);
      for (final src in media.where((src) => src.startsWith('/media/'))) {
        expect(assets, contains('assets/sample_media/${src.substring(7)}'));
      }
    },
    skip: const bool.fromEnvironment('ASAN_PUBLIC_CI')
        ? 'Private Artist assets are not staged in public CI.'
        : false,
  );
}
