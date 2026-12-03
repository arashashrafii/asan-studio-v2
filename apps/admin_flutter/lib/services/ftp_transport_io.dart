import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'api_client.dart';
import 'ftp_transport_stub.dart';
import 'incremental_publish.dart';

class NativeSocketFtpTransport implements FtpTransport {
  @override
  Future<Map<String, String>> readRemoteManifest(FtpCredentials creds) async {
    final client = await _NativeFtpSession.connect(creds);
    try {
      final root = _normalizeRoot(creds.remotePath);
      final bytes = await client.retrieve(_join(root, asanManifestFilename));
      if (bytes == null || bytes.isEmpty) return const {};
      return IncrementalPublishHelper.decodeManifestJson(bytes);
    } finally {
      await client.close();
    }
  }

  @override
  Future<void> syncDelta({
    required FtpCredentials creds,
    required Map<String, Uint8List> uploadFiles,
    required List<String> deletePaths,
    required String manifestJson,
    void Function(String message)? onProgress,
  }) async {
    final client = await _NativeFtpSession.connect(creds);
    try {
      final root = _normalizeRoot(creds.remotePath);
      final uploadEntries = uploadFiles.entries.toList();
      for (var i = 0; i < uploadEntries.length; i++) {
        final entry = uploadEntries[i];
        onProgress?.call(
          'آپلود فایل‌های تغییریافته روی FTP (${i + 1} از ${uploadEntries.length})...',
        );
        await client.store(_join(root, entry.key), entry.value);
      }
      for (var i = 0; i < deletePaths.length; i++) {
        final path = deletePaths[i];
        onProgress?.call(
          'حذف فایل‌های قدیمی از FTP (${i + 1} از ${deletePaths.length})...',
        );
        await client.delete(_join(root, path));
      }
      await client.store(
        _join(root, asanManifestFilename),
        Uint8List.fromList(utf8.encode(manifestJson)),
      );
    } finally {
      await client.close();
    }
  }

  static String _normalizeRoot(String raw) {
    final trimmed = raw.trim().replaceAll('\\', '/');
    if (trimmed.isEmpty || trimmed == '.') return '/';
    return trimmed.startsWith('/') ? trimmed.replaceAll(RegExp(r'/+$'), '') : '/${trimmed.replaceAll(RegExp(r'/+$'), '')}';
  }

  static String _join(String root, String rel) {
    final cleanRel = rel.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
    if (root == '/' || root.isEmpty) return '/$cleanRel';
    return '$root/$cleanRel';
  }
}

class _NativeFtpSession {
  Socket _socket;
  late StreamIterator<List<int>> _chunks;
  final List<int> _buffer = [];
  final String _host;
  bool _protActive = false;
  final Set<String> _createdDirs = {};

  _NativeFtpSession._(this._socket, this._host) {
    _chunks = StreamIterator<List<int>>(_socket);
  }

