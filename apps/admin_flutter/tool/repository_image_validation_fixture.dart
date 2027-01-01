import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../lib/services/repository_native_sample.dart';

void check(bool condition, String label) {
  if (!condition) throw StateError(label);
}

Future<Uint8List> fetch(String path) async {
  final response = await web.window.fetch(path.toJS).toDart;
  if (!response.ok) throw StateError('fixture fetch failed');
  return (await response.arrayBuffer().toDart).toDart.asUint8List();
}

Future<void> reject(Future<Object?> Function() operation, String label) async {
  try {
    await operation();
  } on FormatException {
    return;
  }
  throw StateError(label);
}

void main() async {
  final out = web.document.querySelector('#out')!;
  try {
    final mode = Uri.base.queryParameters['mode'];
    if (mode == 'timeout-bitmap' || mode == 'timeout-animation') {
      final bytes = await fetch(
        mode == 'timeout-bitmap' ? '/png/0' : '/animated-webp',
      );
      check(
        await RepositoryNativeSample.validateImageAsync(bytes) == null,
        'decode timeout must reject',
      );
      await Future<void>.delayed(const Duration(milliseconds: 700));
      final closed = globalContext
          .getProperty<JSNumber>('__lateClosed'.toJS)
          .toDartInt;
      check(closed == 1, 'late image resource must close exactly once');
      if (mode == 'timeout-animation') {
        check(
          globalContext
                  .getProperty<JSNumber>('__decoderClosed'.toJS)
                  .toDartInt ==
              1,
          'timed-out decoder must close exactly once',
        );
      }
      out.textContent = 'WEB MEDIA TIMEOUT CLOSE PASS $mode';
      return;
    }
    if (mode == 'fallback-animation') {
      for (final path in ['/animated-png', '/animated-webp']) {
        final bytes = await fetch(path);
        final baseline = RepositoryNativeSample.validateImage(bytes);
        final fallback = await RepositoryNativeSample.validateImageAsync(bytes);
        check(
          fallback == baseline,
          'unsupported API fallback must preserve baseline acceptance',
        );
      }
      out.textContent = 'WEB MEDIA ANIMATION FALLBACK PASS';
      return;
    }
    final files = <String, Uint8List>{};
    final refs = <String>[];
    for (var i = 0; i < 236; i++) {
      final name = 'media/${i.toRadixString(16).padLeft(8, '0')}.png';
      files[name] = await fetch('/png/$i');
      refs.add('/$name');
    }
    files['data/site.json'] = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'site': {'name': 'Synthetic'},
          'pages': [
            {
              'images': refs.map((s) => {'src': s}).toList(),
            },
          ],
          'collections': [],
          'items': [],
        }),
      ),
    );
    final progress = <int>[];
    final resolved = await RepositoryNativeSample.resolveValidated(
      files,
      onProgress: (done, total) {
        check(total == 236, 'progress total');
        progress.add(done);
      },
    );
    check(resolved?.media.length == 236, 'all pngs decoded');
    check(
      progress.first == 0 && progress.last == 236 && progress.length > 2,
      'bounded progress',
    );
    for (final src in refs)
      check(
        resolved!.media[src] ==
            'data:image/png;base64,${base64Encode(files[src.substring(1)]!)}',
        'exact image bytes',
      );
    for (final pair in [
      ('/jpeg', 'image/jpeg'),
      ('/webp', 'image/webp'),
      ('/png/0', 'image/png'),
    ]) {
      final bytes = await fetch(pair.$1);
      check(
        await RepositoryNativeSample.validateImageAsync(bytes) == pair.$2,
        'valid format',
      );
      check(
        await RepositoryNativeSample.validateImageAsync(
              Uint8List.sublistView(bytes, 0, bytes.length - 7),
            ) ==
            null,
        'truncated rejected',
      );
    }
    for (final pair in [
      ('/animated-png', 'image/png'),
      ('/animated-webp', 'image/webp'),
      ('/large-png', 'image/png'),
    ]) {
      final bytes = await fetch(pair.$1);
      check(
        await RepositoryNativeSample.validateImageAsync(bytes) == pair.$2,
        'valid animated / >15MiB ZIP entry',
      );
      check(
        await RepositoryNativeSample.validateImageAsync(
              Uint8List.sublistView(bytes, 0, bytes.length - 7),
            ) ==
            null,
        'truncated animated / large rejected',
      );
    }
    check(
      await RepositoryNativeSample.validateImageAsync(
            await fetch('/oversized-pixels'),
          ) ==
          null,
      'pixel oversize rejected',
    );
    check(
      await RepositoryNativeSample.validateImageAsync(
            Uint8List(64 * 1024 * 1024 + 1),
          ) ==
          null,
      'entry oversize rejected',
    );
    final png = Uint8List.fromList(files[refs.first.substring(1)]!);
    png[40] ^= 1;
    check(
      await RepositoryNativeSample.validateImageAsync(png) == null,
      'bad PNG CRC',
    );
    for (final header in [
      [137, 80, 78, 71, 13, 10, 26, 10],
      [255, 216, 255],
      [82, 73, 70, 70, 0, 0, 0, 0, 87, 69, 66, 80],
    ]) {
      check(
        await RepositoryNativeSample.validateImageAsync(
              Uint8List.fromList(header),
            ) ==
            null,
        'header-only rejected',
      );
    }
    final missing = {...files}..remove(refs.first.substring(1));
    await reject(
      () => RepositoryNativeSample.resolveValidated(missing),
      'missing media accepted',
    );
    final corrupt = {...files, refs.first.substring(1): png};
    await reject(
      () => RepositoryNativeSample.resolveValidated(corrupt),
      'corrupt media accepted',
    );
    out.textContent = 'WEB IMAGE VALIDATION PASS: 236 exact PNGs, progress, JPG/WebP/APNG/animated WebP, ZIP/pixel bounds, corruption/truncation/missing';
  } catch (e) {
    out.textContent = 'ERROR $e';
  }
}
