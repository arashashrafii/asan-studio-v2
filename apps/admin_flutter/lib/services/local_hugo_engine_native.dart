import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

typedef _BuildNative = Int Function(Pointer<Utf8>);
typedef _BuildDart = int Function(Pointer<Utf8>);
final _mediaPath = RegExp(r'^/media/[a-zA-Z0-9_.-]+$');

Future<Map<String, Uint8List>?> buildWithLocalHugo(
  String contentJson,
  Map<String, Uint8List> media,
) {
  return Isolate.run(() => _build(contentJson, media));
}

Future<Map<String, Uint8List>?> _build(
  String contentJson,
  Map<String, Uint8List> media,
) async {
  final library = _openLibrary();
  if (library == null) return null;
  final build =
      library.lookupFunction<_BuildNative, _BuildDart>('AsanBuildSite');
  final workspace = await Directory.systemTemp.createTemp('asan-hugo-');
  final path = workspace.path.toNativeUtf8();
  try {
    await File('${workspace.path}/content.json').writeAsString(contentJson);
    for (final entry in media.entries) {
      if (!_mediaPath.hasMatch(entry.key) ||
          entry.key.endsWith('/.') ||
          entry.key.endsWith('/..')) {
        continue;
      }
      final file = File('${workspace.path}/public${entry.key}');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(entry.value);
    }

    if (build(path) != 0) {
      final error = File('${workspace.path}/error.txt');
      throw StateError(await error.exists()
          ? await error.readAsString()
          : 'Local Hugo build failed.');
    }

    final output = Directory('${workspace.path}/output');
    final files = <String, Uint8List>{};
    await for (final file in output.list(recursive: true, followLinks: false)) {
      if (file is File) {
        final name = file.path.substring(output.path.length + 1);
        files[name.replaceAll(Platform.pathSeparator, '/')] =
            await file.readAsBytes();
      }
    }
    return files;
  } finally {
    malloc.free(path);
    await workspace.delete(recursive: true);
  }
}

DynamicLibrary? _openLibrary() {
  const override = String.fromEnvironment('ASAN_HUGO_LIBRARY');
  if (override.isNotEmpty) return DynamicLibrary.open(override);

  if (Platform.isAndroid) {
    try {
      return DynamicLibrary.open('libasan_hugo.so');
    } on ArgumentError {
      return null;
    }
  }

  final runner = File(Platform.resolvedExecutable).parent.path;
  final bundled = switch (Platform.operatingSystem) {
    'linux' => '$runner/lib/libasan_hugo.so',
    'macos' => '$runner/../Frameworks/libasan_hugo.dylib',
    'ios' => '$runner/Frameworks/libasan_hugo.dylib',
    'windows' => '$runner/asan_hugo.dll',
    _ => null,
  };
  if (bundled == null || !File(bundled).existsSync()) return null;
  return DynamicLibrary.open(bundled);
}
