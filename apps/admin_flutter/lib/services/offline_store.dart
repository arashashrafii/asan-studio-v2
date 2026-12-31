import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'large_string_storage.dart';
import 'large_string_storage_stub.dart'
    if (dart.library.js_interop) 'large_string_storage_web.dart' as large;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/interfaces/studio_interfaces.dart';
import '../models/content_v2.dart';
import '../models/theme_config.dart';

class ActivityEvent {
  final String id;
  final String type; // 'save' | 'create' | 'delete' | 'backup' | 'restore' | 'publish'
  final String label;
  final int at; // epoch ms

  const ActivityEvent({
    required this.id,
    required this.type,
    required this.label,
    required this.at,
  });

  factory ActivityEvent.fromJson(Map<String, dynamic> json) => ActivityEvent(
        id: json['id'] as String? ?? newUuid(),
        type: json['type'] as String? ?? 'save',
        label: json['label'] as String? ?? '',
        at: (json['at'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'label': label,
        'at': at,
      };
}

class OfflineStore implements StudioLocalStorage, ThemeModeStorage {
  static const draftKey = 'studio-draft-v2';
  static const offlineContentKey = 'studio-offline-content-v2';
  static const pendingSyncKey = 'studio-pending-sync-v2';
  static const activityKey = 'studio-activity-v2';
  static const themeSelectionKey = 'studio-theme-selection-v1';
  static const themeModeKey = 'studio-theme-mode-v1';
  static const offlineMediaKey = 'studio-offline-media-v1';
  static const localeKey = 'studio-locale-v1';
  static const accountEmailKey = 'studio-google-email-v1';
  static const customThemesKey = 'studio-custom-themes-v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  late final MigratingLargeStringStore _large = MigratingLargeStringStore(
    large.createLargeStringBackend(),
    (key) async => (await _prefs).getString(key),
    (key) async { await (await _prefs).remove(key); },
  );

  Future<String?> _readLarge(String key) async {
    if (kIsWeb) return await _large.read(key);
    return (await _prefs).getString(key);
  }

  Future<void> _writeLarge(Map<String, String?> values) async {
    if (kIsWeb) {
      await _large.writeAll(values);
      return;
    }
    // Native stays on the existing SharedPreferences storage. For a grouped
    // import, preserve previous values on a reported native write failure.
    final prefs = await _prefs;
    final previous = {for (final key in values.keys) key: prefs.getString(key)};
    try {
      for (final entry in values.entries) {
        final ok = entry.value == null
            ? await prefs.remove(entry.key)
            : await prefs.setString(entry.key, entry.value!);
        if (!ok) throw StateError('Offline storage write failed.');
      }
    } catch (_) {
      for (final entry in previous.entries) {
        if (entry.value == null) { await prefs.remove(entry.key); }
        else { await prefs.setString(entry.key, entry.value!); }
      }
      rethrow;
    }
  }


  Future<String> readLocaleCode() async {
    final prefs = await _prefs;
    final code = prefs.getString(localeKey)?.trim().toLowerCase();
    if (code != null && code.isNotEmpty) return code;
    return 'en';
  }

  Future<void> writeLocaleCode(String code) async {
    final prefs = await _prefs;
    await prefs.setString(localeKey, code.trim().toLowerCase());
  }

  Future<String?> readAccountEmail() async {
    final prefs = await _prefs;
    final email = prefs.getString(accountEmailKey)?.trim();
    return (email == null || email.isEmpty) ? null : email;
  }

  Future<void> writeAccountEmail(String? email) async {
    final prefs = await _prefs;
    final clean = email?.trim() ?? '';
    if (clean.isEmpty) {
      await prefs.remove(accountEmailKey);
    } else {
      await prefs.setString(accountEmailKey, clean);
    }
  }

  Future<List<InstalledTheme>> readCustomThemes() async {
    final raw = await _readLarge(customThemesKey);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(InstalledTheme.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> writeCustomThemes(List<InstalledTheme> themes) async {
    await _writeLarge({customThemesKey: jsonEncode(themes.map((t) => t.toJson()).toList())});
  }

  @override
  Future<ContentV2?> readDraft() async {
    return parseContentDraft(await _readLarge(draftKey));
  }

  @override
  Future<void> writeDraft(ContentV2? content) async {
    await _writeLarge({draftKey: content == null ? null : jsonEncode(content.toJson())});
  }

  @override
  Future<ContentV2?> readOfflineContent() async {
    return parseContentDraft(await _readLarge(offlineContentKey));
  }

  @override
  Future<void> writeOfflineContent(ContentV2 content) async {
    await _writeLarge({offlineContentKey: jsonEncode(content.toJson())});
  }

  Future<void> clearOfflineContent() async {
    await _writeLarge({offlineContentKey: null, draftKey: null});
    try { await (await _prefs).remove(pendingSyncKey); } catch (_) {}
  }

  @override
  Future<bool> readPendingSync() async {
    final prefs = await _prefs;
    return prefs.getBool(pendingSyncKey) ?? false;
  }

  @override
  Future<void> writePendingSync(bool pending) async {
    final prefs = await _prefs;
    if (pending) {
      await prefs.setBool(pendingSyncKey, true);
    } else {
      await prefs.remove(pendingSyncKey);
    }
  }

  @override
  Future<List<ActivityEvent>> readActivities() async {
    final prefs = await _prefs;
    final raw = prefs.getString(activityKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      final cutoff =
          DateTime.now().millisecondsSinceEpoch - 30 * 24 * 60 * 60 * 1000;
      return list
          .whereType<Map<String, dynamic>>()
          .map(ActivityEvent.fromJson)
          .where((e) => e.at >= cutoff && e.label.isNotEmpty)
          .take(100)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<List<ActivityEvent>> recordActivity(
    String type,
    String label,
  ) async {
    final existing = await readActivities();
    final event = ActivityEvent(
      id: newUuid(),
      type: type,
      label: label,
      at: DateTime.now().millisecondsSinceEpoch,
    );
    final updated = [event, ...existing].take(100).toList();
    final prefs = await _prefs;
    await prefs.setString(
      activityKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
    return updated;
  }

  @override
  Future<InstalledTheme> readOfflineTheme() async {
    final raw = await _readLarge(themeSelectionKey);
    if (raw == null || raw.isEmpty) return bundledAsanStarterTheme;
    try {
      final map = jsonDecode(raw);
      if (map is Map<String, dynamic> &&
          map['id'] is String &&
          (map['id'] as String).trim().isNotEmpty) {
        final parsed = InstalledTheme.fromJson(map);
        if ((parsed.id == 'atelier' || parsed.id == 'corporate') &&
            (await readInstalledThemeBundle(parsed.id)) == null) {
          return bundledAsanStarterTheme;
        }
        return parsed;
      }
    } catch (_) {}
    return bundledAsanStarterTheme;
  }

  @override
  Future<void> writeOfflineTheme(InstalledTheme theme) async {
    await _writeLarge({themeSelectionKey: jsonEncode(theme.toJson())});
  }

  Future<String?> readThemeCatalog() async => (await _prefs).getString('theme-catalog-v1');

  Future<void> writeThemeCatalog(String json) async =>
      (await _prefs).setString('theme-catalog-v1', json);

  Future<String?> readInstalledThemeBundle(String id) =>
      _readLarge('theme-bundle-v1-$id');

  Future<void> writeInstalledThemeBundle(String id, String base64) =>
      _writeLarge({'theme-bundle-v1-$id': base64});

  Future<void> removeInstalledThemeBundle(String id) =>
      _writeLarge({'theme-bundle-v1-$id': null});

  Future<void> writeCustomThemeBundle(InstalledTheme theme, String base64) async {
    final themes = [theme, ...(await readCustomThemes()).where((t) => t.id != theme.id)];
    await _writeLarge({
      'theme-bundle-v1-${theme.id}': base64,
      customThemesKey: jsonEncode(themes.map((t) => t.toJson()).toList()),
    });
  }

  /// Browser sample replacement is a single committed storage transaction.
  Future<void> writeImportedSample(ContentV2 content, Map<String, String> media,
      InstalledTheme theme, {String? themeBundle}) async {
    final values = <String, String?>{
      offlineContentKey: jsonEncode(content.toJson()),
      draftKey: null,
      offlineMediaKey: jsonEncode(media),
      themeSelectionKey: jsonEncode(theme.toJson()),
    };
    if (themeBundle != null) {
      final themes = [theme, ...(await readCustomThemes()).where((t) => t.id != theme.id)];
      values['theme-bundle-v1-${theme.id}'] = themeBundle;
      values[customThemesKey] = jsonEncode(themes.map((t) => t.toJson()).toList());
    }
    await _writeLarge(values);
    // Legacy sync flag is not part of the content snapshot; after successful
    // commit, cleanup failure must not falsely report an interrupted import.
    try { await (await _prefs).remove(pendingSyncKey); } catch (_) {}
  }

  @override
  Future<String> readThemeMode() async {
    final prefs = await _prefs;
    final mode = prefs.getString(themeModeKey);
    if (mode != null &&
        (mode == 'light' || mode == 'dark' || mode == 'system')) {
      return mode;
    }
    return 'system';
  }

  @override
  Future<void> writeThemeMode(String mode) async {
    final prefs = await _prefs;
    await prefs.setString(themeModeKey, mode);
  }

  @override
  Future<Map<String, String>> readOfflineMediaMap() async {
    final raw = await _readLarge(offlineMediaKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      final result = <String, String>{};
      decoded.forEach((key, value) {
        if (value is String &&
            RegExp(r'^/media/[a-f0-9-]+\.(webp|png|jpe?g)$').hasMatch(key)) {
          result[key] = value;
        }
      });
      return result;
    } catch (_) {
      return {};
    }
  }

  @override
  Future<void> writeOfflineMediaMap(Map<String, String> map) async {
    await _writeLarge({offlineMediaKey: jsonEncode(map)});
  }

  static ContentV2? parseContentDraft(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['site'] is! Map<String, dynamic>) {
        return null;
      }
      if (decoded['pages'] is! List ||
          decoded['collections'] is! List ||
          decoded['items'] is! List) {
        return null;
      }
      return ContentV2.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }
}
