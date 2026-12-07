import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'host_secret_store.dart';
import 'incremental_publish.dart';

class ArvanRegionPreset {
  final String region;
  final String label;
  final String endpoint;

  const ArvanRegionPreset({
    required this.region,
    required this.label,
    required this.endpoint,
  });
}

class ArvanCloudStatus {
  final bool connected;
  final String? bucketName;
  final String region;
  final String endpoint;
  final String? accessKeyPreview;

  const ArvanCloudStatus({
    required this.connected,
    this.bucketName,
    this.region = 'ir-thr-at1',
    this.endpoint = 's3.ir-thr-at1.arvanstorage.ir',
    this.accessKeyPreview,
  });
}

class AwsSigV4Signer {
  AwsSigV4Signer._();

  static String sha256Hex(Uint8List bytes) => sha256.convert(bytes).toString();

  static String _hmacHex(List<int> key, String data) =>
      Hmac(sha256, key).convert(utf8.encode(data)).toString();

  static List<int> _hmacBytes(List<int> key, String data) =>
      Hmac(sha256, key).convert(utf8.encode(data)).bytes;

  static String _encodeRfc3986(String input) {
    final bytes = utf8.encode(input);
    final buf = StringBuffer();
    for (final b in bytes) {
      final isUnreserved = (b >= 0x41 && b <= 0x5A) || // A-Z
          (b >= 0x61 && b <= 0x7A) || // a-z
          (b >= 0x30 && b <= 0x39) || // 0-9
          b == 0x2D || // -
          b == 0x5F || // _
          b == 0x2E || // .
          b == 0x7E; // ~
      if (isUnreserved) {
        buf.writeCharCode(b);
      } else {
        buf.write('%${b.toRadixString(16).toUpperCase().padLeft(2, '0')}');
      }
    }
    return buf.toString();
  }

  static String canonicalUri(String path) {
    final clean = path.startsWith('/') ? path : '/$path';
    return clean.split('/').map(_encodeRfc3986).join('/');
  }

  static String canonicalQuery(Map<String, String> query) {
    if (query.isEmpty) return '';
    final pairs = query.entries
        .map((e) => MapEntry(_encodeRfc3986(e.key), _encodeRfc3986(e.value)))
        .toList()
      ..sort((a, b) {
        final keyCmp = a.key.compareTo(b.key);
        return keyCmp != 0 ? keyCmp : a.value.compareTo(b.value);
      });
    return pairs.map((p) => '${p.key}=${p.value}').join('&');
  }

  static Map<String, String> signHeaders({
    required String method,
    required String host,
    required String path,
    Map<String, String> query = const {},
    Map<String, String> extraHeaders = const {},
    required Uint8List payloadBytes,
    required String accessKey,
    required String secretKey,
    required String region,
    String service = 's3',
    DateTime? now,
  }) {
    final utcNow = (now ?? DateTime.now()).toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    final dateStamp =
        '${utcNow.year}${two(utcNow.month)}${two(utcNow.day)}';
    final amzDate =
        '${dateStamp}T${two(utcNow.hour)}${two(utcNow.minute)}${two(utcNow.second)}Z';
    final payloadHash = sha256Hex(payloadBytes);

    final signedMap = <String, String>{
      'host': host,
      'x-amz-content-sha256': payloadHash,
      'x-amz-date': amzDate,
      for (final entry in extraHeaders.entries)
        entry.key.toLowerCase().trim(): entry.value.trim(),
    };

    final sortedHeaderKeys = signedMap.keys.toList()..sort();
    final canonicalHeaders = sortedHeaderKeys
        .map((k) => '$k:${signedMap[k]}\n')
        .join();
    final signedHeadersList = sortedHeaderKeys.join(';');

    final canonicalRequest = [
      method.toUpperCase(),
      canonicalUri(path),
      canonicalQuery(query),
      canonicalHeaders,
      signedHeadersList,
      payloadHash,
    ].join('\n');

    final scope = '$dateStamp/$region/$service/aws4_request';
    final stringToSign = [
      'AWS4-HMAC-SHA256',
      amzDate,
      scope,
      sha256Hex(Uint8List.fromList(utf8.encode(canonicalRequest))),
    ].join('\n');

    final kDate = _hmacBytes(utf8.encode('AWS4$secretKey'), dateStamp);
    final kRegion = _hmacBytes(kDate, region);
    final kService = _hmacBytes(kRegion, service);
    final kSigning = _hmacBytes(kService, 'aws4_request');
    final signature = _hmacHex(kSigning, stringToSign);

    final result = <String, String>{
      for (final entry in extraHeaders.entries) entry.key: entry.value,
      'x-amz-date': amzDate,
      'x-amz-content-sha256': payloadHash,
      'Authorization':
          'AWS4-HMAC-SHA256 Credential=$accessKey/$scope, SignedHeaders=$signedHeadersList, Signature=$signature',
    };
    return result;
  }
}

