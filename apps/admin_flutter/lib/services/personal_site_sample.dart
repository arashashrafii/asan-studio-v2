import 'dart:convert';

import '../models/content_v2.dart';
import 'bundled_sample_assets.dart';

Future<ContentV2> createPersonalSiteSample() async {
  if (const bool.fromEnvironment('ASAN_PUBLIC_CI')) {
    throw UnsupportedError('The optional private sample is not included in this verification build.');
  }
  final data = await loadBundledSampleAsset('assets/sample/sara_rahanjam.json');
  final raw = utf8.decode(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  return ContentV2.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
