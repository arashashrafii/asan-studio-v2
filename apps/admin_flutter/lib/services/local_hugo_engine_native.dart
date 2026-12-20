import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import '../models/theme_config.dart';

typedef _BuildNative = Int Function(Pointer<Utf8>);
typedef _BuildDart = int Function(Pointer<Utf8>);
final _mediaPath = RegExp(r'^/(media|images|assets)/[a-zA-Z0-9_.\-/]+$');

bool _isStagedAssetPath(String key) =>
    !key.contains('..') &&
    (_mediaPath.hasMatch(key) ||
        key == '/favicon.svg' ||
        key == '/favicon.png' ||
        key == '/favicon.ico');
final _slugPattern = RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$');
final Map<String, Uint8List> _themeBundles = {};

void registerLocalThemeBundle(String id, Uint8List bytes) {
  if (!_slugPattern.hasMatch(id)) throw ArgumentError.value(id, 'id');
  _themeBundles[id] = Uint8List.fromList(bytes);
}

void unregisterLocalThemeBundle(String id) {
  _themeBundles.remove(id);
}

bool hasRegisteredLocalThemeBundle(String id) => _themeBundles.containsKey(id);

final _isFlutterTest = Platform.environment.containsKey('FLUTTER_TEST');

Future<Map<String, Uint8List>?> buildWithLocalHugo(
  String contentJson,
  Map<String, Uint8List> media, {
  String themeId = 'asan-starter',
}) async {
  if (_isFlutterTest || _openLibrary() == null) return null;
  return Isolate.run(() => _build(contentJson, media, themeId));
}

Future<List<InstalledTheme>> listLocalHugoThemes() {
  if (_isFlutterTest) return _listThemes();
  return Isolate.run(_listThemes);
}

Future<Map<String, Uint8List>?> _build(
  String contentJson,
  Map<String, Uint8List> media,
  String themeId,
) async {
  final library = _openLibrary();
  if (library == null) return null;
  final build =
      library.lookupFunction<_BuildNative, _BuildDart>('AsanBuildSite');
  final workspace = await Directory.systemTemp.createTemp('asan-hugo-');
  final path = workspace.path.toNativeUtf8();
  try {
    await File('${workspace.path}/content.json').writeAsString(contentJson);
    final normalizedTheme = themeId.trim();
    if (normalizedTheme.isNotEmpty) {
      await File('${workspace.path}/theme.txt').writeAsString(normalizedTheme);
      final bundle = _themeBundles[normalizedTheme];
      if (bundle != null) await File('${workspace.path}/theme.zip').writeAsBytes(bundle);
    }
    for (final entry in media.entries) {
      if (!_isStagedAssetPath(entry.key)) {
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

Future<List<InstalledTheme>> _listThemes() async {
  final library = _openLibrary();
  if (library != null) {
    final listFn =
        library.lookupFunction<_BuildNative, _BuildDart>('AsanListThemes');
    final workspace = await Directory.systemTemp.createTemp('asan-hugo-themes-');
    final path = workspace.path.toNativeUtf8();
    try {
      if (listFn(path) == 0) {
        final raw = await File('${workspace.path}/themes.json').readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .whereType<Map<String, dynamic>>()
              .map(InstalledTheme.fromJson)
              .toList();
        }
      }
    } catch (_) {
    } finally {
      malloc.free(path);
      await workspace.delete(recursive: true);
    }
  }
  return _scanRepoHugoThemes();
}

List<InstalledTheme> _scanRepoHugoThemes() {
  final candidates = [
    Directory('${Directory.current.path}/../site/themes'),
    Directory('${Directory.current.path}/../../apps/site/themes'),
    Directory('${Directory.current.path}/apps/site/themes'),
  ];
  Directory? themesDir;
  for (final dir in candidates) {
    if (dir.existsSync()) {
      themesDir = dir;
      break;
    }
  }
  if (themesDir == null) return const [];

  final discovered = <InstalledTheme>[];
  for (final entry in themesDir.listSync(followLinks: false)) {
    if (entry is! Directory) continue;
    final dirName = entry.uri.pathSegments
        .where((s) => s.isNotEmpty)
        .lastOrNull;
    if (dirName == null || !_slugPattern.hasMatch(dirName)) continue;

    final hugoCfg = File('${entry.path}/hugo.json');
    final baseof = File('${entry.path}/layouts/_default/baseof.html');
    if (!hugoCfg.existsSync() || !baseof.existsSync()) continue;

    final manifest = <String, dynamic>{
      'id': dirName,
      'name': dirName[0].toUpperCase() + dirName.substring(1),
      'version': '1.0.0',
    };
    final themeJson = File('${entry.path}/theme.json');
    if (themeJson.existsSync()) {
      try {
        final parsed = jsonDecode(themeJson.readAsStringSync());
        if (parsed is Map<String, dynamic>) {
          manifest.addAll(parsed);
        }
      } catch (_) {}
    }

    final declaredPreview = manifest['preview'] as String?;
    final previewCandidates = [
      if (declaredPreview != null &&
          declaredPreview.isNotEmpty &&
          !declaredPreview.contains('..'))
        declaredPreview,
      'preview.png',
      'preview.jpg',
      'preview.webp',
      'static/preview.png',
    ];
    for (final rel in previewCandidates) {
      final previewFile = File('${entry.path}/$rel');
      if (previewFile.existsSync()) {
        manifest['previewBase64'] = base64Encode(previewFile.readAsBytesSync());
        break;
      }
    }
    discovered.add(InstalledTheme.fromJson(manifest));
  }

  discovered.sort((a, b) {
    if (a.id == 'asan-starter') return -1;
    if (b.id == 'asan-starter') return 1;
    return a.id.compareTo(b.id);
  });
  return discovered;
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
