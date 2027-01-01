import 'large_string_storage.dart';

LargeStringBackend createLargeStringBackend() => throw UnsupportedError(
  'Large-string browser storage is only available on Web.',
);
