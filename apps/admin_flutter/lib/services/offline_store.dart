import 'dart:convert';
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

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<ContentV2?> readDraft() async {
    final prefs = await _prefs;
    return parseContentDraft(prefs.getString(draftKey));
  }

  @override
  Future<void> writeDraft(ContentV2? content) async {
    final prefs = await _prefs;
    if (content == null) {
      await prefs.remove(draftKey);
    } else {
      await prefs.setString(draftKey, jsonEncode(content.toJson()));
    }
  }

  @override
  Future<ContentV2?> readOfflineContent() async {
    final prefs = await _prefs;
    return parseContentDraft(prefs.getString(offlineContentKey));
  }

  @override
  Future<void> writeOfflineContent(ContentV2 content) async {
    final prefs = await _prefs;
    await prefs.setString(offlineContentKey, jsonEncode(content.toJson()));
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
    final prefs = await _prefs;
    final raw = prefs.getString(themeSelectionKey);
    if (raw == null || raw.isEmpty) return bundledAtelierTheme;
    try {
      final map = jsonDecode(raw);
      if (map is Map<String, dynamic> &&
          map['id'] is String &&
          (map['id'] as String).trim().isNotEmpty) {
        return InstalledTheme.fromJson(map);
      }
    } catch (_) {}
    return bundledAtelierTheme;
  }

  @override
  Future<void> writeOfflineTheme(InstalledTheme theme) async {
    final prefs = await _prefs;
    await prefs.setString(themeSelectionKey, jsonEncode(theme.toJson()));
  }

  Future<String?> readThemeCatalog() async => (await _prefs).getString('theme-catalog-v1');

  Future<void> writeThemeCatalog(String json) async =>
      (await _prefs).setString('theme-catalog-v1', json);

  Future<String?> readInstalledThemeBundle(String id) async =>
      (await _prefs).getString('theme-bundle-v1-$id');

  Future<void> writeInstalledThemeBundle(String id, String base64) async =>
      (await _prefs).setString('theme-bundle-v1-$id', base64);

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
    final prefs = await _prefs;
    final raw = prefs.getString(offlineMediaKey);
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
    final prefs = await _prefs;
    await prefs.setString(offlineMediaKey, jsonEncode(map));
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
