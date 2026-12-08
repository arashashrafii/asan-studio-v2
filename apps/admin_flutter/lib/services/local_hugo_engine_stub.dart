import 'dart:typed_data';

import '../models/theme_config.dart';

void registerLocalThemeBundle(String id, Uint8List bytes) {}

void unregisterLocalThemeBundle(String id) {}

bool hasRegisteredLocalThemeBundle(String id) => false;

Future<Map<String, Uint8List>?> buildWithLocalHugo(
  String contentJson,
  Map<String, Uint8List> media, {
  String themeId = 'asan-starter',
}) async =>
    null;

Future<List<InstalledTheme>> listLocalHugoThemes() async => const [];