class ArvanCloudPublisher {
  static const List<ArvanRegionPreset> presets = [
    ArvanRegionPreset(
      region: 'ir-thr-at1',
      label: 'Tehran (Simin - ir-thr-at1)',
      endpoint: 's3.ir-thr-at1.arvanstorage.ir',
    ),
    ArvanRegionPreset(
      region: 'ir-thr-at2',
      label: 'Tehran (Forrest - ir-thr-at2)',
      endpoint: 's3.ir-thr-at2.arvanstorage.ir',
    ),
    ArvanRegionPreset(
      region: 'ir-tbz-sh1',
      label: 'Tabriz (Shahriar - ir-tbz-sh1)',
      endpoint: 's3.ir-tbz-sh1.arvanstorage.ir',
    ),
  ];

  static const _accessKeySecretKey = 'arvan.s3.access_key';
  static const _secretKeySecretKey = 'arvan.s3.secret_key';
  static const _prefBucketKey = 'studio-arvan-bucket-v1';
  static const _prefRegionKey = 'studio-arvan-region-v1';
  static const _prefEndpointKey = 'studio-arvan-endpoint-v1';
  static const _prefAccessPreviewKey = 'studio-arvan-access-preview-v1';

  final http.Client _http;
  final HostSecretStore _secrets;
  final bool _useWebRelay;
  final DateTime Function() _now;

  String? _bucketName;
  String _region = 'ir-thr-at1';
  String _endpoint = 's3.ir-thr-at1.arvanstorage.ir';
  String? _accessKeyPreview;

  ArvanCloudPublisher({
    http.Client? httpClient,
    HostSecretStore? secretStore,
    bool? useWebRelay,
    DateTime Function()? now,
  }) : _http = httpClient ?? http.Client(),
       _secrets = secretStore ?? PlatformHostSecretStore(),
       _useWebRelay = useWebRelay ?? kIsWeb,
       _now = now ?? DateTime.now;

