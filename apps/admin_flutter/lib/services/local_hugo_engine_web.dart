import 'dart:js_interop';
import 'dart:typed_data';

@JS('asanHugoBuild')
external JSPromise<JSArray<JSArray<JSAny>>> _build(
  JSString content,
  JSArray<JSArray<JSAny>> media,
);

Future<Map<String, Uint8List>?> buildWithLocalHugo(
  String contentJson,
  Map<String, Uint8List> media,
) async {
  try {
    final inputs = [
      for (final entry in media.entries)
        <JSAny>[entry.key.toJS, entry.value.toJS].toJS,
    ].toJS;
    final outputs = await _build(contentJson.toJS, inputs).toDart;
    return {
      for (final entry in outputs.toDart)
        (entry.toDart[0] as JSString).toDart:
            (entry.toDart[1] as JSUint8Array).toDart,
    };
  } catch (_) {
    return null;
  }
}