  static Future<_NativeFtpSession> connect(FtpCredentials creds) async {
    late Socket sock;
    try {
      sock = await Socket.connect(
        creds.host,
        creds.port,
        timeout: const Duration(seconds: 15),
      );
    } catch (e) {
      throw ApiException('اتصال به سرور FTP (${creds.host}:${creds.port}) برقرار نشد: $e');
    }

    final session = _NativeFtpSession._(sock, creds.host);
    try {
      final welcome = await session._readReply();
      if (welcome.code < 200 || welcome.code >= 300) {
        throw ApiException('سرور FTP آماده پذیرش نیست: ${welcome.message}');
      }

      if (creds.useFtps) {
        final authResp = await session._command('AUTH TLS');
        if (authResp.code != 234 && authResp.code != 334) {
          throw ApiException('سرور از FTPS (AUTH TLS) پشتیبانی نکرد: ${authResp.message}');
        }
        final tlsSock = await SecureSocket.secure(session._socket, host: creds.host);
        session._socket = tlsSock;
        session._buffer.clear();
        session._chunks = StreamIterator<List<int>>(tlsSock);
      }

      final userResp = await session._command('USER ${creds.username}');
      if (userResp.code == 331 || userResp.code == 332) {
        final passResp = await session._command('PASS ${creds.password}');
        if (passResp.code < 200 || passResp.code >= 300) {
          throw ApiException('نام کاربری یا رمز عبور FTP اشتباه است: ${passResp.message}');
        }
      } else if (userResp.code < 200 || userResp.code >= 300) {
        throw ApiException('ورود به سرور FTP ناموفق بود: ${userResp.message}');
      }

      if (creds.useFtps) {
        final pbsz = await session._command('PBSZ 0');
        if (pbsz.code < 200 || pbsz.code >= 300) {
          throw ApiException('تنظیم بافر امن FTPS ناموفق بود: ${pbsz.message}');
        }
        final prot = await session._command('PROT P');
        if (prot.code < 200 || prot.code >= 300) {
          throw ApiException('فعال‌سازی انتقال داده امن FTPS ناموفق بود: ${prot.message}');
        }
        session._protActive = true;
      }

      final typeResp = await session._command('TYPE I');
      if (typeResp.code < 200 || typeResp.code >= 300) {
        throw ApiException('تنظیم حالت باینری FTP ناموفق بود: ${typeResp.message}');
      }
      return session;
    } catch (_) {
      await session.close();
      rethrow;
    }
  }

  Future<void> close() async {
    try {
      await _command('QUIT').timeout(const Duration(seconds: 3));
    } catch (_) {}
    try {
      await _chunks.cancel();
    } catch (_) {}
    try {
      await _socket.close();
    } catch (_) {}
  }

  Future<String> _readLine() async {
    while (true) {
      final nlIndex = _buffer.indexOf(10);
      if (nlIndex >= 0) {
        final rawLine = _buffer.sublist(0, nlIndex + 1);
        _buffer.removeRange(0, nlIndex + 1);
        return utf8.decode(rawLine, allowMalformed: true).replaceAll(RegExp(r'[\r\n]+$'), '');
      }
      final hasMore = await _chunks.moveNext().timeout(const Duration(seconds: 45));
      if (!hasMore) {
        throw const ApiException('اتصال FTP به‌صورت غیرمنتظره بسته شد.');
      }
      _buffer.addAll(_chunks.current);
    }
  }

  Future<({int code, String message})> _readReply() async {
    final first = await _readLine();
    if (first.length < 3) {
      throw ApiException('پاسخ نامعتبر از سرور FTP: $first');
    }
    final code = int.tryParse(first.substring(0, 3));
    if (code == null) {
      throw ApiException('کد پاسخ نامعتبر از سرور FTP: $first');
    }
    final lines = <String>[first];
    if (first.length >= 4 && first[3] == '-') {
      final endPrefix = '${first.substring(0, 3)} ';
      while (true) {
        final next = await _readLine();
        lines.add(next);
        if (next.startsWith(endPrefix)) break;
      }
    }
    return (code: code, message: lines.join('\n'));
  }

  Future<({int code, String message})> _command(String cmd) async {
    if (cmd.contains('\r') || cmd.contains('\n')) {
      throw const ApiException('دستور FTP نامعتبر است.');
    }
    _socket.add(utf8.encode('$cmd\r\n'));
    await _socket.flush();
    return _readReply();
  }

