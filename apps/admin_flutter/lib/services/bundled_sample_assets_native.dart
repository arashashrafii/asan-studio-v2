import 'package:flutter/services.dart';

Future<void> prepareBundledSampleAssets(Iterable<String> assets) async {}

Future<ByteData> loadBundledSampleAsset(String asset) => rootBundle.load(asset);
