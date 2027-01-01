import 'dart:convert';
import 'dart:typed_data';

import 'package:asan_studio/models/theme_config.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/services/repository_native_sample.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'native parallel theme imports preserve metadata and both bundles',
    () async {
      SharedPreferences.setMockInitialValues({});
      final one = OfflineStore(), two = OfflineStore();
      const a = InstalledTheme(id: 'test-a', name: 'Test A', version: '1');
      const b = InstalledTheme(id: 'test-b', name: 'Test B', version: '1');
      await Future.wait([
        one.writeCustomThemeBundle(a, 'bundle-a'),
        two.writeCustomThemeBundle(b, 'bundle-b'),
      ]);
      final reloaded = OfflineStore();
      expect((await reloaded.readCustomThemes()).map((t) => t.id).toSet(), {
        'test-a',
        'test-b',
      });
      expect(await reloaded.readInstalledThemeBundle(a.id), 'bundle-a');
      expect(await reloaded.readInstalledThemeBundle(b.id), 'bundle-b');
    },
  );

  test(
    'parallel actual media uploads from independent services survive hydration',
    () async {
      SharedPreferences.setMockInitialValues({});
      final one = OfflineMediaService(OfflineStore()),
          two = OfflineMediaService(OfflineStore());
      final bytes = Uint8List.fromList(
        img.encodePng(img.Image(width: 2, height: 2)),
      );
      final uploaded = await Future.wait([
        one.saveOfflineMedia(bytes),
        two.saveOfflineMedia(bytes),
      ]);
      final reloaded = OfflineMediaService(OfflineStore());
      await reloaded.hydrate();
      expect(
        reloaded.exportMediaMap().keys.toSet(),
        uploaded.map((m) => m.src).toSet(),
      );
      for (final media in uploaded)
        expect(reloaded.bytesForSrc(media.src), media.bytes);
      one.dispose();
      two.dispose();
      reloaded.dispose();
    },
  );

  test('header-only corrupt images rejected; valid image preserved', () {
    final valid = Uint8List.fromList(
      img.encodePng(img.Image(width: 2, height: 2)),
    );
    expect(RepositoryNativeSample.validateImage(valid), 'image/png');
    final path = '/media/a.png';
    final good = {
      'data/site.json': Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'site': {'name': 'Example'},
            'pages': [
              {
                'heroImage': {'src': path},
              },
            ],
            'collections': [],
            'items': [],
          }),
        ),
      ),
      'media/a.png': valid,
    };
    expect(
      RepositoryNativeSample.resolve(good)!.media[path],
      'data:image/png;base64,${base64Encode(valid)}',
    );
    for (final header in [
      [137, 80, 78, 71, 13, 10, 26, 10],
      [255, 216, 255],
      [82, 73, 70, 70, 0, 0, 0, 0, 87, 69, 66, 80],
    ]) {
      final corrupt = Uint8List.fromList(header);
      expect(RepositoryNativeSample.validateImage(corrupt), isNull);
      expect(
        () => RepositoryNativeSample.resolve({...good, 'media/a.png': corrupt}),
        throwsFormatException,
      );
    }
  });
  test(
    'async native resolver preserves bytes and rejects missing media',
    () async {
      final png = Uint8List.fromList(
        img.encodePng(img.Image(width: 2, height: 2)),
      );
      const path = '/media/a.png';
      final files = {
        'data/site.json': Uint8List.fromList(
          utf8.encode(
            jsonEncode({
              'site': {'name': 'Example'},
              'pages': [
                {
                  'heroImage': {'src': path},
                },
              ],
              'collections': [],
              'items': [],
            }),
          ),
        ),
        'media/a.png': png,
      };
      final progress = <int>[];
      final result = await RepositoryNativeSample.resolveValidated(
        files,
        onProgress: (done, total) {
          expect(total, 1);
          progress.add(done);
        },
      );
      expect(progress, [0, 1]);
      expect(result!.media[path], 'data:image/png;base64,${base64Encode(png)}');
      await expectLater(
        RepositoryNativeSample.resolveValidated(
          {...files}..remove('media/a.png'),
        ),
        throwsFormatException,
      );
      await expectLater(
        RepositoryNativeSample.resolveValidated({
          ...files,
          'media/a.png': Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
        }),
        throwsFormatException,
      );
    },
  );
}
