import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../core/interfaces/studio_interfaces.dart';
import '../core/routing/studio_route.dart';
import '../models/content_v2.dart';
import '../models/theme_config.dart';
import '../services/api_client.dart';
import '../services/arvan_cloud_publisher.dart';
import '../services/content_mutations.dart';
import '../services/file_export_helper.dart';
import '../services/ftp_publisher.dart';
import '../services/github_pages_publisher.dart';
import '../services/local_hugo_engine.dart';
import '../services/offline_media_service.dart';
import '../services/offline_store.dart';
import '../services/personal_site_sample.dart';
import '../services/pure_dart_zip.dart';
import '../services/static_site_generator.dart';
import 'navigation_controller.dart';
import 'publishing_controller.dart';

export '../core/routing/studio_route.dart' show BreadcrumbItem;

/// Coordinates offline content state, navigation, embedded Hugo builds, and publishing (SOLID coordinator).
class StudioController extends ChangeNotifier {
  final StudioLocalStorage store;
  final ThemeModeStorage? themeModeStorage;
  final OfflineMediaService mediaService;
  final StudioApiGateway api;
  final NavigationController navigation;
  final PublishingController publishing;

  ContentV2? _content;
  ContentV2? _savedSnapshot;
  bool _dirty = false;
  bool _busy = false;
  bool _saving = false;
  bool _loading = true;
  bool _needsSetup = false;
  bool _previewAvailable = false;
  ContentV2? _buildContent;
  String? _buildThemeId;
  Map<String, Uint8List>? _buildFiles;
  List<InstalledTheme> _installedThemes = const [];
  InstalledTheme _selectedTheme = bundledAtelierTheme;
  bool _themesLoaded = false;
  bool _usingPureDartFallback = false;

  Map<String, Uint8List>? get previewFiles =>
      identical(_buildContent, _content) && _buildThemeId == _selectedTheme.id
          ? _buildFiles
          : null;
  List<InstalledTheme> get installedThemes => _installedThemes;
  bool get usingPureDartFallback => _usingPureDartFallback;
  InstalledTheme get selectedTheme => _selectedTheme;
  bool get themesLoaded => _themesLoaded;

  int _previewRevision = 0;
  ThemeMode _themeMode = ThemeMode.system;
  String? _message;
  bool _messageIsError = false;
  Map<String, String> _fieldErrors = {};
  MediaStats _mediaStats = const MediaStats(
    hostedMediaCount: 0,
    originalsCount: 0,
    totalMediaBytes: 0,
  );
  List<ActivityEvent> _activities = [];

  StudioController({
    required this.store,
    ThemeModeStorage? themeModeStorage,
    required this.mediaService,
    required this.api,
    NavigationController? navigation,
    PublishingController? publishing,
  }) : themeModeStorage =
           themeModeStorage ??
           (store is ThemeModeStorage ? store as ThemeModeStorage : null),
       navigation = navigation ?? NavigationController(),
       publishing = publishing ?? PublishingController(api: api);

