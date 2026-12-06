import 'dart:typed_data';
import '../../models/content_v2.dart';
import '../../models/theme_config.dart';
import '../../services/api_client.dart';
import '../../services/offline_store.dart';

/// Segregated persistence interfaces (Interface Segregation Principle).
abstract interface class ServerConfigStorage {}

abstract interface class DraftStorage {
  Future<ContentV2?> readDraft();
  Future<void> writeDraft(ContentV2? content);
}

abstract interface class OfflineContentStorage {
  Future<ContentV2?> readOfflineContent();
  Future<void> writeOfflineContent(ContentV2 content);
}

abstract interface class SyncStateStorage {
  Future<bool> readPendingSync();
  Future<void> writePendingSync(bool pending);
}

abstract interface class ActivityLogStorage {
  Future<List<ActivityEvent>> readActivities();
  Future<List<ActivityEvent>> recordActivity(String type, String label);
}

abstract interface class ThemeSelectionStorage {
  Future<InstalledTheme> readOfflineTheme();
  Future<void> writeOfflineTheme(InstalledTheme theme);
}

abstract interface class ThemeModeStorage {
  Future<String> readThemeMode();
  Future<void> writeThemeMode(String mode);
}

abstract interface class OfflineMediaStorage {
  Future<Map<String, String>> readOfflineMediaMap();
  Future<void> writeOfflineMediaMap(Map<String, String> map);
}

/// Unified local storage port aggregating segregated storage interfaces.
abstract interface class StudioLocalStorage
    implements
        ServerConfigStorage,
        DraftStorage,
        OfflineContentStorage,
        SyncStateStorage,
        ActivityLogStorage,
        ThemeSelectionStorage,
        OfflineMediaStorage {}

/// Segregated theme gateway.
abstract interface class ThemeGateway {
  Future<ThemeStateInfo> getThemeState();
  Future<ThemeStateInfo> selectTheme(String themeId);
  Future<InstalledTheme> installTheme(InstalledTheme theme);
}

/// Segregated publishing gateway (Cloudflare OAuth / Token + Pages Direct Upload).
abstract interface class PublishingApiGateway {
  Future<CloudflareStatus> getCloudflareStatus();
  Future<List<CloudflareProject>> getCloudflareProjects();
  Future<CloudflareProject?> findCloudflareProject(String projectName);
  bool get cloudflareOAuthConfigured;
  Stream<String> get cloudflareIncomingCallbacks;
  Future<bool> hasPendingCloudflareAuth();
  Future<void> connectCloudflare();
  Future<void> connectCloudflareWithToken(String token);
  Future<void> completeCloudflareCallback(String callbackUrl);
  Future<void> cancelPendingCloudflareAuth();
  Future<void> disconnectCloudflare();
  Future<void> selectCloudflareAccount(String accountId);
  Future<void> selectCloudflareProject(String projectName);
  Future<CloudflareProject> createCloudflareProject(String projectName);
  void setCloudflareBuildFiles(Map<String, Uint8List> files);
  Future<CloudflarePublishResult> publishCloudflare(
    String environment, {
    void Function(String message)? onProgress,
  });
}

abstract interface class StudioApiGateway
    implements ThemeGateway, PublishingApiGateway {}