  Future<Socket> _openPassiveDataSocket() async {
    var dataPort = 0;
    var dataHost = _host;
    final epsv = await _command('EPSV');
    if (epsv.code == 229) {
      final m = RegExp(r'\(\|\|\|(\d+)\|\)').firstMatch(epsv.message);
      if (m != null) {
        dataPort = int.tryParse(m.group(1)!) ?? 0;
      }
    }
    if (dataPort <= 0) {
      final pasv = await _command('PASV');
      if (pasv.code != 227) {
        throw ApiException('حالت Passive در FTP برقرار نشد: ${pasv.message}');
      }
      final m = RegExp(r'\((\d+),(\d+),(\d+),(\d+),(\d+),(\d+)\)').firstMatch(pasv.message);
      if (m == null) {
        throw ApiException('نشانی Passive در پاسخ FTP یافت نشد: ${pasv.message}');
      }
      final p1 = int.parse(m.group(5)!);
      final p2 = int.parse(m.group(6)!);
      dataPort = p1 * 256 + p2;
      final candidateIp = '${m.group(1)}.${m.group(2)}.${m.group(3)}.${m.group(4)}';
      final parsedIp = InternetAddress.tryParse(candidateIp);
      if (parsedIp != null && !parsedIp.isLoopback && !candidateIp.startsWith('10.') && !candidateIp.startsWith('192.168.')) {
        dataHost = candidateIp;
      }
    }

    final rawData = await Socket.connect(
      dataHost,
      dataPort,
      timeout: const Duration(seconds: 15),
    );
    if (_protActive) {
      return SecureSocket.secure(rawData, host: _host);
    }
    return rawData;
  }

  Future<void> _ensureDir(String dir) async {
    if (dir.isEmpty || dir == '/' || dir == '.' || _createdDirs.contains(dir)) {
      return;
    }
    final isAbs = dir.startsWith('/');
    final parts = dir.split('/').where((p) => p.isNotEmpty);
    var cur = isAbs ? '/' : '';
    for (final part in parts) {
      cur = (cur == '/' || cur.isEmpty) ? '$cur$part' : '$cur/$part';
      if (_createdDirs.contains(cur)) continue;
      final mkd = await _command('MKD $cur');
      if ((mkd.code >= 200 && mkd.code < 300) || mkd.code == 550 || mkd.code == 521) {
        _createdDirs.add(cur);
        continue;
      }
      final cwd = await _command('CWD $cur');
      if (cwd.code < 200 || cwd.code >= 300) {
        throw ApiException('ساخت پوشهٔ «$cur» روی FTP ناموفق بود: ${cwd.message}');
      }
      _createdDirs.add(cur);
    }
  }

  Future<Uint8List?> retrieve(String remotePath) async {
    final dataSock = await _openPassiveDataSocket();
    final resp = await _command('RETR $remotePath');
    if (resp.code == 550) {
      await dataSock.close();
      return null;
    }
    if (resp.code != 150 && resp.code != 125) {
      await dataSock.close();
      throw ApiException('خواندن فایل «$remotePath» از FTP ناموفق بود: ${resp.message}');
    }
    final builder = BytesBuilder(copy: false);
    await for (final chunk in dataSock) {
      builder.add(chunk);
    }
    await dataSock.close();
    final done = await _readReply();
    if (done.code < 200 || done.code >= 300) {
      throw ApiException('تکمیل دریافت از FTP ناموفق بود: ${done.message}');
    }
    return builder.takeBytes();
  }

  Future<void> store(String remotePath, Uint8List bytes) async {
    final lastSlash = remotePath.lastIndexOf('/');
    if (lastSlash > 0) {
      await _ensureDir(remotePath.substring(0, lastSlash));
    }
    final dataSock = await _openPassiveDataSocket();
    final resp = await _command('STOR $remotePath');
    if (resp.code != 150 && resp.code != 125) {
      await dataSock.close();
      throw ApiException('ارسال فایل «$remotePath» به FTP ناموفق بود: ${resp.message}');
    }
    dataSock.add(bytes);
    await dataSock.flush();
    await dataSock.close();
    final done = await _readReply();
    if (done.code < 200 || done.code >= 300) {
      throw ApiException('ذخیرهٔ فایل «$remotePath» روی FTP تأیید نشد: ${done.message}');
    }
  }

  Future<void> delete(String remotePath) async {
    final resp = await _command('DELE $remotePath');
    if (resp.code >= 200 && resp.code < 300 || resp.code == 550) return;
    throw ApiException('حذف فایل «$remotePath» از FTP ناموفق بود: ${resp.message}');
  }
}

FtpTransport createPlatformFtpTransport() => NativeSocketFtpTransport();
