import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';

/// Zero-dependency pure-Dart standard PKZIP (STORE method 0) archive encoder.
///
/// Works identically across Android, iOS, macOS, Windows, Linux, and Web
/// without `dart:io` or external plugins.
class PureDartZip {
  PureDartZip._();

  static final List<int> _crc32Table = _buildCrc32Table();

  static List<int> _buildCrc32Table() {
    final table = List<int>.filled(256, 0);
    for (var i = 0; i < 256; i++) {
      var c = i;
      for (var bit = 0; bit < 8; bit++) {
        c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
      }
      table[i] = c;
    }
    return table;
  }

  /// Computes standard IEEE 802.3 CRC-32 checksum for [bytes].
  static int crc32(Uint8List bytes) {
    var crc = 0xFFFFFFFF;
    for (var i = 0; i < bytes.length; i++) {
      crc = _crc32Table[(crc ^ bytes[i]) & 0xFF] ^ (crc >>> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  /// Normalizes and validates an archive entry path to prevent Zip Slip traversal.
  static String validateEntryPath(String rawPath) {
    if (rawPath.isEmpty ||
        rawPath.startsWith('/') ||
        rawPath.contains(r'\') ||
        rawPath.contains('\x00')) {
      throw ArgumentError.value(rawPath, 'rawPath', 'Invalid ZIP entry path.');
    }
    final segments = rawPath.split('/');
    for (final segment in segments) {
      if (segment.isEmpty || segment == '.' || segment == '..') {
        throw ArgumentError.value(
          rawPath,
          'rawPath',
          'ZIP entry path contains invalid segment.',
        );
      }
    }
    return rawPath;
  }

  static (int dosTime, int dosDate) _dosTimestamp(DateTime dt) {
    final year = dt.year < 1980 ? 1980 : (dt.year > 2107 ? 2107 : dt.year);
    final dosTime = ((dt.hour & 0x1F) << 11) |
        ((dt.minute & 0x3F) << 5) |
        ((dt.second ~/ 2) & 0x1F);
    final dosDate =
        (((year - 1980) & 0x7F) << 9) | ((dt.month & 0x0F) << 5) | (dt.day & 0x1F);
    return (dosTime, dosDate);
  }

  /// Encodes [files] (`relativePath -> bytes`) into a valid `.zip` archive.
  static Uint8List encode(
    Map<String, Uint8List> files, {
    DateTime? modifiedAt,
  }) {
    final timestamp = (modifiedAt ?? DateTime.now()).toUtc();
    final (dosTime, dosDate) = _dosTimestamp(timestamp);

    final sortedPaths = files.keys.map(validateEntryPath).toList()..sort();
    final seen = <String>{};
    for (final path in sortedPaths) {
      if (!seen.add(path)) {
        throw ArgumentError('Duplicate ZIP entry path: $path');
      }
    }

    final localBuffer = BytesBuilder(copy: false);
    final centralBuffer = BytesBuilder(copy: false);

    const utf8Flag = 0x0800;
    const versionNeeded = 20; // PKZIP 2.0
    const versionMadeBy = (3 << 8) | 20; // UNIX + PKZIP 2.0
    const externalAttrs = 0x81A4 << 16; // -rw-r--r--

    for (final path in sortedPaths) {
      final data = files[path]!;
      final nameBytes = Uint8List.fromList(utf8.encode(path));
      final checksum = crc32(data);
      final localHeaderOffset = localBuffer.length;

      // Local File Header (30 bytes + filename)
      final localHeader = ByteData(30);
      localHeader.setUint32(0, 0x04034B50, Endian.little);
      localHeader.setUint16(4, versionNeeded, Endian.little);
      localHeader.setUint16(6, utf8Flag, Endian.little);
      localHeader.setUint16(8, 0, Endian.little); // STORE
      localHeader.setUint16(10, dosTime, Endian.little);
      localHeader.setUint16(12, dosDate, Endian.little);
      localHeader.setUint32(14, checksum, Endian.little);
      localHeader.setUint32(18, data.length, Endian.little);
      localHeader.setUint32(22, data.length, Endian.little);
      localHeader.setUint16(26, nameBytes.length, Endian.little);
      localHeader.setUint16(28, 0, Endian.little); // extra length

      localBuffer.add(localHeader.buffer.asUint8List());
      localBuffer.add(nameBytes);
      localBuffer.add(data);

      // Central Directory Header (46 bytes + filename)
      final centralHeader = ByteData(46);
      centralHeader.setUint32(0, 0x02014B50, Endian.little);
      centralHeader.setUint16(4, versionMadeBy, Endian.little);
      centralHeader.setUint16(6, versionNeeded, Endian.little);
      centralHeader.setUint16(8, utf8Flag, Endian.little);
      centralHeader.setUint16(10, 0, Endian.little); // STORE
      centralHeader.setUint16(12, dosTime, Endian.little);
      centralHeader.setUint16(14, dosDate, Endian.little);
      centralHeader.setUint32(16, checksum, Endian.little);
      centralHeader.setUint32(20, data.length, Endian.little);
      centralHeader.setUint32(24, data.length, Endian.little);
      centralHeader.setUint16(28, nameBytes.length, Endian.little);
      centralHeader.setUint16(30, 0, Endian.little); // extra length
      centralHeader.setUint16(32, 0, Endian.little); // comment length
      centralHeader.setUint16(34, 0, Endian.little); // disk start
      centralHeader.setUint16(36, 0, Endian.little); // internal attrs
      centralHeader.setUint32(38, externalAttrs, Endian.little);
      centralHeader.setUint32(42, localHeaderOffset, Endian.little);

      centralBuffer.add(centralHeader.buffer.asUint8List());
      centralBuffer.add(nameBytes);
    }

    final centralOffset = localBuffer.length;
    final centralBytes = centralBuffer.takeBytes();
    final eocd = ByteData(22);
    eocd.setUint32(0, 0x06054B50, Endian.little);
    eocd.setUint16(4, 0, Endian.little); // disk number
    eocd.setUint16(6, 0, Endian.little); // central dir start disk
    eocd.setUint16(8, sortedPaths.length, Endian.little);
    eocd.setUint16(10, sortedPaths.length, Endian.little);
    eocd.setUint32(12, centralBytes.length, Endian.little);
    eocd.setUint32(16, centralOffset, Endian.little);
    eocd.setUint16(20, 0, Endian.little); // comment length

    final archive = BytesBuilder(copy: false);
    archive.add(localBuffer.takeBytes());
    archive.add(centralBytes);
    archive.add(eocd.buffer.asUint8List());
    return archive.takeBytes();
  }

  /// Reads and validates entry paths from a PKZIP archive central directory.
  static List<String> listEntryPaths(Uint8List zipBytes) {
    if (zipBytes.length < 22) {
      throw const FormatException('Archive is too small to be a valid ZIP.');
    }
    final data = ByteData.sublistView(zipBytes);
    var eocdOffset = -1;
    final minOffset = zipBytes.length > 65557 ? zipBytes.length - 65557 : 0;
    for (var i = zipBytes.length - 22; i >= minOffset; i--) {
      if (data.getUint32(i, Endian.little) == 0x06054B50) {
        eocdOffset = i;
        break;
      }
    }
    if (eocdOffset < 0) {
      throw const FormatException('Missing ZIP end-of-central-directory.');
    }
    final totalEntries = data.getUint16(eocdOffset + 10, Endian.little);
    final centralOffset = data.getUint32(eocdOffset + 16, Endian.little);
    if (centralOffset + 46 > zipBytes.length && totalEntries > 0) {
      throw const FormatException('Invalid ZIP central directory offset.');
    }

    final paths = <String>[];
    var cursor = centralOffset;
    for (var i = 0; i < totalEntries; i++) {
      if (cursor + 46 > eocdOffset) {
        throw const FormatException('Truncated ZIP central directory.');
      }
      if (data.getUint32(cursor, Endian.little) != 0x02014B50) {
        throw const FormatException('Invalid ZIP central directory header.');
      }
      final nameLen = data.getUint16(cursor + 28, Endian.little);
      final extraLen = data.getUint16(cursor + 30, Endian.little);
      final commentLen = data.getUint16(cursor + 32, Endian.little);
      final nameStart = cursor + 46;
      final nextCursor = nameStart + nameLen + extraLen + commentLen;
      if (nextCursor > eocdOffset) {
        throw const FormatException('Truncated ZIP entry metadata.');
      }
      final rawName = utf8.decode(
        zipBytes.sublist(nameStart, nameStart + nameLen),
        allowMalformed: false,
      );
      final isDir = rawName.endsWith('/');
      final trimmed = isDir ? rawName.substring(0, rawName.length - 1) : rawName;
      if (trimmed.isNotEmpty) {
        validateEntryPath(trimmed);
        if (!isDir) {
          paths.add(trimmed);
        }
      }
      cursor = nextCursor;
    }
    return paths;
  }

  /// Extracts files (`relativePath -> bytes`) from a STORE (method 0) PKZIP archive.
  static Map<String, Uint8List> decodeStoredFiles(Uint8List zipBytes) {
    if (zipBytes.length < 22) {
      throw const FormatException('Archive is too small to be a valid ZIP.');
    }
    final data = ByteData.sublistView(zipBytes);
    var eocdOffset = -1;
    final minOffset = zipBytes.length > 65557 ? zipBytes.length - 65557 : 0;
    for (var i = zipBytes.length - 22; i >= minOffset; i--) {
      if (data.getUint32(i, Endian.little) == 0x06054B50) {
        eocdOffset = i;
        break;
      }
    }
    if (eocdOffset < 0) {
      throw const FormatException('Missing ZIP end-of-central-directory.');
    }
    final totalEntries = data.getUint16(eocdOffset + 10, Endian.little);
    final centralOffset = data.getUint32(eocdOffset + 16, Endian.little);
    if (centralOffset + 46 > zipBytes.length && totalEntries > 0) {
      throw const FormatException('Invalid ZIP central directory offset.');
    }

    final files = <String, Uint8List>{};
    var cursor = centralOffset;
    for (var i = 0; i < totalEntries; i++) {
      if (cursor + 46 > eocdOffset ||
          data.getUint32(cursor, Endian.little) != 0x02014B50) {
        throw const FormatException('Invalid ZIP central directory header.');
      }
      final method = data.getUint16(cursor + 10, Endian.little);
      final expectedCrc = data.getUint32(cursor + 16, Endian.little);
      final compressedSize = data.getUint32(cursor + 20, Endian.little);
      final nameLen = data.getUint16(cursor + 28, Endian.little);
      final extraLen = data.getUint16(cursor + 30, Endian.little);
      final commentLen = data.getUint16(cursor + 32, Endian.little);
      final localHeaderOffset = data.getUint32(cursor + 42, Endian.little);

      final nameStart = cursor + 46;
      final nextCursor = nameStart + nameLen + extraLen + commentLen;
      if (nextCursor > eocdOffset) {
        throw const FormatException('Truncated ZIP entry metadata.');
      }

      final rawName = utf8.decode(
        zipBytes.sublist(nameStart, nameStart + nameLen),
        allowMalformed: false,
      );
      final isDir = rawName.endsWith('/');
      final trimmed = isDir ? rawName.substring(0, rawName.length - 1) : rawName;
      if (trimmed.isNotEmpty) {
        final safePath = validateEntryPath(trimmed);
        if (!isDir) {
          if (method != 0) {
            throw const FormatException('Unsupported compressed ZIP entry.');
          }
          if (localHeaderOffset + 30 > centralOffset ||
              data.getUint32(localHeaderOffset, Endian.little) != 0x04034B50) {
            throw const FormatException('Invalid ZIP local file header.');
          }
          final localNameLen = data.getUint16(localHeaderOffset + 26, Endian.little);
          final localExtraLen = data.getUint16(localHeaderOffset + 28, Endian.little);
          final dataStart = localHeaderOffset + 30 + localNameLen + localExtraLen;
          final dataEnd = dataStart + compressedSize;
          if (dataEnd > centralOffset) {
            throw const FormatException('Truncated ZIP entry data.');
          }
          final bytes = Uint8List.fromList(zipBytes.sublist(dataStart, dataEnd));
          if (crc32(bytes) != expectedCrc) {
            throw const FormatException('ZIP entry CRC-32 mismatch.');
          }
          files[safePath] = bytes;
        }
      }
      cursor = nextCursor;
    }
    return files;
  }

  /// Extracts files (`relativePath -> bytes`) from a standard PKZIP archive,
  /// supporting both STORE (method 0) and DEFLATE (method 8) compression with
  /// Zip-Slip path validation and decompression size guards.
  static Map<String, Uint8List> decodeZipFiles(Uint8List zipBytes) {
    if (zipBytes.length < 22) {
      throw const FormatException('Archive is too small to be a valid ZIP.');
    }
    if (zipBytes[0] != 0x50 || zipBytes[1] != 0x4B) {
      throw const FormatException('Archive does not have a valid ZIP header.');
    }
    const maxFileBytes = 64 * 1024 * 1024;
    const maxTotalBytes = 128 * 1024 * 1024;

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (e) {
      throw FormatException('Invalid or corrupted ZIP archive: $e');
    }

    final files = <String, Uint8List>{};
    var totalBytes = 0;
    for (final entry in archive.files) {
      final rawName = entry.name;
      final isDir = !entry.isFile || rawName.endsWith('/');
      final trimmed = rawName.endsWith('/')
          ? rawName.substring(0, rawName.length - 1)
          : rawName;
      if (trimmed.isEmpty) continue;
      final safePath = validateEntryPath(trimmed);
      if (isDir) continue;
      final bytes = entry.content;
      if (bytes.length > maxFileBytes) {
        throw const FormatException('ZIP entry exceeds 64 MiB limit.');
      }
      totalBytes += bytes.length;
      if (totalBytes > maxTotalBytes) {
        throw const FormatException('Total extracted ZIP size exceeds 128 MiB limit.');
      }
      files[safePath] = bytes;
    }
    return files;
  }
}