  ContentV2? get content => _content;
  StudioRoute get parsedRoute => navigation.current;
  String get currentRoute => navigation.currentRoute;
  bool get canGoBack => navigation.canGoBack;
  bool get dirty => _dirty;
  bool get busy => _busy;
  bool get saving => _saving;
  bool get loading => _loading;
  bool get pendingSync => false;
  bool get serverAvailable => false;
  bool get needsSetup => _needsSetup;
  bool get previewAvailable => _previewAvailable;
  int get previewRevision => _previewRevision;
  ThemeMode get themeMode => _themeMode;
  String? get message => _message;
  bool get messageIsError => _messageIsError;
  Map<String, String> get fieldErrors => _fieldErrors;
  MediaStats get mediaStats => _mediaStats;
  List<PublishProviderInfo> get publishProviders => publishing.providers;
  String get selectedPublishProviderId => publishing.selectedProviderId;
  CloudflareStatus? get cloudflareStatus => publishing.cloudflareStatus;
  GitHubPagesStatus? get gitHubStatus => publishing.gitHubStatus;
  ArvanCloudStatus? get arvanStatus => publishing.arvanStatus;
  FtpStatus? get ftpStatus => publishing.ftpStatus;
  bool get isGitHubConnected => publishing.isGitHubConnected;
  bool get isArvanConnected => publishing.isArvanConnected;
  bool get isFtpConfigured => publishing.isFtpConfigured;
  bool get cloudflareOAuthConfigured => api.cloudflareOAuthConfigured;
  List<CloudflareProject> get cloudflareProjects =>
      publishing.cloudflareProjects;
  CloudflarePublishResult? get lastPublishResult =>
      publishing.lastPublishResult;
  String? get publishedUrl => publishing.publishedUrl;
  String? publishedUrlForProvider(String providerId) =>
      publishing.publishedUrlFor(providerId);
  Stream<String> get cloudflareIncomingCallbacks =>
      publishing.cloudflareIncomingCallbacks;
  String? get localBuildDir => publishing.localBuildDir;
  String? get publishProgressMessage => publishing.progressMessage;
  String? get publishError => publishing.lastError;
  String? get publishRetryAction => publishing.lastFailedAction;
  bool get hasPendingCloudflareAuth => publishing.hasPendingCloudflareAuth;
  String get derivedCloudflareProjectName =>
      _content == null ? '' : _cloudflareProjectName(_content!.site.name);
  bool get canPublishCloudflare => publishing.canPublish(
    previewAvailable: _previewAvailable,
    busy: _busy,
    dirty: _dirty,
  );
  bool get canPublishCloudflareProduction =>
      !_busy &&
      !_saving &&
      _content != null &&
      publishing.isCloudflareConnected &&
      publishing.hasSelectedAccount;
  bool get canPublishGitHub =>
      !_busy &&
      !_saving &&
      _content != null &&
      publishing.isGitHubConnected;
  bool get canPublishArvan =>
      !_busy &&
      !_saving &&
      _content != null &&
      publishing.isArvanConnected;
  bool get canPublishFtp =>
      !_busy &&
      !_saving &&
      _content != null &&
      publishing.isFtpConfigured;
  List<ActivityEvent> get activities => _activities;
  ThemeGateway get themeGateway => api;
  ThemeSelectionStorage get themeStorage => store;

