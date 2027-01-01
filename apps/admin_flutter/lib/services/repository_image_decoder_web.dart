import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const usesBrowserImageDecoder = true;

// ImageDecoder is a WebCodecs API not exposed by package:web 1.1.1.
// Keep the small typed binding local to this platform boundary.
@JS('ImageDecoder')
extension type _ImageDecoder._(JSObject _) implements JSObject {
  external factory _ImageDecoder(_ImageDecoderInit init);
  external static JSPromise<JSBoolean> isTypeSupported(String type);
  external _ImageTrackList get tracks;
  external JSPromise<_ImageDecodeResult> decode(_ImageDecodeOptions options);
  external void close();
}

@JS()
extension type _ImageDecoderInit._(JSObject _) implements JSObject {
  external factory _ImageDecoderInit({
    required JSAny data,
    required String type,
    bool preferAnimation,
  });
}

extension type _ImageTrackList._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> get ready;
  external _ImageTrack? get selectedTrack;
}

extension type _ImageTrack._(JSObject _) implements JSObject {
  external int get frameCount;
}

@JS()
extension type _ImageDecodeOptions._(JSObject _) implements JSObject {
  external factory _ImageDecodeOptions({
    int frameIndex,
    bool completeFramesOnly,
  });
}

extension type _ImageDecodeResult._(JSObject _) implements JSObject {
  external bool get complete;
  external _VideoFrame get image;
}

extension type _VideoFrame._(JSObject _) implements JSObject {
  external int get displayWidth;
  external int get displayHeight;
  external void close();
}

bool _matchesDimensions(
  int actualWidth,
  int actualHeight,
  int width,
  int height,
) =>
    (actualWidth == width && actualHeight == height) ||
    (actualWidth == height && actualHeight == width);

/// Full browser decode. Null only denotes unavailable browser API/format;
/// false means actual rejection/time-out. Callers may use bounded existing
/// full Dart fallback for an unavailable API, never for a failed decode.
Future<bool?> decodeRepositoryImage(
  Uint8List bytes,
  String mime,
  int width,
  int height,
  int frames,
) async {
  if (frames > 1) return _decodeAnimation(bytes, mime, width, height, frames);
  if (!globalContext.hasProperty('createImageBitmap'.toJS).toDart) return null;
  Future<web.ImageBitmap>? pending;
  try {
    final blob = web.Blob(
      <JSAny>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: mime),
    );
    pending = web.window.createImageBitmap(blob).toDart;
    final bitmap = await pending.timeout(const Duration(seconds: 15));
    try {
      return _matchesDimensions(bitmap.width, bitmap.height, width, height);
    } finally {
      bitmap.close();
    }
  } on TimeoutException {
    final late = pending;
    if (late != null)
      unawaited(
        late.then<void>((bitmap) {
          try {
            bitmap.close();
          } catch (_) {}
        }, onError: (Object _, StackTrace __) {}),
      );
    return false;
  } catch (_) {
    return false;
  }
}

Future<bool?> _decodeAnimation(
  Uint8List bytes,
  String mime,
  int width,
  int height,
  int frames,
) async {
  if (!globalContext.hasProperty('ImageDecoder'.toJS).toDart) return null;
  // One total per-image time budget, not a fresh 15 seconds for every frame.
  const totalBudget = Duration(seconds: 15);
  final clock = Stopwatch()..start();
  Duration remaining() {
    final left = totalBudget - clock.elapsed;
    if (left <= Duration.zero)
      throw TimeoutException('Image decode timed out.');
    return left;
  }

  _ImageDecoder? decoder;
  Future<_ImageDecodeResult>? pending;
  try {
    if (!(await _ImageDecoder.isTypeSupported(mime).toDart.timeout(remaining()))
        .toDart)
      return null;
    decoder = _ImageDecoder(
      _ImageDecoderInit(data: bytes.toJS, type: mime, preferAnimation: true),
    );
    await decoder.tracks.ready.toDart.timeout(remaining());
    final track = decoder.tracks.selectedTrack;
    if (track == null || track.frameCount != frames) return false;
    for (var i = 0; i < frames; i++) {
      pending = decoder
          .decode(_ImageDecodeOptions(frameIndex: i, completeFramesOnly: true))
          .toDart;
      final result = await pending.timeout(remaining());
      pending = null;
      final frame = result.image;
      try {
        if (!result.complete ||
            !_matchesDimensions(
              frame.displayWidth,
              frame.displayHeight,
              width,
              height,
            ))
          return false;
      } finally {
        frame.close();
      }
    }
    return true;
  } on TimeoutException {
    final late = pending;
    if (late != null)
      unawaited(
        late.then<void>((result) {
          try {
            result.image.close();
          } catch (_) {}
        }, onError: (Object _, StackTrace __) {}),
      );
    return false;
  } catch (_) {
    return false;
  } finally {
    try {
      decoder?.close();
    } catch (_) {}
  }
}
