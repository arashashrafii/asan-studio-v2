import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/services.dart';

@JS('asanCacheSampleAssets')
external JSPromise<JSAny?> _cacheAssets(JSArray<JSString> assets);

@JS('asanReadSampleAsset')
external JSPromise<JSUint8Array?> _readAsset(JSString asset);

@JS('asanClearProjectCacheEntries')
external JSPromise<JSNumber?> _clearProjectCacheEntries(
  JSArray<JSString> assets,
);

Future<void> prepareBundledSampleAssets(Iterable<String> assets) async {
  try {
    await _cacheAssets(assets.map((asset) => asset.toJS).toList().toJS).toDart;
  } catch (_) {
    // The app can still use its regular asset bundle when storage is denied.
  }
}

Future<int?> clearProjectWebCacheEntries(Iterable<String> bundledAssets) async {
  return (await _clearProjectCacheEntries(
    bundledAssets.map((asset) => asset.toJS).toList().toJS,
  ).toDart)?.toDartInt;
}

Future<ByteData> loadBundledSampleAsset(String asset) async {
  JSUint8Array? cached;
  try {
    cached = await _readAsset(asset.toJS).toDart;
  } catch (_) {
    // CacheStorage may be unavailable in the current browser context.
  }
  if (cached != null) return ByteData.sublistView(cached.toDart);
  return rootBundle.load(asset);
}

Future<Uint8List> loadBundledTheme(String version) async => Uint8List.sublistView(await loadBundledSampleAsset('assets/themes/asan-starter-$version.zip'));
