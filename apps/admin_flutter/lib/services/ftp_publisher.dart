import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'ftp_transport_stub.dart';
import 'ftp_transport_stub.dart'
    if (dart.library.io) 'ftp_transport_io.dart'
    if (dart.library.js_interop) 'ftp_transport_web.dart'
    as platform_ftp;
import 'host_secret_store.dart';
import 'incremental_publish.dart';

export 'ftp_transport_stub.dart' show FtpCredentials, FtpTransport;

class FtpStatus {
  final bool configured;
  final String host;
  final int port;
  final String username;
  final String remotePath;
  final bool useFtps;
  final String? publicUrl;

  const FtpStatus({
    required this.configured,
    this.host = '',
    this.port = 21,
    this.username = '',
    this.remotePath = '/public_html',
    this.useFtps = false,
    this.publicUrl,
  });
}

class FtpPublisher {
  static const _passwordSecretKey = 'ftp.publish.password';
  static const _prefHostKey = 'studio-ftp-host-v1';
  static const _prefPortKey = 'studio-ftp-port-v1';
  static const _prefUserKey = 'studio-ftp-user-v1';
  static const _prefPathKey = 'studio-ftp-path-v1';
  static const _prefFtpsKey = 'studio-ftp-ftps-v1';
  static const _prefUrlKey = 'studio-ftp-url-v1';

  final FtpTransport _transport;
  final HostSecretStore _secrets;

  String _host = '';
  int _port = 21;
  String _username = '';
  String _remotePath = '/public_html';
  bool _useFtps = false;
  String? _publicUrl;

  FtpPublisher({
    FtpTransport? transport,
    HostSecretStore? secretStore,
  }) : _transport = transport ?? platform_ftp.createPlatformFtpTransport(),
       _secrets = secretStore ?? PlatformHostSecretStore();

  Future<FtpStatus> loadStatus() async {
    final prefs = await SharedPreferences.getInstance();
    _host = prefs.getString(_prefHostKey) ?? '';
    _port = prefs.getInt(_prefPortKey) ?? 21;
    _username = prefs.getString(_prefUserKey) ?? '';
    _remotePath = prefs.getString(_prefPathKey) ?? '/public_html';
    _useFtps = prefs.getBool(_prefFtpsKey) ?? false;
    _publicUrl = prefs.getString(_prefUrlKey);
    final pwd = await _secrets.readSecret(_passwordSecretKey);
    final configured =
        _host.isNotEmpty &&
        _username.isNotEmpty &&
        pwd != null &&
        pwd.isNotEmpty;
    return FtpStatus(
      configured: configured,
      host: _host,
      port: _port,
      username: _username,
      remotePath: _remotePath,
      useFtps: _useFtps,
      publicUrl: _publicUrl,
    );
  }

  Future<FtpStatus> saveAndTestConnection(FtpCredentials creds) async {
    final host = creds.host.trim();
    final username = creds.username.trim();
    final password = creds.password;
    final port = creds.port <= 0 || creds.port > 65535 ? 21 : creds.port;
    final remotePath =
        creds.remotePath.trim().isEmpty ? '/public_html' : creds.remotePath.trim();
    final publicUrl = creds.publicUrl?.trim();

    if (host.isEmpty || username.isEmpty || password.isEmpty) {
      throw const ApiException('آدرس سرور، نام کاربری و رمز عبور FTP الزامی هستند.');
    }

    final normalized = FtpCredentials(
      host: host,
      port: port,
      username: username,
      password: password,
      remotePath: remotePath,
      useFtps: creds.useFtps,
      publicUrl: (publicUrl != null && publicUrl.isNotEmpty) ? publicUrl : null,
    );

    await _transport.readRemoteManifest(normalized);
    await _secrets.writeSecret(_passwordSecretKey, password);

    _host = host;
    _port = port;
    _username = username;
    _remotePath = remotePath;
    _useFtps = creds.useFtps;
    _publicUrl = normalized.publicUrl;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefHostKey, _host);
    await prefs.setInt(_prefPortKey, _port);
    await prefs.setString(_prefUserKey, _username);
    await prefs.setString(_prefPathKey, _remotePath);
    await prefs.setBool(_prefFtpsKey, _useFtps);
    if (_publicUrl != null) {
      await prefs.setString(_prefUrlKey, _publicUrl!);
    } else {
      await prefs.remove(_prefUrlKey);
    }

