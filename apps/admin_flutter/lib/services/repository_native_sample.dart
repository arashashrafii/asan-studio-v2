import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'repository_image_decoder_stub.dart'
    if (dart.library.js_interop) 'repository_image_decoder_web.dart'
    as platform;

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

  static Set<String> _mediaReferences(Map<String, dynamic> data) {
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
    return refs;
  }

  static Uint8List _mediaBytes(String src, Map<String, Uint8List> files) {
    final rel = src.substring(1);
    final bytes = files[rel] ?? files['static/$rel'];
    if (bytes == null || bytes.isEmpty)
      throw const FormatException('Referenced sample media is missing.');
    return bytes;
  }

  static RepositoryNativeSample _assemble(
    String path,
    Map<String, dynamic> data,
    Map<String, Uint8List> files,
    bool validateMedia,
  ) {
    if (!validateMedia) return RepositoryNativeSample(path, data, const {});
    final media = <String, String>{};
    for (final src in _mediaReferences(data)) {
      final bytes = _mediaBytes(src, files);
      final mime = validateImage(bytes);
      if (mime == null)
        throw const FormatException(
          'Referenced sample media is not a supported image.',
        );
      media[src] = 'data:$mime;base64,${base64Encode(bytes)}';
    }
    return RepositoryNativeSample(path, data, media);
  }

  /// Actual app imports use this asynchronous validation path. On Web the
  /// full image decode runs in the native browser, not in Dart2JS zlib code.
  /// Process at most four images concurrently and never commit partial results.
  static Future<RepositoryNativeSample?> resolveValidated(
    Map<String, Uint8List> files, {
    String? explicitSamplePath,
    void Function(int completed, int total)? onProgress,
  }) async {
    final sample = resolve(
      files,
      explicitSamplePath: explicitSamplePath,
      validateMedia: false,
    );
    if (sample == null) return null;
    final refs = _mediaReferences(sample.data).toList();
    final media = <String, String>{};
    onProgress?.call(0, refs.length);
    const batchSize = 4;
    for (var i = 0; i < refs.length; i += batchSize) {
      final batch = refs.skip(i).take(batchSize);
      final verified = await Future.wait(
        batch.map((src) async {
          final bytes = _mediaBytes(src, files);
          final mime = await validateImageAsync(bytes);
          if (mime == null)
            throw const FormatException(
              'Referenced sample media is not a supported image.',
            );
          return MapEntry(src, 'data:$mime;base64,${base64Encode(bytes)}');
        }),
      );
      media.addEntries(verified);
      onProgress?.call(media.length, refs.length);
      // Yield before processing another batch so the dashboard can paint.
      await Future<void>.delayed(Duration.zero);
    }
    return RepositoryNativeSample(sample.path, sample.data, media);
  }

  /// Validate a supported image with strict structural checks plus the
  /// browser's full native pixel decode. Native builds retain the existing
  /// full Dart decoder; the Web path never accepts header-only validation.
  static Future<String?> validateImageAsync(Uint8List bytes) async {
    if (!platform.usesBrowserImageDecoder) return validateImage(bytes);
    // Match the established PureDartZip per-entry limit; GitHub fetch has its own 15 MiB cap.
    const maxInputBytes = 64 * 1024 * 1024;
    const maxPixels = 32 * 1024 * 1024;
    if (bytes.isEmpty || bytes.length > maxInputBytes) return null;
    final mime = _headerMime(bytes);
    if (mime == null) return null;
    try {
      if (mime == 'image/png' && !_validPngStructure(bytes)) return null;
      if (mime == 'image/jpeg' &&
          (bytes.length < 4 ||
              bytes[bytes.length - 2] != 0xff ||
              bytes.last != 0xd9))
        return null;
      if (mime == 'image/webp' && !_validWebpStructure(bytes)) return null;
      final decoder = img.findDecoderForData(bytes);
      final info = decoder?.startDecode(bytes);
      if (info == null || info.width <= 0 || info.height <= 0) return null;
      final frames = info.numFrames < 1 ? 1 : info.numFrames;
      if (info.width * info.height * frames > maxPixels) return null;
      final browser = await platform.decodeRepositoryImage(
        bytes,
        mime,
        info.width,
        info.height,
        frames,
      );
      if (browser == false) return null;
      if (browser == null) {
        // Rare unsupported browser animation API/format: preserve the
        // previous bounded full Dart decoder, but require every frame.
        await Future<void>.delayed(Duration.zero);
        if (frames > 1) {
          for (var frame = 0; frame < frames; frame++) {
            if (decoder!.decodeFrame(frame) == null) return null;
            await Future<void>.delayed(Duration.zero);
          }
        } else if (validateImage(bytes) == null) {
          return null;
        }
      }
      return mime;
    } catch (_) {
      return null;
    }
  }

  // PNG CRC verifies every chunk, including IDAT. The browser adds actual
  // compressed-stream/pixel decode. Reject truncated or invalid chunks.
  static final _crcTable = List<int>.generate(256, (i) {
    var c = i;
    for (var bit = 0; bit < 8; bit++) {
      c = (c & 1) != 0 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    }
    return c;
  });
  static bool _validPngStructure(Uint8List bytes) {
    if (bytes.length < 45) return false;
    final data = ByteData.sublistView(bytes);
    var pos = 8;
    var chunks = 0;
    var seenData = false;
    while (pos + 12 <= bytes.length) {
      if (++chunks > 10000) return false;
      final len = data.getUint32(pos, Endian.big);
      final kind = data.getUint32(pos + 4, Endian.big);
      final end = pos + 8 + len;
      if (end + 4 > bytes.length) return false;
      if (chunks == 1 && (kind != 0x49484452 || len != 13)) return false;
      if (chunks > 1 && kind == 0x49484452) return false;
      if (kind == 0x6163544c && len != 8)
        return false; // APNG frame-count header.
      var crc = 0xffffffff;
      for (var i = pos + 4; i < end; i++) {
        crc = _crcTable[(crc ^ bytes[i]) & 255] ^ (crc >>> 8);
      }
      if (((crc ^ 0xffffffff) & 0xffffffff) != data.getUint32(end, Endian.big))
        return false;
      if (kind == 0x49444154) seenData = true;
      if (kind == 0x49454e44)
        return len == 0 && seenData && end + 4 == bytes.length;
      pos = end + 4;
    }
    return false;
  }

  // RIFF declared byte count and every padded chunk must be complete.
  // Animated WebP frames are decoded individually on supported browsers.
  static bool _validWebpStructure(Uint8List bytes) {
    if (bytes.length < 20) return false;
    final data = ByteData.sublistView(bytes);
    if (data.getUint32(4, Endian.little) + 8 != bytes.length) return false;
    var pos = 12;
    var chunks = 0;
    var seenImage = false;
    while (pos + 8 <= bytes.length) {
      if (++chunks > 10000) return false;
      final kind = data.getUint32(pos, Endian.big);
      final len = data.getUint32(pos + 4, Endian.little);
      final end = pos + 8 + len + (len & 1);
      if (end > bytes.length) return false;
      if (kind == 0x414e494d && len != 6) return false;
      if (kind == 0x414e4d46 && len < 16) return false;
      if (kind == 0x56503858 && len != 10) return false;
      if (kind == 0x56503820 || kind == 0x5650384c || kind == 0x414e4d46)
        seenImage = true;
      pos = end;
    }
    return seenImage && pos == bytes.length;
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