  static String normalizeBucketName(String raw) {
    var cleaned = raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9-]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (cleaned.length < 3) {
      cleaned = '${cleaned.isEmpty ? 'asan-site' : cleaned}-site';
    }
    if (cleaned.length > 63) {
      cleaned = cleaned.substring(0, 63).replaceAll(RegExp(r'-+$'), '');
    }
    return cleaned;
  }

  static String _maskKey(String key) {
    if (key.length <= 6) return '***';
    return '${key.substring(0, 4)}…${key.substring(key.length - 3)}';
  }

  Future<ArvanCloudStatus> loadStatus() async {
    final prefs = await SharedPreferences.getInstance();
    _bucketName = prefs.getString(_prefBucketKey);
    _region = prefs.getString(_prefRegionKey) ?? 'ir-thr-at1';
    _endpoint = prefs.getString(_prefEndpointKey) ?? 's3.ir-thr-at1.arvanstorage.ir';
    _accessKeyPreview = prefs.getString(_prefAccessPreviewKey);
    final ak = await _secrets.readSecret(_accessKeySecretKey);
    final sk = await _secrets.readSecret(_secretKeySecretKey);
    final connected =
        ak != null && ak.isNotEmpty && sk != null && sk.isNotEmpty;
    return ArvanCloudStatus(
      connected: connected,
      bucketName: _bucketName,
      region: _region,
      endpoint: _endpoint,
      accessKeyPreview: connected ? _accessKeyPreview : null,
    );
  }

  Future<ArvanCloudStatus> connect({
    required String accessKey,
    required String secretKey,
    String? bucketName,
    String? region,
    String? endpoint,
  }) async {
    final ak = accessKey.trim();
    final sk = secretKey.trim();
    if (ak.isEmpty || sk.isEmpty) {
      throw const ApiException('ArvanCloud Access Key and Secret Key are required.');
    }
    final resolvedRegion =
        (region != null && region.trim().isNotEmpty) ? region.trim() : _region;
    final resolvedEndpoint = _cleanEndpoint(
      (endpoint != null && endpoint.trim().isNotEmpty)
          ? endpoint.trim()
          : 's3.$resolvedRegion.arvanstorage.ir',
    );
    final resolvedBucket = (bucketName != null && bucketName.trim().isNotEmpty)
        ? normalizeBucketName(bucketName)
        : _bucketName;

    // Verify credentials cleanly with ListBuckets (GET /)
    final probe = await _signedRequest(
      method: 'GET',
      endpoint: resolvedEndpoint,
      region: resolvedRegion,
      path: '/',
      accessKey: ak,
      secretKey: sk,
    );
    if (probe.statusCode == 401 || probe.statusCode == 403) {
      throw const ApiException(
        'Invalid ArvanCloud credentials or insufficient permissions.',
        statusCode: 403,
      );
    }
    if (probe.statusCode < 200 || probe.statusCode >= 300) {
      throw ApiException(
        'Failed to verify ArvanCloud connection (HTTP ${probe.statusCode}).',
        statusCode: probe.statusCode,
      );
    }

    await _secrets.writeSecret(_accessKeySecretKey, ak);
    await _secrets.writeSecret(_secretKeySecretKey, sk);

    _region = resolvedRegion;
    _endpoint = resolvedEndpoint;
    _bucketName = resolvedBucket;
    _accessKeyPreview = _maskKey(ak);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefRegionKey, _region);
    await prefs.setString(_prefEndpointKey, _endpoint);
    await prefs.setString(_prefAccessPreviewKey, _accessKeyPreview!);
    if (_bucketName != null) {
      await prefs.setString(_prefBucketKey, _bucketName!);
    }

    return ArvanCloudStatus(
      connected: true,
      bucketName: _bucketName,
      region: _region,
      endpoint: _endpoint,
      accessKeyPreview: _accessKeyPreview,
    );
  }

  Future<void> disconnect() async {
    _accessKeyPreview = null;
    await _secrets.deleteSecret(_accessKeySecretKey);
    await _secrets.deleteSecret(_secretKeySecretKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefAccessPreviewKey);
  }

  Future<CloudflarePublishResult> publish({
    required Map<String, Uint8List> rawFiles,
    required String derivedBucketSlug,
    String? bucketNameOverride,
    String? regionOverride,
    String? endpointOverride,
    void Function(String message)? onProgress,
  }) async {
    final ak = await _secrets.readSecret(_accessKeySecretKey);
    final sk = await _secrets.readSecret(_secretKeySecretKey);
    if (ak == null || ak.isEmpty || sk == null || sk.isEmpty) {
      throw const ApiException('Connect your ArvanCloud credentials first.');
    }

    final region = (regionOverride?.trim().isNotEmpty ?? false)
        ? regionOverride!.trim()
        : _region;
    final endpoint = _cleanEndpoint(
      (endpointOverride?.trim().isNotEmpty ?? false)
          ? endpointOverride!
          : 's3.$region.arvanstorage.ir',
    );
    final bucket = normalizeBucketName(
      (bucketNameOverride?.trim().isNotEmpty ?? false)
          ? bucketNameOverride!
          : (_bucketName?.isNotEmpty == true ? _bucketName! : derivedBucketSlug),
    );

    final prefs = await SharedPreferences.getInstance();
    _region = region;
    _endpoint = endpoint;
    _bucketName = bucket;
    await prefs.setString(_prefRegionKey, region);
    await prefs.setString(_prefEndpointKey, endpoint);
    await prefs.setString(_prefBucketKey, bucket);

    final files = IncrementalPublishHelper.validateBuildFiles(rawFiles);

    // 1. Ensure bucket exists and static website hosting is enabled
    onProgress?.call('Checking ArvanCloud bucket "$bucket"...');
    final headResp = await _signedRequest(
      method: 'HEAD',
      endpoint: endpoint,
      region: region,
      path: '/$bucket',
      accessKey: ak,
      secretKey: sk,
    );
    if (headResp.statusCode == 404) {
      onProgress?.call('Creating public bucket "$bucket" on ArvanCloud...');
      final createResp = await _signedRequest(
        method: 'PUT',
        endpoint: endpoint,
        region: region,
        path: '/$bucket',
        extraHeaders: const {'x-amz-acl': 'public-read'},
        accessKey: ak,
        secretKey: sk,
      );
      if (createResp.statusCode < 200 || createResp.statusCode >= 300) {
        throw ApiException(
          'Failed to create ArvanCloud bucket "$bucket" (HTTP ${createResp.statusCode}).',
          statusCode: createResp.statusCode,
        );
      }
    } else if (headResp.statusCode < 200 || headResp.statusCode >= 300) {
      throw ApiException(
        'Cannot access ArvanCloud bucket "$bucket" (HTTP ${headResp.statusCode}).',
        statusCode: headResp.statusCode,
      );
    }

    const websiteXml =
        '<WebsiteConfiguration xmlns="http://s3.amazonaws.com/doc/2006-03-01/"><IndexDocument><Suffix>index.html</Suffix></IndexDocument><ErrorDocument><Key>404.html</Key></ErrorDocument></WebsiteConfiguration>';
    await _signedRequest(
      method: 'PUT',
      endpoint: endpoint,
      region: region,
      path: '/$bucket',
      query: const {'website': ''},
      extraHeaders: const {'Content-Type': 'application/xml'},
      body: Uint8List.fromList(utf8.encode(websiteXml)),
      accessKey: ak,
      secretKey: sk,
    );

    // 2. List remote objects + optional manifest for incremental diff
    onProgress?.call('Fetching remote bucket object list...');
    final remoteEtags = await _listAllObjects(
      bucket: bucket,
      endpoint: endpoint,
      region: region,
      accessKey: ak,
      secretKey: sk,
    );

    Map<String, String> remoteSha256 = const {};
    if (remoteEtags.containsKey(asanManifestFilename)) {
      final manifestResp = await _signedRequest(
        method: 'GET',
        endpoint: endpoint,
        region: region,
        path: '/$bucket/$asanManifestFilename',
        accessKey: ak,
        secretKey: sk,
      );
      if (manifestResp.statusCode >= 200 && manifestResp.statusCode < 300) {
        remoteSha256 =
            IncrementalPublishHelper.decodeManifestJson(manifestResp.bodyBytes);
      }
    }

    final targetSha256 = IncrementalPublishHelper.computeSha256Manifest(files);
    final added = <String>[];
    final modified = <String>[];
    final unchanged = <String>[];

    for (final entry in files.entries) {
      final key = entry.key;
      final bytes = entry.value;
      final remoteEtag = remoteEtags[key];
      if (remoteEtag == null) {
        added.add(key);
        continue;
      }
      final shaMatch = remoteSha256[key] == targetSha256[key];
      final md5Hex = md5.convert(bytes).toString().toLowerCase();
      final etagMatch = remoteEtag.toLowerCase() == md5Hex;
      if (shaMatch || etagMatch) {
        unchanged.add(key);
      } else {
        modified.add(key);
      }
    }

    final deleted = remoteEtags.keys
        .where((k) => k != asanManifestFilename && !files.containsKey(k))
        .toList()
      ..sort();

    final websiteUrl = _publicWebsiteUrl(bucket, region, endpoint);
    final toUpload = [...added, ...modified];

    if (toUpload.isEmpty && deleted.isEmpty) {
      return CloudflarePublishResult(
        url: websiteUrl,
        verified: true,
        providerId: 'arvan-cloud',
        projectName: bucket,
        environment: region,
        totalFiles: files.length,
        uploadedFiles: 0,
        modifiedFiles: 0,
        unchangedFiles: unchanged.length,
        deletedFiles: 0,
        message: IncrementalPublishHelper.formatIncrementalSummary(
          hostLabel: 'ArvanCloud',
          added: 0,
          modified: 0,
          unchanged: unchanged.length,
          deleted: 0,
        ),
      );
    }

    for (var i = 0; i < toUpload.length; i++) {
      final path = toUpload[i];
      final bytes = files[path]!;
      onProgress?.call(
        'Uploading changes to ArvanCloud (${i + 1} / ${toUpload.length})...',
      );
      final contentMd5 = base64Encode(md5.convert(bytes).bytes);
      final putResp = await _signedRequest(
        method: 'PUT',
        endpoint: endpoint,
        region: region,
        path: '/$bucket/$path',
        extraHeaders: {
          'Content-Type': IncrementalPublishHelper.contentTypeFor(path),
          'Content-MD5': contentMd5,
          'x-amz-acl': 'public-read',
        },
        body: bytes,
        accessKey: ak,
        secretKey: sk,
      );
      if (putResp.statusCode < 200 || putResp.statusCode >= 300) {
        throw ApiException(
          'Failed to upload "$path" to ArvanCloud (HTTP ${putResp.statusCode}).',
          statusCode: putResp.statusCode,
        );
      }
    }

    for (var i = 0; i < deleted.length; i++) {
      final path = deleted[i];
      onProgress?.call(
        'Deleting removed files from ArvanCloud (${i + 1} / ${deleted.length})...',
      );
      final delResp = await _signedRequest(
        method: 'DELETE',
        endpoint: endpoint,
        region: region,
        path: '/$bucket/$path',
        accessKey: ak,
        secretKey: sk,
      );
      if (delResp.statusCode < 200 ||
          (delResp.statusCode >= 300 && delResp.statusCode != 404)) {
        throw ApiException(
          'Failed to delete "$path" from ArvanCloud (HTTP ${delResp.statusCode}).',
          statusCode: delResp.statusCode,
        );
      }
    }

    // Store manifest for fast future SHA-256 comparison
    final manifestBytes = Uint8List.fromList(
      utf8.encode(IncrementalPublishHelper.encodeManifestJson(targetSha256)),
    );
    await _signedRequest(
      method: 'PUT',
      endpoint: endpoint,
      region: region,
      path: '/$bucket/$asanManifestFilename',
      extraHeaders: const {'Content-Type': 'application/json; charset=utf-8'},
      body: manifestBytes,
      accessKey: ak,
      secretKey: sk,
    );

    return CloudflarePublishResult(
      url: websiteUrl,
      verified: true,
      providerId: 'arvan-cloud',
      projectName: bucket,
      environment: region,
      totalFiles: files.length,
      uploadedFiles: toUpload.length,
      modifiedFiles: modified.length,
      unchangedFiles: unchanged.length,
      deletedFiles: deleted.length,
      message: IncrementalPublishHelper.formatIncrementalSummary(
        hostLabel: 'ArvanCloud',
        added: added.length,
        modified: modified.length,
        unchanged: unchanged.length,
        deleted: deleted.length,
      ),
    );
  }

  Future<Map<String, String>> _listAllObjects({
    required String bucket,
    required String endpoint,
    required String region,
    required String accessKey,
    required String secretKey,
  }) async {
    final objects = <String, String>{};
    String? continuation;
    while (true) {
      final query = <String, String>{'list-type': '2'};
      if (continuation != null && continuation.isNotEmpty) {
        query['continuation-token'] = continuation;
      }
      final resp = await _signedRequest(
        method: 'GET',
        endpoint: endpoint,
        region: region,
        path: '/$bucket',
        query: query,
        accessKey: accessKey,
        secretKey: secretKey,
      );
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw ApiException(
          'Failed to list ArvanCloud bucket objects (HTTP ${resp.statusCode}).',
          statusCode: resp.statusCode,
        );
      }
      final xml = utf8.decode(resp.bodyBytes);
      final contentsMatches = RegExp(
        r'<Contents>([\s\S]*?)</Contents>',
      ).allMatches(xml);
      for (final match in contentsMatches) {
        final block = match.group(1) ?? '';
        final key = _extractXmlTag(block, 'Key');
        final etag = _extractXmlTag(block, 'ETag')?.replaceAll('"', '');
        if (key != null && key.isNotEmpty && etag != null) {
          objects[key] = etag;
        }
      }
      final isTruncated = _extractXmlTag(xml, 'IsTruncated') == 'true';
      final nextToken = _extractXmlTag(xml, 'NextContinuationToken');
      if (!isTruncated || nextToken == null || nextToken.isEmpty) {
        break;
      }
      continuation = nextToken;
    }
    return objects;
  }

  static String? _extractXmlTag(String xml, String tag) {
    final match = RegExp('<$tag>([\\s\\S]*?)</$tag>').firstMatch(xml);
    if (match == null) return null;
    return match
        .group(1)!
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'");
  }

  static String _cleanEndpoint(String raw) {
    var cleaned = raw.trim().toLowerCase();
    cleaned = cleaned.replaceFirst(RegExp(r'^https?://'), '');
    cleaned = cleaned.replaceAll(RegExp(r'/.*$'), '');
    return cleaned.isEmpty ? 's3.ir-thr-at1.arvanstorage.ir' : cleaned;
  }

  static String _publicWebsiteUrl(
    String bucket,
    String region,
    String endpoint,
  ) {
    if (endpoint.endsWith('.arvanstorage.ir')) {
      return 'https://$bucket.s3-website.$region.arvanstorage.ir/';
    }
    return 'https://$endpoint/$bucket/index.html';
  }

  Future<http.Response> _signedRequest({
    required String method,
    required String endpoint,
    required String region,
    required String path,
    Map<String, String> query = const {},
    Map<String, String> extraHeaders = const {},
    Uint8List? body,
    required String accessKey,
    required String secretKey,
  }) async {
    final payload = body ?? Uint8List(0);
    final signedHeaders = AwsSigV4Signer.signHeaders(
      method: method,
      host: endpoint,
      path: path,
      query: query,
      extraHeaders: extraHeaders,
      payloadBytes: payload,
      accessKey: accessKey,
      secretKey: secretKey,
      region: region,
      now: _now(),
    );

    final encodedQuery = AwsSigV4Signer.canonicalQuery(query);
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final Uri uri;
    if (_useWebRelay) {
      final suffix = normalizedPath == '/' ? '' : normalizedPath.substring(1);
      final base = Uri.base.resolve('/api/arvan-s3/$suffix');
      uri = encodedQuery.isNotEmpty
          ? Uri.parse('${base.toString()}?$encodedQuery')
          : base;
      signedHeaders['X-Asan-S3-Endpoint'] = endpoint;
    } else {
      uri = Uri.parse(
        'https://$endpoint${AwsSigV4Signer.canonicalUri(normalizedPath)}${encodedQuery.isNotEmpty ? '?$encodedQuery' : ''}',
      );
    }

    final req = http.Request(method, uri)..headers.addAll(signedHeaders);
    if (payload.isNotEmpty) {
      req.bodyBytes = payload;
    }
    final streamed = await _http.send(req).timeout(const Duration(minutes: 2));
    return http.Response.fromStream(streamed);
  }
}
