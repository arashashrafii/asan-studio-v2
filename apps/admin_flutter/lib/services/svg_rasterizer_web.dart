import 'dart:js_interop';
import 'dart:typed_data';

@JS('asanRasterizeSvg')
external JSPromise<JSUint8Array> _asanRasterizeSvg(
  JSString svg,
  JSNumber width,
  JSNumber height,
);

Future<Uint8List?> rasterizeSvgToPng(
  String svg, {
  int width = 800,
  int height = 600,
}) async {
  try {
    final result = await _asanRasterizeSvg(
      svg.toJS,
      width.toJS,
      height.toJS,
    ).toDart;
    return result.toDart;
  } catch (_) {
    return null;
  }
}
