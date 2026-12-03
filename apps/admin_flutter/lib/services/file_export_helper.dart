import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'browser_file_download_stub.dart'
    if (dart.library.js_interop) 'browser_file_download_web.dart';

class FileExportHelper {
  static Future<void> saveOrShareBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    if (kIsWeb) {
      downloadBrowserFile(bytes, fileName, mimeType);
      return;
    }

    try {
      await Share.shareXFiles([
        XFile.fromData(bytes, name: fileName, mimeType: mimeType),
      ]);
    } catch (_) {
      await FilePicker.platform.saveFile(
        dialogTitle: fileName,
        fileName: fileName,
        bytes: bytes,
      );
    }
  }

  static Future<void> saveOrShareString({
    required String content,
    required String fileName,
    required String mimeType,
  }) async {
    final bytes = Uint8List.fromList(utf8.encode(content));
    await saveOrShareBytes(
      bytes: bytes,
      fileName: fileName,
      mimeType: mimeType,
    );
  }

  static Future<void> copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
  }
}
