import 'dart:typed_data';

class FtpCredentials {
  final String host;
  final int port;
  final String username;
  final String password;
  final String remotePath;
  final bool useFtps;
  final String? publicUrl;

  const FtpCredentials({
    required this.host,
    this.port = 21,
    required this.username,
    required this.password,
    this.remotePath = '/public_html',
    this.useFtps = false,
    this.publicUrl,
  });
}

abstract interface class FtpTransport {
  Future<Map<String, String>> readRemoteManifest(FtpCredentials creds);
  Future<void> syncDelta({
    required FtpCredentials creds,
    required Map<String, Uint8List> uploadFiles,
    required List<String> deletePaths,
    required String manifestJson,
    void Function(String message)? onProgress,
  });
}

FtpTransport createPlatformFtpTransport() {
  throw UnsupportedError('انتقال FTP در این پلتفرم پشتیبانی نمی‌شود.');
}
