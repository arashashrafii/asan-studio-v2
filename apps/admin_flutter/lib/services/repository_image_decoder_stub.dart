import 'dart:typed_data';

const usesBrowserImageDecoder = false;

/// Null means the platform does not provide the browser decoder.
Future<bool?> decodeRepositoryImage(
  Uint8List bytes,
  String mime,
  int width,
  int height,
  int frames,
) async => null;
