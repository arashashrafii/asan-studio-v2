import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Source-specific native ContentV2 sample from the exact fetched repository
/// snapshot. This does not change or substitute the canonical bundled Artist
/// sample. It never reads the network or executes repository content.
class RepositoryNativeSample {
  final String path;
  final Map<String, dynamic> data;
  final Map<String, String> media;
  const RepositoryNativeSample(this.path, this.data, this.media);

  static final _mediaPath = RegExp(r'^/media/[a-f0-9-]+\.(webp|png|jpe?g)$');
  static const _conventional = [
    'assets/studio.json',
    'studio.json',
    'sample.json',
    'content.json',
    'data/sample.json',
    'exampleSite/assets/studio.json',
    'assets/studio.fa.json',
    'studio.fa.json',
    'sample.fa.json',
    'sample-fa.json',
    'assets/sample.fa.json',
    'exampleSite/assets/studio.fa.json',
  ];

  static String validateSamplePath(String path) {
    final value = path.trim();
    if (value.isEmpty ||
        !value.endsWith('.json') ||
        !RegExp(r'^[A-Za-z0-9_./-]+$').hasMatch(value) ||
        value
            .split('/')
            .any(
              (segment) => segment.isEmpty || segment == '.' || segment == '..',
            )) {
      throw const FormatException(
        'Invalid relative sample JSON path in theme manifest.',
      );
    }
    return value;
  }

  static Map<String, dynamic>? _json(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return null;
    try {
      final value = jsonDecode(utf8.decode(bytes));
      return value is Map<String, dynamic> ? value : null;
    } catch (_) {
      return null;
    }
  }

  static bool _native(Map<String, dynamic>? data) =>
      data != null &&
      data['site'] is Map<String, dynamic> &&
      data['pages'] is List &&
      data['collections'] is List &&
      data['items'] is List &&
      ((data['pages'] as List).isNotEmpty ||
          (data['collections'] as List).isNotEmpty);

  /// Resolve a declared native sample or, for older repositories without a
  /// manifest declaration, a unique native sample in data/. A single
  /// conventional native sample remains one site, not two translated copies.
  /// Return null for existing Contract-v1/paired-language sample flows.
  static RepositoryNativeSample? resolve(
    Map<String, Uint8List> files, {
    String? explicitSamplePath,
    bool validateMedia = true,
  }) {
    final manifest = _json(files['theme.json']);
    final declared = explicitSamplePath ?? manifest?['sample'];
    if (declared != null) {
      if (declared is! String)
        throw const FormatException('Invalid sample path in theme manifest.');
      final path = validateSamplePath(declared);
      final data = _json(files[path]);
      if (data == null)
        throw const FormatException(
          'Declared sample JSON is missing or malformed.',
        );
      if (!_native(data)) {
        if (data['routes'] is Map) return null; // Existing Contract-v1 pathway.
        throw const FormatException(
          'Declared sample has an invalid content schema.',
        );
      }
      return _assemble(path, data, files, validateMedia);
    }

    final existingConventional = _conventional
        .where(files.containsKey)
        .toList();
    if (existingConventional.isNotEmpty) {
      // Preserve the existing bilingual/projection pathway. For one native
      // source, load it exactly once without fabricating language variants.
      if (existingConventional.length != 1) return null;
      final path = existingConventional.single;
      final data = _json(files[path]);
      return _native(data)
          ? _assemble(path, data!, files, validateMedia)
          : null;
    }

    final candidates = <String, Map<String, dynamic>>{};
    for (final entry in files.entries) {
      if (!RegExp(r'^data/[A-Za-z0-9_.-]+\.json$').hasMatch(entry.key))
        continue;
      final data = _json(entry.value);
      if (_native(data)) candidates[entry.key] = data!;
    }
    if (candidates.length > 1) {
      throw const FormatException(
        'Multiple native samples found; declare the intended sample in theme.json.',
      );
    }
    if (candidates.isEmpty) return null;
    return _assemble(
      candidates.keys.single,
      candidates.values.single,
      files,
      validateMedia,
    );
  }

  static RepositoryNativeSample _assemble(
    String path,
    Map<String, dynamic> data,
    Map<String, Uint8List> files,
    bool validateMedia,
  ) {
    if (!validateMedia) return RepositoryNativeSample(path, data, const {});
    final refs = <String>{};
    void scan(dynamic value) {
      if (value is String && value.startsWith('/media/')) {
        if (!_mediaPath.hasMatch(value))
          throw const FormatException('Unsupported local sample media path.');
        refs.add(value);
      } else if (value is List) {
        for (final item in value) {
          scan(item);
        }
      } else if (value is Map) {
        for (final item in value.values) {
          scan(item);
        }
      }
    }

    scan(data);
    final media = <String, String>{};
    for (final src in refs) {
      final rel = src.substring(1);
      final bytes = files[rel] ?? files['static/$rel'];
      if (bytes == null || bytes.isEmpty)
        throw const FormatException('Referenced sample media is missing.');
      final mime = validateImage(bytes);
      if (mime == null)
        throw const FormatException(
          'Referenced sample media is not a supported image.',
        );
      media[src] = 'data:$mime;base64,${base64Encode(bytes)}';
    }
    return RepositoryNativeSample(path, data, media);
  }

  /// Decode the image fully instead of trusting magic headers. A malformed
  /// payload must fail before any content or storage changes. Keep a finite
  /// per-image pixel budget to avoid browser exhaustion on hostile inputs.
  static String? validateImage(Uint8List bytes) {
    final mime = _headerMime(bytes);
    if (mime == null) return null;
    try {
      final decoder = img.findDecoderForData(bytes);
      final info = decoder?.startDecode(bytes);
      const maxPixels = 32 * 1024 * 1024;
      if (info == null ||
          info.width <= 0 ||
          info.height <= 0 ||
          info.width * info.height * (info.numFrames < 1 ? 1 : info.numFrames) >
              maxPixels)
        return null;
      final decoded = decoder!.decode(bytes);
      if (decoded == null || decoded.width <= 0 || decoded.height <= 0)
        return null;
      return mime;
    } catch (_) {
      return null;
    }
  }

  static String? _headerMime(Uint8List bytes) {
    bool starts(List<int> prefix, [int offset = 0]) =>
        bytes.length >= offset + prefix.length &&
        List.generate(
          prefix.length,
          (i) => bytes[i + offset],
        ).asMap().entries.every((entry) => entry.value == prefix[entry.key]);
    if (starts([0xff, 0xd8, 0xff])) return 'image/jpeg';
    if (starts([137, 80, 78, 71, 13, 10, 26, 10])) return 'image/png';
    if (starts([82, 73, 70, 70]) && starts([87, 69, 66, 80], 8))
      return 'image/webp';
    return null;
  }
}
