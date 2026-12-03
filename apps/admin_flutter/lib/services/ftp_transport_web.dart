import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'ftp_transport_stub.dart';

class WebRelayFtpTransport implements FtpTransport {
  final http.Client _http;

  WebRelayFtpTransport({http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  @override
  Future<Map<String, String>> readRemoteManifest(FtpCredentials creds) async {
    final resp = await _post({
      'action': 'manifest',
      'host': creds.host,
      'port': creds.port,
      'username': creds.username,
      'password': creds.password,
      'remotePath': creds.remotePath,
      'useFtps': creds.useFtps,
    });
    final files = resp['files'];
    if (files is Map<String, dynamic>) {
      return {
        for (final entry in files.entries)
          if (entry.value is String) entry.key: entry.value as String,
      };
    }
    return const {};
  }

  @override
  Future<void> syncDelta({
    required FtpCredentials creds,
    required Map<String, Uint8List> uploadFiles,
    required List<String> deletePaths,
    required String manifestJson,
    void Function(String message)? onProgress,
  }) async {
    onProgress?.call('در حال انتقال فایل‌های تغییریافته به سرور FTP...');
    await _post({
      'action': 'sync',
      'host': creds.host,
      'port': creds.port,
      'username': creds.username,
      'password': creds.password,
      'remotePath': creds.remotePath,
      'useFtps': creds.useFtps,
      'uploadFiles': {
        for (final entry in uploadFiles.entries)
          entry.key: base64Encode(entry.value),
      },
      'deletePaths': deletePaths,
      'manifestJson': manifestJson,
    });
  }

  Future<Map<String, dynamic>> _post(Map<String, dynamic> body) async {
    late http.Response response;
    try {
      response = await _http
          .post(
            Uri.base.resolve('/api/publish/ftp'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(minutes: 3));
    } catch (e) {
      throw ApiException(
        'ارتباط FTP در نسخهٔ وب نیازمند سرور همراه استودیو یا نسخهٔ اندروید/دسکتاپ است ($e).',
      );
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      decoded = null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final err = decoded is Map<String, dynamic>
          ? decoded['error'] as String?
          : null;
      throw ApiException(
        err ?? 'خطا در انتشار FTP (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    if (decoded is Map<String, dynamic>) return decoded;
    return const {};
  }
}

FtpTransport createPlatformFtpTransport() => WebRelayFtpTransport();