    return FtpStatus(
      configured: true,
      host: _host,
      port: _port,
      username: _username,
      remotePath: _remotePath,
      useFtps: _useFtps,
      publicUrl: _publicUrl,
    );
  }

  Future<void> disconnect() async {
    await _secrets.deleteSecret(_passwordSecretKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefHostKey);
    await prefs.remove(_prefPortKey);
    await prefs.remove(_prefUserKey);
    await prefs.remove(_prefPathKey);
    await prefs.remove(_prefFtpsKey);
    await prefs.remove(_prefUrlKey);
    _host = '';
    _port = 21;
    _username = '';
    _remotePath = '/public_html';
    _useFtps = false;
    _publicUrl = null;
  }

  Future<CloudflarePublishResult> publish({
    required Map<String, Uint8List> rawFiles,
    FtpCredentials? overrideCredentials,
    void Function(String message)? onProgress,
  }) async {
    late final FtpCredentials creds;
    if (overrideCredentials != null) {
      creds = overrideCredentials;
    } else {
      await loadStatus();
      final pwd = await _secrets.readSecret(_passwordSecretKey);
      if (_host.isEmpty || _username.isEmpty || pwd == null || pwd.isEmpty) {
        throw const ApiException('ابتدا اطلاعات اتصال FTP را وارد و ذخیره کنید.');
      }
      creds = FtpCredentials(
        host: _host,
        port: _port,
        username: _username,
        password: pwd,
        remotePath: _remotePath,
        useFtps: _useFtps,
        publicUrl: _publicUrl,
      );
    }

    final files = IncrementalPublishHelper.validateBuildFiles(rawFiles);
    onProgress?.call('در حال بررسی نسخهٔ فعلی سایت روی سرور FTP...');
    final remoteManifest = await _transport.readRemoteManifest(creds);
    final plan = IncrementalPublishHelper.diffBySha256(
      nextFiles: files,
      previousSha256: remoteManifest,
    );

    final targetUrl = (creds.publicUrl != null &&
            creds.publicUrl!.startsWith('http'))
        ? creds.publicUrl!
        : 'https://${creds.host}/';

    if (!plan.hasChanges) {
      return CloudflarePublishResult(
        url: targetUrl,
        verified: true,
        providerId: 'ftp',
        projectName: '${creds.host}:${creds.remotePath}',
        environment: creds.useFtps ? 'FTPS' : 'FTP',
        totalFiles: files.length,
        uploadedFiles: 0,
        modifiedFiles: 0,
        unchangedFiles: plan.unchanged.length,
        deletedFiles: 0,
        message: IncrementalPublishHelper.formatIncrementalSummary(
          hostLabel: creds.useFtps ? 'FTPS' : 'FTP',
          added: 0,
          modified: 0,
          unchanged: plan.unchanged.length,
          deleted: 0,
        ),
      );
    }

    final toUpload = <String, Uint8List>{
      for (final path in plan.filesToUpload) path: files[path]!,
    };
    final manifestJson =
        IncrementalPublishHelper.encodeManifestJson(plan.targetSha256);

    await _transport.syncDelta(
      creds: creds,
      uploadFiles: toUpload,
      deletePaths: plan.deleted,
      manifestJson: manifestJson,
      onProgress: onProgress,
    );

    return CloudflarePublishResult(
      url: targetUrl,
      verified: true,
      providerId: 'ftp',
      projectName: '${creds.host}:${creds.remotePath}',
      environment: creds.useFtps ? 'FTPS' : 'FTP',
      totalFiles: files.length,
      uploadedFiles: plan.uploadedCount,
      modifiedFiles: plan.modified.length,
      unchangedFiles: plan.unchanged.length,
      deletedFiles: plan.deleted.length,
      message: IncrementalPublishHelper.formatIncrementalSummary(
        hostLabel: creds.useFtps ? 'FTPS' : 'FTP',
        added: plan.added.length,
        modified: plan.modified.length,
        unchanged: plan.unchanged.length,
        deleted: plan.deleted.length,
      ),
    );
  }
}
