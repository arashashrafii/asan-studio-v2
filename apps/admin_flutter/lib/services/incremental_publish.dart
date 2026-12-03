import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'api_client.dart';
import 'pure_dart_zip.dart';

const String asanManifestFilename = '.asan-studio-manifest.json';

class IncrementalPublishPlan {
  final Map<String, String> targetSha256;
  final List<String> added;
  final List<String> modified;
  final List<String> unchanged;
  final List<String> deleted;

  const IncrementalPublishPlan({
    required this.targetSha256,
    required this.added,
    required this.modified,
    required this.unchanged,
    required this.deleted,
  });

  List<String> get filesToUpload => [...added, ...modified];
  int get uploadedCount => added.length + modified.length;
  bool get hasChanges =>
      added.isNotEmpty || modified.isNotEmpty || deleted.isNotEmpty;
}

class IncrementalPublishHelper {
  IncrementalPublishHelper._();

  static Map<String, Uint8List> validateBuildFiles(
    Map<String, Uint8List> rawFiles, {
    int maxFiles = 20000,
    int maxFileBytes = 25 * 1024 * 1024,
    int maxTotalBytes = 250 * 1024 * 1024,
  }) {
    if (rawFiles.isEmpty) {
      throw const ApiException('ابتدا خروجی استاتیک سایت را بسازید.');
    }
    if (rawFiles.length > maxFiles) {
      throw const ApiException('تعداد فایل‌های خروجی بیش از حد مجاز است.');
    }
    var totalBytes = 0;
    final sanitized = <String, Uint8List>{};
    for (final entry in rawFiles.entries) {
      PureDartZip.validateEntryPath(entry.key);
      if (entry.key == '_worker.js' ||
          entry.key == 'functions' ||
          entry.key == '.env' ||
          entry.key.startsWith('.env/') ||
          entry.key == asanManifestFilename) {
        throw ApiException('فایل غیرمجاز در خروجی سایت: ${entry.key}');
      }
      if (entry.value.length > maxFileBytes) {
        throw ApiException('حجم فایل «${entry.key}» بیش از 25 مگابایت است.');
      }
      totalBytes += entry.value.length;
      if (totalBytes > maxTotalBytes) {
        throw const ApiException('حجم کل خروجی سایت بیش از 250 مگابایت است.');
      }
      sanitized[entry.key] = entry.value;
    }
    return sanitized;
  }

  static Map<String, String> computeSha256Manifest(
    Map<String, Uint8List> files,
  ) {
    final sortedKeys = files.keys.toList()..sort();
    return {
      for (final key in sortedKeys)
        key: sha256.convert(files[key]!).toString(),
    };
  }

  static String computeGitBlobSha1(Uint8List bytes) {
    final header = utf8.encode('blob ${bytes.length}\x00');
    final combined = Uint8List(header.length + bytes.length)
      ..setRange(0, header.length, header)
      ..setRange(header.length, header.length + bytes.length, bytes);
    return sha1.convert(combined).toString();
  }

  static IncrementalPublishPlan diffBySha256({
    required Map<String, Uint8List> nextFiles,
    required Map<String, String> previousSha256,
  }) {
    final targetSha = computeSha256Manifest(nextFiles);
    final added = <String>[];
    final modified = <String>[];
    final unchanged = <String>[];

    for (final entry in targetSha.entries) {
      final prev = previousSha256[entry.key];
      if (prev == null) {
        added.add(entry.key);
      } else if (prev == entry.value) {
        unchanged.add(entry.key);
      } else {
        modified.add(entry.key);
      }
    }

    final deleted = previousSha256.keys
        .where((path) => path != asanManifestFilename && !targetSha.containsKey(path))
        .toList()
      ..sort();

    return IncrementalPublishPlan(
      targetSha256: targetSha,
      added: added,
      modified: modified,
      unchanged: unchanged,
      deleted: deleted,
    );
  }

  static String encodeManifestJson(Map<String, String> filesSha256) {
    final sorted = <String, String>{};
    final keys = filesSha256.keys.toList()..sort();
    for (final key in keys) {
      sorted[key] = filesSha256[key]!;
    }
    return jsonEncode({'version': 1, 'files': sorted});
  }

  static Map<String, String> decodeManifestJson(Uint8List bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is Map<String, dynamic> && decoded['files'] is Map) {
        final raw = decoded['files'] as Map;
        return {
          for (final entry in raw.entries)
            if (entry.key is String && entry.value is String)
              entry.key as String: entry.value as String,
        };
      }
    } on Object {
      // Fall back to empty manifest when remote file is unreadable.
    }
    return const {};
  }

  static String contentTypeFor(String path) {
    final extension = path.split('.').last.toLowerCase();
    return switch (extension) {
      'css' => 'text/css; charset=utf-8',
      'html' => 'text/html; charset=utf-8',
      'js' || 'mjs' => 'text/javascript; charset=utf-8',
      'json' || 'webmanifest' => 'application/json; charset=utf-8',
      'svg' => 'image/svg+xml',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'ico' => 'image/x-icon',
      'woff' => 'font/woff',
      'woff2' => 'font/woff2',
      'xml' => 'application/xml; charset=utf-8',
      'txt' => 'text/plain; charset=utf-8',
      'pdf' => 'application/pdf',
      _ => 'application/octet-stream',
    };
  }

  /// Rewrites root-relative asset/page links when deploying to a subpath (e.g. GitHub Pages project repo `/<repo>`).
  static Map<String, Uint8List> rewriteSubpathLinks(
    Map<String, Uint8List> files,
    String basePath,
  ) {
    final cleanBase = basePath.replaceAll(RegExp(r'^/+|/+$'), '');
    if (cleanBase.isEmpty) return files;
    final prefix = '/$cleanBase';
    final attrPattern = RegExp(
      r'''\b(href|src|action)=("|')(\/(?!\/)[^"']*)\2''',
      caseSensitive: false,
    );
    return {
      for (final entry in files.entries)
        entry.key: entry.key.toLowerCase().endsWith('.html')
            ? Uint8List.fromList(
                utf8.encode(
                  utf8.decode(entry.value).replaceAllMapped(attrPattern, (m) {
                    final attr = m.group(1)!;
                    final quote = m.group(2)!;
                    final rawPath = m.group(3)!;
                    if (rawPath == prefix || rawPath.startsWith('$prefix/')) {
                      return m.group(0)!;
                    }
                    return '$attr=$quote$prefix$rawPath$quote';
                  }),
                ),
              )
            : entry.value,
    };
  }

  static String formatIncrementalSummary({
    required String hostLabel,
    required int added,
    required int modified,
    required int unchanged,
    required int deleted,
  }) {
    final changed = added + modified;
    if (changed == 0 && deleted == 0) {
      return 'سایت در $hostLabel از قبل به‌روز بود؛ $unchanged فایل بدون تغییر بررسی شد.';
    }
    final parts = <String>[];
    if (changed > 0) parts.add('$changed فایل تغییریافته/جدید بارگذاری شد');
    if (deleted > 0) parts.add('$deleted فایل حذف‌شده پاک شد');
    if (unchanged > 0) parts.add('$unchanged فایل بدون تغییر دست‌نخورده ماند');
    return 'انتشار در $hostLabel انجام شد (${parts.join('، ')}).';
  }
}