  Future<void> init() async {
    _loading = true;
    notifyListeners();

    await mediaService.hydrate();
    final savedTheme = await themeModeStorage?.readThemeMode();
    if (savedTheme == 'light') {
      _themeMode = ThemeMode.light;
    } else if (savedTheme == 'dark') {
      _themeMode = ThemeMode.dark;
    } else {
      _themeMode = ThemeMode.system;
    }
    _selectedTheme = await store.readOfflineTheme();
    if (kIsWeb) {
      unawaited(loadThemes(refreshRemote: false));
    } else {
      await loadThemes(refreshRemote: false);
    }
    _activities = await store.readActivities();
    try {
      final legacyPendingSync = await store.readPendingSync();
      var saved = await store.readOfflineContent();
      var draft = await store.readDraft();
      if (legacyPendingSync) {
        // Older versions stored the same content as both a draft and pending sync.
        if (draft != null &&
            saved != null &&
            jsonEncode(draft.toJson()) == jsonEncode(saved.toJson())) {
          await store.writeDraft(null);
          draft = null;
        }
        await store.writePendingSync(false);
      }
      _savedSnapshot = saved;
      _content = draft ?? saved;
      _dirty = draft != null;
      _needsSetup = _content == null;
      await refreshMediaStats();
    } catch (_) {
      final cached =
          await store.readDraft() ?? await store.readOfflineContent();
      if (cached != null) {
        _content = cached;
        _dirty = await store.readDraft() != null;
        _needsSetup = false;
      } else {
        _needsSetup = true;
      }
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<List<InstalledTheme>> loadThemes({bool refreshRemote = true}) async {
    try {
      final state = api is StudioApiClient
          ? await (api as StudioApiClient)
              .getThemeState(refreshRemote: refreshRemote)
          : await api.getThemeState();
      final saved = await store.readOfflineTheme();
      final themes = state.installedThemes.isNotEmpty
          ? state.installedThemes
          : [saved];
      final matched = themes
          .where((t) => t.id == saved.id && t.status == 'installed')
          .firstOrNull;
      _installedThemes = themes;
      _selectedTheme = matched ?? state.selectedTheme;
    } catch (_) {
      final saved = await store.readOfflineTheme();
      if (_installedThemes.isEmpty) {
        _installedThemes = [saved];
      }
      _selectedTheme = saved;
    } finally {
      _themesLoaded = true;
      notifyListeners();
    }
    return _installedThemes;
  }

  Future<ThemeStateInfo> selectTheme(String themeId) async {
    final normalized = themeId.trim();
    late final ThemeStateInfo result;
    try {
      result = await api.selectTheme(normalized);
    } on ApiException {
      rethrow;
    } catch (_) {
      final match = _installedThemes
          .where((t) => t.id == normalized && t.status == 'installed')
          .firstOrNull;
      if (match == null) rethrow;
      result = ThemeStateInfo(
        selectedTheme: match,
        installedThemes: _installedThemes,
      );
    }
    final nextTheme = result.selectedTheme;
    Map<String, Uint8List>? nextFiles;
    if (_content != null) {
      final previousTheme = _selectedTheme;
      final previousBuildContent = _buildContent;
      final previousBuildThemeId = _buildThemeId;
      final previousBuildFiles = _buildFiles;
      _selectedTheme = nextTheme;
      _buildContent = null;
      _buildThemeId = null;
      _buildFiles = null;
      try {
        nextFiles = await _buildStaticSiteFiles(_content!);
      } catch (_) {
        _selectedTheme = previousTheme;
        _buildContent = previousBuildContent;
        _buildThemeId = previousBuildThemeId;
        _buildFiles = previousBuildFiles;
        rethrow;
      }
    }
    _installedThemes = result.installedThemes;
    _selectedTheme = nextTheme;
    _buildContent = _content;
    _buildThemeId = nextTheme.id;
    _buildFiles = nextFiles;
    _previewAvailable = nextFiles != null;
    _previewRevision++;
    await store.writeOfflineTheme(_selectedTheme);
    if (nextFiles != null) {
      publishing.setCloudflareBuildFiles(nextFiles);
      await _record('theme', 'تغییر قالب سایت به ${_selectedTheme.name}');
    }
    notifyListeners();
    return ThemeStateInfo(
      selectedTheme: _selectedTheme,
      installedThemes: _installedThemes,
      warnings: result.warnings,
      configAvailable: result.configAvailable,
    );
  }

  Future<void> refreshMediaStats() async {
    final offlineStats = mediaService.getStats();
    _mediaStats = MediaStats(
      hostedMediaCount: offlineStats.count,
      originalsCount: offlineStats.count,
      totalMediaBytes: offlineStats.totalBytes,
    );
    notifyListeners();
  }

  void clearMessage() {
    _message = null;
    _messageIsError = false;
    notifyListeners();
  }

  void showMessage(String text, {bool isError = false}) {
    _message = text;
    _messageIsError = isError;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await themeModeStorage?.writeThemeMode(switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
  }

  Future<void> toggleThemeMode(Brightness platformBrightness) async {
    final effectiveDark =
        _themeMode == ThemeMode.dark ||
        (_themeMode == ThemeMode.system &&
            platformBrightness == Brightness.dark);
    await setThemeMode(effectiveDark ? ThemeMode.light : ThemeMode.dark);
  }

  void goTo(String route) {
    if (navigation.goTo(route)) {
      _fieldErrors = {};
      notifyListeners();
    }
  }

  void goBack() {
    if (navigation.goBack()) {
      _fieldErrors = {};
      notifyListeners();
    }
  }

  String resolveMediaUrl(String src) => mediaService.resolveSrc(src);

  void _updateContent(ContentV2 next, {bool markDirty = true}) {
    _content = next;
    if (markDirty) {
      _dirty = true;
      _previewAvailable = false;
      publishing.setCloudflareBuildFiles({});
      store.writeDraft(next);
    }
    _fieldErrors = {};
    notifyListeners();
  }

  Future<void> _record(String type, String label) async {
    _activities = await store.recordActivity(type, label);
    notifyListeners();
  }

  Future<void> _runBusy(
    Future<void> Function() action, {
    bool showError = true,
    bool clearPreviousMessage = false,
  }) async {
    if (_busy) return;
    _busy = true;
    if (clearPreviousMessage) {
      _message = null;
      _messageIsError = false;
    }
    notifyListeners();
    try {
      await action();
    } catch (e) {
      if (showError) showMessage(e.toString(), isError: true);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> initializeSite(
    String mode, {
    String? siteName,
    String? themeId,
  }) async {
    await _runBusy(() async {
      final emptySite = ContentV2.empty();
      final name = siteName?.trim();
      final created = mode == 'sample'
          ? await createPersonalSiteSample()
          : emptySite.copyWith(
              site: emptySite.site.copyWith(
                name: name == null || name.isEmpty ? emptySite.site.name : name,
              ),
            );
      if (themeId != null && themeId.trim().isNotEmpty) {
        final targetId = themeId.trim();
        final matched = _installedThemes
            .where((t) => t.id == targetId)
            .firstOrNull;
        if (matched != null) {
          _selectedTheme = matched;
        } else {
          try {
            final res = await api.selectTheme(targetId);
            _installedThemes = res.installedThemes;
            _selectedTheme = res.selectedTheme;
          } catch (_) {}
        }
        await store.writeOfflineTheme(_selectedTheme);
      }
      await store.writeOfflineContent(created);
      await store.writeDraft(null);
      await store.writePendingSync(false);
      _content = created;
      _savedSnapshot = created;
      _buildContent = null;
      _buildThemeId = null;
      _buildFiles = null;
      _previewAvailable = false;
      publishing.setCloudflareBuildFiles({});
      _needsSetup = false;
      _dirty = false;
      _previewRevision++;
      await _record('create', 'راه‌اندازی اولیه سایت');
      showMessage('سایت به‌صورت آفلاین ساخته شد.');
    });
  }

  Future<bool> saveContent({String activityLabel = 'ذخیره تغییرات'}) async {
    final current = _content;
    if (current == null || _saving) return false;

    final issues = validateContentV2(current);
    if (issues.isNotEmpty) {
      _fieldErrors = {for (final issue in issues) issue.path: issue.message};
      showMessage(issues.first.message, isError: true);
      notifyListeners();
      return false;
    }

    _saving = true;
    notifyListeners();
    try {
      await store.writeOfflineContent(current);
      _savedSnapshot = current;
      await store.writePendingSync(false);
      if (identical(_content, current)) {
        await store.writeDraft(null);
        _dirty = !identical(_content, current);
      }
      _previewRevision++;
      await _record('save', activityLabel);
      showMessage('تغییرات روی دستگاه ذخیره شد.');
      return true;
    } catch (e) {
      showMessage(
        'ذخیره روی دستگاه انجام نشد (${e.toString()}).',
        isError: true,
      );
      return false;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  void discardChanges() {
    if (_savedSnapshot != null) {
      _content = _savedSnapshot;
      _dirty = false;
      store.writeDraft(null);
      _fieldErrors = {};
      showMessage('تغییرات ذخیره‌نشده بازگردانده شد.');
      notifyListeners();
    }
  }

  void updateSiteConfig(SiteConfig site) {
    if (_content == null) return;
    _updateContent(_content!.copyWith(site: site));
  }

  // ---- Pages ----
  PageV2? findPage(String id) =>
      _content?.pages.where((p) => p.id == id).firstOrNull;

  PageV2 createPage({required String title, String? slug}) {
    final result = ContentMutations.createPage(
      _content!,
      title: title,
      slug: slug,
    );
    _updateContent(result.content);
    _record('create', 'ساخت صفحه «${result.page.title}»');
    return result.page;
  }

  void updatePage(PageV2 updated) {
    final current = _content;
    if (current == null) return;
    _updateContent(ContentMutations.updatePage(current, updated));
  }

  void deletePage(String pageId) {
    final current = _content;
    if (current == null) return;
    final result = ContentMutations.deletePage(current, pageId);
    _updateContent(result.content);
    if (result.removed != null) {
      _record('delete', 'حذف صفحه «${result.removed!.title}»');
    }
    if (currentRoute == 'page:$pageId') goTo('pages');
  }

  // ---- Collections ----
  CollectionV2? findCollection(String id) =>
      _content?.collections.where((c) => c.id == id).firstOrNull;

  CollectionV2 createCollection({
    required String name,
    required String slug,
    required String kind,
    required String layout,
    required String loading,
  }) {
    final result = ContentMutations.createCollection(
      _content!,
      name: name,
      slug: slug,
      kind: kind,
      layout: layout,
      loading: loading,
    );
    _updateContent(result.content);
    _record('create', 'ساخت مجموعه «${result.collection.name}»');
    return result.collection;
  }

  void updateCollection(CollectionV2 updated) {
    final current = _content;
    if (current == null) return;
    _updateContent(ContentMutations.updateCollection(current, updated));
  }

  String? deleteCollection(String collectionId) {
    final current = _content;
    if (current == null) return 'محتوا بارگذاری نشده است.';
    final result = ContentMutations.deleteCollection(current, collectionId);
    if (result.error != null) return result.error;
    _updateContent(result.content!);
    if (result.removed != null) {
      _record('delete', 'حذف مجموعه «${result.removed!.name}»');
    }
    goTo('collections');
    return null;
  }

  // ---- Collection Tags & Custom Fields ----
  void addTagToCollection(String collectionId, String fieldId, String tagName) {
    final current = _content;
    if (current == null) return;
    _updateContent(
      ContentMutations.addTagToCollection(
        current,
        collectionId,
        fieldId,
        tagName,
      ),
    );
  }

  String? deleteTagFromCollection(
    String collectionId,
    String fieldId,
    String categoryId,
  ) {
    final current = _content;
    if (current == null) return 'محتوا بارگذاری نشده است.';
    final result = ContentMutations.deleteTagFromCollection(
      current,
      collectionId,
      fieldId,
      categoryId,
    );
    if (result.error != null) return result.error;
    _updateContent(result.content!);
    return null;
  }

  void addFieldToCollection(String collectionId, CollectionFieldV2 field) {
    final current = _content;
    if (current == null) return;
    _updateContent(
      ContentMutations.addFieldToCollection(current, collectionId, field),
    );
  }

  void removeFieldFromCollection(String collectionId, String fieldId) {
    final current = _content;
    if (current == null) return;
    _updateContent(
      ContentMutations.removeFieldFromCollection(
        current,
        collectionId,
        fieldId,
      ),
    );
  }

  // ---- Collection Items ----
  CollectionItemV2? findItem(String id) =>
      _content?.items.where((i) => i.id == id).firstOrNull;

  CollectionItemV2 createItem(String collectionId, {String? title}) {
    final result = ContentMutations.createItem(
      _content!,
      collectionId,
      title: title,
    );
    _updateContent(result.content);
    _record('create', 'افزودن مورد به «${result.collection.name}»');
    return result.item;
  }

  void updateItem(CollectionItemV2 updated) {
    final current = _content;
    if (current == null) return;
    _updateContent(ContentMutations.updateItem(current, updated));
  }

  void deleteItem(String itemId) {
    final current = _content;
    if (current == null) return;
    final result = ContentMutations.deleteItem(current, itemId);
    _updateContent(result.content);
    final removed = result.removed;
    if (removed != null) {
      _record('delete', 'حذف مورد «${removed.title ?? removed.slug}»');
    }
    if (currentRoute == 'item:$itemId' && removed != null) {
      goTo('collection:${removed.collectionId}');
    }
  }

  // ---- Media upload ----
  Future<MediaRef> uploadImage(Uint8List rawBytes, {String alt = ''}) async {
    final offlineSaved = await mediaService.saveOfflineMedia(rawBytes);
    await refreshMediaStats();
    return MediaRef(src: offlineSaved.src, alt: alt);
  }

  // ---- Backup & Restore ----
  Future<void> downloadBackup() async {
    if (_content == null) return;
    await _runBusy(() async {
      final dateStr = DateTime.now().toIso8601String().substring(0, 10);
      final bundle = {
        'version': 2,
        'exportedAt': DateTime.now().toIso8601String(),
        'content': _content!.toJson(),
        'offlineMedia': mediaService.exportMediaMap(),
      };
      await FileExportHelper.saveOrShareString(
        content: const JsonEncoder.withIndent('  ').convert(bundle),
        fileName: 'studio-offline-backup-$dateStr.json',
        mimeType: 'application/json',
      );
      await _record('backup', 'دانلود نسخهٔ پشتیبان');
      showMessage('فایل پشتیبان با موفقیت آماده شد.');
    });
  }

  Future<void> restoreBackup(Uint8List bytes, String filename) async {
    await _runBusy(() async {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) {
        throw Exception('فرمت فایل پشتیبان معتبر نیست.');
      }
      final rawContent = decoded['content'] is Map<String, dynamic>
          ? decoded['content'] as Map<String, dynamic>
          : decoded;
      final restored = ContentV2.fromJson(rawContent);
      if (decoded['offlineMedia'] is Map<String, dynamic>) {
        await mediaService.importMediaMap(
          decoded['offlineMedia'] as Map<String, dynamic>,
        );
      }
      _content = restored;
      _dirty = false;
      _previewRevision++;
      await store.writePendingSync(false);
      await store.writeOfflineContent(restored);
      await store.writeDraft(null);
      _savedSnapshot = restored;
      await refreshMediaStats();
      await _record('restore', 'بازیابی نسخهٔ پشتیبان');
      showMessage('نسخهٔ پشتیبان با موفقیت بازیابی شد.');
    });
  }

  // ---- Hugo Build & Cloudflare Publish (delegated to PublishingController) ----
  void selectPublishProvider(String providerId) {
    if (publishing.selectProvider(providerId)) {
      notifyListeners();
    }
  }

  void clearPublishError() {
    publishing.clearError();
    if (_messageIsError) {
      clearMessage();
    } else {
      notifyListeners();
    }
  }

  Future<void> loadPublishStates() async {
    try {
      await publishing.loadAllHostStates();
    } catch (_) {
      // The Publish screen displays retryable errors from publishing.
    } finally {
      notifyListeners();
    }
  }

  Future<void> loadCloudflareState() async {
    try {
      await publishing.loadCloudflareState();
    } catch (_) {
      // The Publish screen displays the retryable error from publishing.
    } finally {
      notifyListeners();
    }
  }

  Future<Map<String, Uint8List>> _resolveStaticSiteMedia(ContentV2 data) async {
    final referenced = StaticSiteGenerator.collectReferencedMedia(data);
    final mediaBytes = <String, Uint8List>{};
    for (final src in referenced) {
      var bytes = mediaService.bytesForSrc(src);
      bytes ??= await mediaService.bundledBytesForSrc(src);
      if (bytes != null && bytes.isNotEmpty) {
        mediaBytes[src] = bytes;
      }
    }
    return mediaBytes;
  }

  Future<Map<String, Uint8List>> _buildStaticSiteFiles(
    ContentV2 content,
  ) async {
    final theme = _selectedTheme;
    if (identical(_buildContent, content) && _buildThemeId == theme.id) {
      final files = _buildFiles;
      if (files != null) return files;
    }
    final media = await _resolveStaticSiteMedia(content);
    final hugoFiles = await buildWithLocalHugo(
          jsonEncode(content.toJson()),
          media,
          themeId: theme.id,
        );
    _usingPureDartFallback = hugoFiles == null;
    final files = hugoFiles ??
        StaticSiteGenerator.generate(
          content,
          mediaBytes: media,
          tokens: StaticSiteDesignTokens.fromTheme(theme),
        );
    if (identical(_content, content) && _selectedTheme.id == theme.id) {
      _buildContent = content;
      _buildThemeId = theme.id;
      _buildFiles = files;
    }
    return files;
  }

  /// Builds the static website and assets on this device and returns ZIP bytes.
  Future<Uint8List> buildStaticSiteZipBytes() async {
    final current = _content;
    if (current == null) {
      throw StateError('محتوای سایت بارگذاری نشده است.');
    }
    final siteFiles = await _buildStaticSiteFiles(current);
    publishing.setCloudflareBuildFiles(siteFiles);
    return PureDartZip.encode(siteFiles);
  }

  Future<void> buildLocalSite() async {
    if (_busy || _content == null) return;
    await _runBusy(() async {
      _buildFiles = null;
      _buildContent = null;
      _buildThemeId = null;
      final files = await _buildStaticSiteFiles(_content!);
      publishing.setCloudflareBuildFiles(files);
      _previewAvailable = true;
      _previewRevision++;
      await _record('publish', 'ساخت خروجی استاتیک روی دستگاه');
      showMessage('خروجی استاتیک سایت آماده شد (${files.length} فایل).');
    });
  }

  Future<void> downloadStaticZip() async {
    if (_busy || _content == null) return;
    if (!kIsWeb && _dirty) {
      final ok = await saveContent(activityLabel: 'ذخیره پیش از خروجی ZIP');
      if (!ok) return;
    } else {
      final issues = validateContentV2(_content!);
      if (issues.isNotEmpty) {
        _fieldErrors = {for (final issue in issues) issue.path: issue.message};
        showMessage(issues.first.message, isError: true);
        notifyListeners();
        return;
      }
    }
    await _runBusy(() async {
      final bytes = await buildStaticSiteZipBytes();
      _previewAvailable = true;
      final dateStr = DateTime.now().toIso8601String().substring(0, 10);
      await FileExportHelper.saveOrShareBytes(
        bytes: bytes,
        fileName: 'asan-studio-site-$dateStr.zip',
        mimeType: 'application/zip',
      );
      await _record('export', 'دانلود بستهٔ ZIP خروجی سایت');
      showMessage('بستهٔ ZIP خروجی استاتیک سایت با موفقیت آماده شد.');
    });
  }

  Future<void> connectCloudflare() async {
    await _runBusy(
      publishing.connectCloudflare,
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> connectCloudflareWithToken(String token) async {
    await _runBusy(
      () async {
        await publishing.connectCloudflareWithToken(token);
        showMessage('اتصال حساب Cloudflare با توکن API برقرار شد.');
      },
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> completeCloudflareCallback(String callbackUrl) async {
    await _runBusy(
      () async {
        await publishing.completeCloudflareCallback(callbackUrl);
        showMessage('اتصال حساب Cloudflare با موفقیت برقرار شد.');
      },
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> cancelPendingCloudflareAuth() async {
    await _runBusy(
      publishing.cancelPendingCloudflareAuth,
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> disconnectCloudflare() async {
    await _runBusy(() async {
      await publishing.disconnectCloudflare();
      showMessage('اتصال حساب Cloudflare قطع شد.');
    });
  }

  Future<void> selectCloudflareAccount(String accountId) async {
    await _runBusy(() => publishing.selectCloudflareAccount(accountId));
  }

  Future<void> selectCloudflareProject(String projectName) async {
    await _runBusy(() => publishing.selectCloudflareProject(projectName));
  }

  Future<void> createCloudflareProject(String projectName) async {
    await _runBusy(() async {
      await publishing.createCloudflareProject(projectName);
      showMessage(
        'پروژه «$projectName» در Cloudflare Pages ساخته و انتخاب شد.',
      );
    });
  }

  Future<Map<String, Uint8List>> _prepareStaticFilesForPublish() async {
    final current = _content!;
    final issues = validateContentV2(current);
    if (issues.isNotEmpty) throw ApiException(issues.first.message);

    final files = await _buildStaticSiteFiles(current);
    _previewAvailable = true;
    publishing.setCloudflareBuildFiles(files);
    return files;
  }

  Future<void> publishCloudflare(
    String environment, {
    String? projectName,
  }) async {
    if (_busy || _saving || _content == null) return;
    if (_dirty) {
      final ok = await saveContent(activityLabel: 'ذخیره پیش از انتشار');
      if (!ok) return;
    }
    await _runBusy(() async {
      if (environment == 'production') {
        final current = _content!;
        await _prepareStaticFilesForPublish();
        final targetProject = (projectName != null && projectName.trim().isNotEmpty)
            ? PublishingController.normalizeCloudflareProjectName(
                projectName,
                fallbackSeed: current.site.name,
              )
            : _cloudflareProjectName(current.site.name);
        await publishing.useCloudflareProject(targetProject);
      }
      final result = await publishing.publishCloudflare(
        environment,
        onProgress: notifyListeners,
      );
      await _record(
        'publish',
        environment == 'production'
            ? 'انتشار عمومی در Cloudflare'
            : 'انتشار پیش‌نمایش در Cloudflare',
      );
      showMessage(
        result.message ??
            (result.verified
                ? 'سایت با موفقیت منتشر و تأیید شد.'
                : 'سایت بارگذاری شد.'),
      );
    });
  }

  Future<void> connectGitHub({
    required String token,
    String? repoName,
    String? branch,
  }) async {
    await _runBusy(
      () async {
        await publishing.connectGitHub(
          token: token,
          repoName: repoName,
          branch: branch,
        );
        showMessage('اتصال به حساب GitHub با موفقیت برقرار شد.');
      },
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> disconnectGitHub() async {
    await _runBusy(() async {
      await publishing.disconnectGitHub();
      showMessage('اتصال حساب GitHub قطع شد.');
    });
  }

  Future<void> publishGitHub({
    String? repoName,
    String branch = 'gh-pages',
  }) async {
    if (_busy || _saving || _content == null) return;
    if (_dirty) {
      final ok = await saveContent(activityLabel: 'ذخیره پیش از انتشار');
      if (!ok) return;
    }
    await _runBusy(() async {
      final files = await _prepareStaticFilesForPublish();
      final result = await publishing.publishGitHub(
        files: files,
        derivedRepoSlug: _cloudflareProjectName(_content!.site.name),
        repoNameOverride: repoName,
        branch: branch,
        onProgress: notifyListeners,
      );
      await _record('publish', 'انتشار افزایشی در GitHub Pages');
      showMessage(result.message ?? 'سایت با موفقیت در GitHub Pages منتشر شد.');
    });
  }

  Future<void> connectArvan({
    required String accessKey,
    required String secretKey,
    String? bucketName,
    String? region,
    String? endpoint,
  }) async {
    await _runBusy(
      () async {
        await publishing.connectArvan(
          accessKey: accessKey,
          secretKey: secretKey,
          bucketName: bucketName,
          region: region,
          endpoint: endpoint,
        );
        showMessage('اتصال به فضای ابری آروان با موفقیت تأیید شد.');
      },
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> disconnectArvan() async {
    await _runBusy(() async {
      await publishing.disconnectArvan();
      showMessage('اتصال به ابر آروان قطع شد.');
    });
  }

  Future<void> publishArvan({
    String? bucketName,
    String? region,
    String? endpoint,
  }) async {
    if (_busy || _saving || _content == null) return;
    if (_dirty) {
      final ok = await saveContent(activityLabel: 'ذخیره پیش از انتشار');
      if (!ok) return;
    }
    await _runBusy(() async {
      final files = await _prepareStaticFilesForPublish();
      final result = await publishing.publishArvan(
        files: files,
        derivedBucketSlug: _cloudflareProjectName(_content!.site.name),
        bucketNameOverride: bucketName,
        regionOverride: region,
        endpointOverride: endpoint,
        onProgress: notifyListeners,
      );
      await _record('publish', 'انتشار افزایشی در ابر آروان');
      showMessage(result.message ?? 'سایت با موفقیت در ابر آروان منتشر شد.');
    });
  }

  Future<void> connectFtp(FtpCredentials creds) async {
    await _runBusy(
      () async {
        await publishing.connectFtp(creds);
        showMessage('اتصال FTP با موفقیت بررسی و ذخیره شد.');
      },
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> disconnectFtp() async {
    await _runBusy(() async {
      await publishing.disconnectFtp();
      showMessage('اطلاعات اتصال FTP پاک شد.');
    });
  }

  Future<void> publishFtp({FtpCredentials? overrideCredentials}) async {
    if (_busy || _saving || _content == null) return;
    if (_dirty) {
      final ok = await saveContent(activityLabel: 'ذخیره پیش از انتشار');
      if (!ok) return;
    }
    await _runBusy(() async {
      final files = await _prepareStaticFilesForPublish();
      final result = await publishing.publishFtp(
        files: files,
        overrideCredentials: overrideCredentials,
        onProgress: notifyListeners,
      );
      await _record('publish', 'انتشار افزایشی روی سرور FTP');
      showMessage(result.message ?? 'سایت با موفقیت روی سرور FTP منتشر شد.');
    });
  }

  static String _cloudflareProjectName(String siteName) {
    var name = siteName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    if (name.length > 63) name = name.substring(0, 63);
    name = name.replaceAll(RegExp(r'^-+|-+$'), '');
    if (name.isNotEmpty) return name;
    final suffix = sha256
        .convert(utf8.encode(siteName))
        .toString()
        .substring(0, 10);
    return 'site-$suffix';
  }

  List<BreadcrumbItem> breadcrumbs() => navigation.breadcrumbs(_content);
}
