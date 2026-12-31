import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

import '../core/interfaces/studio_interfaces.dart';
import '../models/content_v2.dart';
import 'bundled_sample_assets.dart';
import 'offline_store.dart';

class SavedOfflineMedia {
  final String src;
  final Uint8List bytes;
  final String filename;

  const SavedOfflineMedia({
    required this.src,
    required this.bytes,
    required this.filename,
  });
}

class OfflineMediaStats {
  final int count;
  final int totalBytes;

  const OfflineMediaStats({required this.count, required this.totalBytes});
}

class OfflineMediaService extends ChangeNotifier {
  final OfflineMediaStorage _store;
  final Map<String, String> _dataUrlMap = {};
  final Map<String, Uint8List> _bytesCache = {};

  /// Theme-static assets (`/images/...`, `/favicon.svg`, ...) resolved from
  /// the selected theme's `static/` files, keyed by site src. These are not
  /// CMS user media (`/media/...`); they ship with the theme bundle.
  final Map<String, Uint8List> _themeStaticBytes = {};
  bool _hydrated = false;
  Set<String> _bundledAssets = const {};

  OfflineMediaService(this._store);

  Future<void> hydrate() async {
    if (_hydrated) return;
    _hydrated = true;
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    _bundledAssets = manifest.listAssets().toSet();
    unawaited(
      prepareBundledSampleAssets(
        _bundledAssets.where(
          (key) =>
              key.startsWith('assets/sample') ||
              key.startsWith('assets/themes/'),
        ),
      ),
    );
    final loaded = await _store.readOfflineMediaMap();
    if (loaded.isNotEmpty) {
      _dataUrlMap.addAll(loaded);
      notifyListeners();
    }
  }

  String resolveSrc(String src, {String serverBaseUrl = ''}) {
    final cached = _dataUrlMap[src];
    if (cached != null) return cached;
    if (src.startsWith('data:') ||
        src.startsWith('http://') ||
        src.startsWith('https://')) {
      return src;
    }
    if (serverBaseUrl.trim().isNotEmpty && src.startsWith('/')) {
      final base = serverBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
      return '$base$src';
    }
    return src;
  }

  String? bundledAssetForSrc(String src) {
    if (!src.startsWith('/media/')) return null;
    final asset = 'assets/sample_media/${src.substring('/media/'.length)}';
    return _bundledAssets.contains(asset) ? asset : null;
  }

  Future<Uint8List?> bundledBytesForSrc(String src) async {
    final asset = bundledAssetForSrc(src);
    if (asset == null) return null;
    final data = await loadBundledSampleAsset(asset);
    return Uint8List.sublistView(data);
  }

  /// Registers theme-static assets (site src -> bytes) so editor/preview
  /// widgets and site builds can resolve `/images/...` style references
  /// from the selected theme bundle instead of the `/media/` asset bundle.
  void registerThemeStaticAssets(Map<String, Uint8List> assets) {
    var changed = false;
    assets.forEach((src, bytes) {
      if (bytes.isEmpty) return;
      if (!_themeStaticBytes.containsKey(src)) changed = true;
      _themeStaticBytes[src] = bytes;
      _bytesCache.remove(src);
    });
    if (changed) notifyListeners();
  }

  Uint8List? themeStaticBytesForSrc(String src) => _themeStaticBytes[src];

  Uint8List? bytesForSrc(String src) {
    final cached = _bytesCache[src];
    if (cached != null) return cached;
    final themeStatic = _themeStaticBytes[src];
    if (themeStatic != null) return themeStatic;
    final dataUrl = _dataUrlMap[src];
    if (dataUrl == null) return null;
    final comma = dataUrl.indexOf(',');
    if (comma == -1) return null;
    try {
      final decoded = base64Decode(dataUrl.substring(comma + 1));
      _bytesCache[src] = decoded;
      return decoded;
    } catch (_) {
      return null;
    }
  }

