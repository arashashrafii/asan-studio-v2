import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import '../models/theme_config.dart';

@JS('asanHugoBuild')
external JSPromise<JSArray<JSArray<JSAny>>> _build(
  JSString content,
  JSArray<JSArray<JSAny>> media,
  JSString themeId,
);

@JS('asanHugoThemes')
external JSPromise<JSString> _listThemes();

Future<Map<String, Uint8List>?> buildWithLocalHugo(
  String contentJson,
  Map<String, Uint8List> media, {
  String themeId = 'atelier',
}) async {
  try {
    final inputs = [
      for (final entry in media.entries)
        <JSAny>[entry.key.toJS, entry.value.toJS].toJS,
    ].toJS;
    final outputs = await _build(
      contentJson.toJS,
      inputs,
      themeId.toJS,
    ).toDart;
    return {
      for (final entry in outputs.toDart)
        (entry.toDart[0] as JSString).toDart:
            (entry.toDart[1] as JSUint8Array).toDart,
    };
  } catch (_) {
    return null;
  }
}

Future<List<InstalledTheme>> listLocalHugoThemes() async {
  try {
    final raw = (await _listThemes().toDart).toDart;
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(InstalledTheme.fromJson)
          .toList();
    }
  } catch (_) {}
  return const [];
}
