import 'package:flutter/services.dart';
import 'dart:typed_data';

Future<Uint8List> loadBundledTheme(String version) async => Uint8List.sublistView(await rootBundle.load('assets/themes/asan-starter-$version.zip'));

Future<void> prepareBundledSampleAssets(Iterable<String> assets) async {}

Future<int?> clearProjectWebCacheEntries(Iterable<String> bundledAssets) async => 0;

Future<ByteData> loadBundledSampleAsset(String asset) => rootBundle.load(asset);