  OfflineMediaStats getStats() {
    var totalBytes = 0;
    for (final src in _dataUrlMap.keys) {
      final bytes = bytesForSrc(src);
      if (bytes != null) {
        totalBytes += bytes.lengthInBytes;
      } else {
        totalBytes += (_dataUrlMap[src]!.length * 0.75).round();
      }
    }
    return OfflineMediaStats(count: _dataUrlMap.length, totalBytes: totalBytes);
  }

  Future<SavedOfflineMedia> saveOfflineMedia(Uint8List rawBytes) async {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw Exception('Only valid JPEG, PNG, or WebP images are supported.');
    }

    const maxDim = 2000;
    var processed = decoded;
    if (decoded.width > maxDim || decoded.height > maxDim) {
      if (decoded.width >= decoded.height) {
        processed = img.copyResize(decoded, width: maxDim);
      } else {
        processed = img.copyResize(decoded, height: maxDim);
      }
    }

    final Uint8List encodedBytes;
    final String mime;
    final String uploadExt;
    if (processed.hasAlpha) {
      encodedBytes = Uint8List.fromList(img.encodePng(processed));
      mime = 'image/png';
      uploadExt = 'png';
    } else {
      encodedBytes = Uint8List.fromList(img.encodeJpg(processed, quality: 84));
      mime = 'image/jpeg';
      uploadExt = 'jpg';
    }

    final id = newUuid();
    final src = '/media/$id.webp';
    final dataUrl = 'data:$mime;base64,${base64Encode(encodedBytes)}';

    final next = {..._dataUrlMap, src: dataUrl};
    if (_store is OfflineStore) {
      final committed = await (_store as OfflineStore).mergeOfflineMediaMap({
        src: dataUrl,
      });
      _dataUrlMap.addAll(committed);
      _bytesCache[src] = encodedBytes;
    } else if (kIsWeb) {
      await _store.writeOfflineMediaMap(next);
      _dataUrlMap[src] = dataUrl;
      _bytesCache[src] = encodedBytes;
    } else {
      _dataUrlMap[src] = dataUrl;
      _bytesCache[src] = encodedBytes;
      try {
        await _store.writeOfflineMediaMap(_dataUrlMap);
      } catch (_) {}
    }
    notifyListeners();

    return SavedOfflineMedia(
      src: src,
      bytes: encodedBytes,
      filename: '$id.$uploadExt',
    );
  }

  Map<String, String> exportMediaMap() => Map<String, String>.from(_dataUrlMap);

  /// Update the editor's image cache only after the grouped import was
  /// durably committed by OfflineStore. No unacknowledged in-memory save.
  void adoptCommittedMediaMap(Map<String, String> map) {
    _dataUrlMap
      ..clear()
      ..addAll(map);
    _bytesCache.clear();
    _themeStaticBytes.clear();
    notifyListeners();
  }

  Set<String> get bundledAssets => Set<String>.unmodifiable(_bundledAssets);

  Future<void> importMediaMap(Map<String, dynamic>? map) async {
    if (map == null || map.isEmpty) return;
    final additions = <String, String>{};
    map.forEach((key, value) {
      if (value is String &&
          RegExp(r'^/media/[a-f0-9-]+\.(webp|png|jpe?g)$').hasMatch(key))
        additions[key] = value;
    });
    if (additions.isEmpty) return;
    if (_store is OfflineStore) {
      final committed = await (_store as OfflineStore).mergeOfflineMediaMap(
        additions,
      );
      _dataUrlMap.addAll(committed);
      for (final key in additions.keys) {
        _bytesCache.remove(key);
      }
    } else {
      final next = {..._dataUrlMap, ...additions};
      await _store.writeOfflineMediaMap(next);
      _dataUrlMap.addAll(additions);
      for (final key in additions.keys) {
        _bytesCache.remove(key);
      }
    }
    notifyListeners();
  }
}
