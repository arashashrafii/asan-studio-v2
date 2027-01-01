import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/interfaces/studio_interfaces.dart';
import '../core/routing/studio_route.dart';
import '../models/content_v2.dart';
import '../models/theme_config.dart';
import '../services/ai_assistant_service.dart';
import '../services/api_client.dart';
import '../services/arvan_cloud_publisher.dart';
import '../services/bundled_sample_assets.dart';
import '../services/content_mutations.dart';
import '../services/file_export_helper.dart';
import '../services/ftp_publisher.dart';
import '../services/github_oauth_service.dart';
import '../services/github_pages_publisher.dart';
import '../services/legacy_translation_migration.dart';
import '../services/local_hugo_engine.dart';
import '../services/media_reference_collector.dart';
import '../services/offline_media_service.dart';
import '../services/offline_store.dart';
import '../services/personal_site_sample.dart';
import '../services/pure_dart_zip.dart';
import '../services/theme_sample_service.dart';
import '../services/repository_native_sample.dart';
import 'navigation_controller.dart';
import 'publishing_controller.dart';

export '../core/routing/studio_route.dart' show BreadcrumbItem;

/// Outcome of the automatic private GitHub backup that runs after a
/// successful site publish, kept separate from the publish result itself.
enum PostPublishBackupStatus { idle, succeeded, unchanged, failed }

/// Resolves the editing (content) language for issue #26 P3 (Option C):
///
/// 1. a manual picker override (session-only), when still in the site's
///    enabled languages;
/// 2. otherwise the dashboard UI locale, when it is an enabled content
///    language — exact tag match first, then the enabled tag sharing the
///    UI locale's primary subtag (e.g. UI `en` resolves to enabled
///    `en-US`);
/// 3. otherwise the site default language (or the first enabled tag when
///    the stored default is not enabled, which validation rejects).
String resolveEditingLanguageFor({
  required String uiLocale,
  required List<String> enabledLanguages,
  required String defaultLanguage,
  String? override,
}) {
  final enabled = <String>[];
  final seen = <String>{};
  for (final tag in enabledLanguages) {
    final normalized = normalizeLanguageTag(tag);
    if (normalized.isNotEmpty && seen.add(normalized)) enabled.add(normalized);
  }
  final fallbackDefault = normalizeLanguageTag(defaultLanguage);
  if (enabled.isEmpty) {
    return fallbackDefault.isNotEmpty ? fallbackDefault : 'en';
  }
  final manual = normalizeLanguageTag(override);
  if (manual.isNotEmpty && enabled.contains(manual)) return manual;
  final ui = normalizeLanguageTag(uiLocale);
  if (ui.isNotEmpty) {
    if (enabled.contains(ui)) return ui;
    final primary = ui.split('-').first;
    for (final tag in enabled) {
      if (tag.split('-').first == primary) return tag;
    }
  }
  if (enabled.contains(fallbackDefault)) return fallbackDefault;
  return enabled.first;
}

/// Coordinates offline content state, navigation, embedded Hugo builds, and publishing (SOLID coordinator).
class StudioController extends ChangeNotifier {
  final StudioLocalStorage store;
  final ThemeModeStorage? themeModeStorage;
  final OfflineMediaService mediaService;
  final StudioApiGateway api;
  final NavigationController navigation;
  final PublishingController publishing;
  final AiAssistantService _aiService;
  final HugoSiteBuilder _hugoBuilder;

  String _localeCode = StudioLocaleRegistry.defaultLocaleCode;
  StudioLocalizations _l10n = StudioLocalizations.setActive(
    StudioLocaleRegistry.defaultLocaleCode,
  );

  /// Manual editing-language picker override (issue #26 P3, Option C).
  /// Session-only (not persisted): set by the list pickers, wins over the
  /// UI-locale/default resolution in [editingLanguage], and survives UI
  /// locale switches until changed or cleared. Pruned when the site's
  /// enabled languages no longer contain it (see [updateSiteConfig]).
  String? _editingLanguageOverride;
  String? _accountEmail;
  AiStatus? _aiStatus;

  Timer? _draftDebounce;
  ContentV2? _pendingDraftToWrite;
  Future<void>? _draftWriteChain;
  int _draftGeneration = 0;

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
  InstalledTheme _selectedTheme = bundledAsanStarterTheme;
  bool _themesLoaded = false;
  bool _loadingRemoteThemes = false;

  Map<String, Uint8List>? get previewFiles =>
      identical(_buildContent, _content) && _buildThemeId == _selectedTheme.id
      ? _buildFiles
      : null;
  List<InstalledTheme> get installedThemes => _installedThemes;
  InstalledTheme get selectedTheme => _selectedTheme;
  bool get themesLoaded => _themesLoaded;
  bool get loadingRemoteThemes => _loadingRemoteThemes;

  String get localeCode => _localeCode;
  StudioLocalizations get l10n => _l10n;
  Locale get flutterLocale => _l10n.flutterLocale;
  TextDirection get textDirection => _l10n.textDirection;

  /// Current editing (content) language, resolved per Option C — see
  /// [resolveEditingLanguageFor]. Falls back to the UI locale code while
  /// no site content is loaded.
  String get editingLanguage {
    final current = _content;
    if (current == null) {
      final manual = normalizeLanguageTag(_editingLanguageOverride);
      return manual.isNotEmpty ? manual : _localeCode;
    }
    return resolveEditingLanguageFor(
      uiLocale: _localeCode,
      enabledLanguages: current.enabledLanguages,
      defaultLanguage: current.defaultLanguage,
      override: _editingLanguageOverride,
    );
  }

  /// Whether the user picked an editing language manually (session
  /// override) instead of following the UI-locale/default resolution.
  bool get hasEditingLanguageOverride => _editingLanguageOverride != null;
  String? get accountEmail => _accountEmail;
  AiStatus? get aiStatus => _aiStatus;

  int _previewRevision = 0;
  ThemeMode _themeMode = ThemeMode.system;
  String? _message;
  bool _messageIsError = false;
  Map<String, String> _fieldErrors = {};
  CloudflarePublishResult? _postPublishBackupResult;
  String? _postPublishBackupError;
  PostPublishBackupStatus _postPublishBackupStatus =
      PostPublishBackupStatus.idle;
  Map<String, Uint8List>? _pendingPostPublishBackupFiles;
  InstalledTheme? _pendingPostPublishBackupTheme;
  String? _pendingPostPublishBackupCaptureError;
  String? _lastSuccessfulBackupFingerprint;
  String? _lastSuccessfulBackupDestination;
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
    AiAssistantService? aiService,
    HugoSiteBuilder? hugoBuilder,
  }) : themeModeStorage =
           themeModeStorage ??
           (store is ThemeModeStorage ? store as ThemeModeStorage : null),
       navigation = navigation ?? NavigationController(),
       publishing = publishing ?? PublishingController(api: api),
       _aiService = aiService ?? AiAssistantService(),
       // Test seam: defaults to the API client's builder (which itself
       // defaults to the embedded Hugo engine, buildWithLocalHugo) so tests
       // can inject a fake through either injection point; a
       // non-StudioApiClient gateway falls back to the embedded engine.
       _hugoBuilder =
           hugoBuilder ??
           (api is StudioApiClient ? api.hugoBuilder : buildWithLocalHugo);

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
  String? get gitHubBackupRepositoryName =>
      publishing.gitHubBackupRepositoryName;
  GitHubRepoSyncStatus? get gitHubSyncStatus => publishing.gitHubSyncStatus;
  ArvanCloudStatus? get arvanStatus => publishing.arvanStatus;
  FtpStatus? get ftpStatus => publishing.ftpStatus;
  bool get isGitHubConnected => publishing.isGitHubConnected;
  List<GitHubInstallation> get gitHubInstallations =>
      publishing.gitHubInstallations;
  String get gitHubAppInstallUrl => publishing.gitHubAppInstallUrl;
  String gitHubAppManageUrl([int? installationId]) =>
      publishing.gitHubAppManageUrl(installationId);
  bool get hasGitHubToken => publishing.hasGitHubToken;
  String? get gitHubRepositoryWarning => publishing.gitHubRepositoryWarning;
  GitHubOAuthStatus? get gitHubOAuthStatus => publishing.gitHubOAuthStatus;
  bool get gitHubOAuthConfigured => publishing.gitHubOAuthConfigured;
  String? get gitHubOAuthCallbackUrl => publishing.gitHubOAuthCallbackUrl;
  bool get isArvanConnected => publishing.isArvanConnected;
  bool get isFtpConfigured => publishing.isFtpConfigured;
  List<CloudflareProject> get cloudflareProjects =>
      publishing.cloudflareProjects;
  CloudflarePublishResult? get lastPublishResult =>
      publishing.lastPublishResult;
  CloudflarePublishResult? get postPublishBackupResult =>
      _postPublishBackupResult;
  String? get postPublishBackupError => _postPublishBackupError;
  PostPublishBackupStatus get postPublishBackupStatus =>
      _postPublishBackupStatus;
  bool get canRetryPostPublishBackup =>
      _postPublishBackupStatus == PostPublishBackupStatus.failed &&
      _pendingPostPublishBackupFiles != null;
  String? get lastSuccessfulBackupDestination =>
      _lastSuccessfulBackupDestination;
  String? get publishedUrl => publishing.publishedUrl;
  String? publishedUrlForProvider(String providerId) =>
      publishing.publishedUrlFor(providerId);
  Stream<String> get gitHubIncomingCallbacks =>
      publishing.gitHubIncomingCallbacks;
  String? get localBuildDir => publishing.localBuildDir;
  String? get publishProgressMessage => publishing.progressMessage;
  String? get publishError => publishing.lastError;
  String? get publishRetryAction => publishing.lastFailedAction;
  bool get hasPendingGitHubAuth => publishing.hasPendingGitHubAuth;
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
      !_busy && !_saving && _content != null && publishing.isGitHubConnected;
  bool get canPublishArvan =>
      !_busy && !_saving && _content != null && publishing.isArvanConnected;
  bool get canPublishFtp =>
      !_busy && !_saving && _content != null && publishing.isFtpConfigured;
  List<ActivityEvent> get activities => _activities;
  ThemeGateway get themeGateway => api;
  ThemeSelectionStorage get themeStorage => store;

  Future<void> init() async {
    _loading = true;
    notifyListeners();

    if (store is OfflineStore) {
      final offlineStore = store as OfflineStore;
      final savedLocale = await offlineStore.readLocaleCode();
      final resolved = StudioLocaleRegistry.resolve(savedLocale);
      _localeCode = resolved.code;
      _l10n = StudioLocalizations.setActive(_localeCode);
      _accountEmail = await offlineStore.readAccountEmail();
    } else {
      _l10n = StudioLocalizations.setActive(_localeCode);
    }
    // Warm the cached personal-key flag without blocking startup on the
    // platform secret store; listeners are refreshed once it resolves.
    unawaited(
      _aiService
          .loadGeminiApiKey()
          .then((_) => notifyListeners())
          .catchError((Object _) {}),
    );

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
      final forceSetup = kIsWeb && Uri.base.queryParameters['setup'] == '1';
      _needsSetup = _content == null || forceSetup;
      await refreshMediaStats();
    } catch (_) {
      final cached =
          await store.readDraft() ?? await store.readOfflineContent();
      if (cached != null) {
        _content = cached;
        _dirty = await store.readDraft() != null;
        _needsSetup = kIsWeb && Uri.base.queryParameters['setup'] == '1';
      } else {
        _needsSetup = true;
      }
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> setLocale(String code) async {
    final resolved = StudioLocaleRegistry.resolve(code);
    if (_localeCode == resolved.code) return;
    _localeCode = resolved.code;
    _l10n = StudioLocalizations.setActive(resolved.code);
    notifyListeners();
    if (store is OfflineStore) {
      await (store as OfflineStore).writeLocaleCode(resolved.code);
    }
  }

  /// Overrides the editing language for this session (list pickers,
  /// issue #26 P3 Option C). Passing null/empty clears the override so
  /// resolution follows the UI locale again. Tags that are not enabled
  /// content languages of the loaded site are ignored. The override is
  /// session-only (never persisted) and persists across UI locale
  /// switches until changed again — see [resolveEditingLanguageFor].
  void setEditingLanguage(String? tag) {
    final normalized = normalizeLanguageTag(tag);
    if (normalized.isEmpty) {
      clearEditingLanguageOverride();
      return;
    }
    final current = _content;
    if (current != null && !current.enabledLanguages.contains(normalized)) {
      return;
    }
    if (_editingLanguageOverride == normalized) return;
    _editingLanguageOverride = normalized;
    notifyListeners();
  }

  void clearEditingLanguageOverride() {
    if (_editingLanguageOverride == null) return;
    _editingLanguageOverride = null;
    notifyListeners();
  }

  Future<void> setAccountEmail(String? email) async {
    final clean = email?.trim();
    _accountEmail = (clean == null || clean.isEmpty) ? null : clean;
    notifyListeners();
    if (store is OfflineStore) {
      await (store as OfflineStore).writeAccountEmail(_accountEmail);
    }
  }

  Future<void> loadAiStatus() async {
    try {
      _aiStatus = await _aiService.getStatus();
      notifyListeners();
    } catch (_) {}
  }

  /// Whether the user saved their own Gemini API key in Settings.
  bool get hasGeminiApiKey => _aiService.hasCachedGeminiApiKey;

  Future<void> saveGeminiApiKey(String key) async {
    await _aiService.saveGeminiApiKey(key);
    notifyListeners();
    await loadAiStatus();
  }

  Future<void> clearGeminiApiKey() async {
    await _aiService.clearGeminiApiKey();
    notifyListeners();
    await loadAiStatus();
  }

  void _upsertDiscoveredTheme(InstalledTheme incoming) {
    final list = List<InstalledTheme>.from(_installedThemes);
    final idx = list.indexWhere((t) => t.id == incoming.id);
    if (idx >= 0) {
      final existing = list[idx];
      if (existing.status == 'installed' && incoming.status != 'installed') {
        list[idx] = existing;
      } else {
        list[idx] = incoming;
      }
    } else {
      list.add(incoming);
    }
    _installedThemes = list;
  }

  Future<List<InstalledTheme>> refreshRemoteThemes() async {
    if (api is! StudioApiClient) return _installedThemes;
    if (_loadingRemoteThemes) return _installedThemes;
    _loadingRemoteThemes = true;
    notifyListeners();
    final client = api as StudioApiClient;
    try {
      final prunedIds = <String>{};
      final result = await client.streamRemoteThemeCatalog(
        onThemeDiscovered: (theme) {
          _upsertDiscoveredTheme(theme);
          notifyListeners();
        },
        onPrunedIds: (ids) {
          prunedIds.addAll(ids);
        },
      );
      if (prunedIds.isNotEmpty) {
        _installedThemes = _installedThemes
            .where((t) => !prunedIds.contains(t.id))
            .toList();
      }
      if (!result.fromCache) {
        final liveIds = result.themes.map((t) => t.id).toSet();
        _installedThemes = _installedThemes
            .where((t) => t.status == 'installed' || liveIds.contains(t.id))
            .toList();
      } else {
        for (final t in result.themes) {
          _upsertDiscoveredTheme(await client.resolveThemeStatus(t));
        }
      }
      if (!_installedThemes.any((t) => t.id == _selectedTheme.id)) {
        _selectedTheme =
            _installedThemes
                .where((t) => t.status == 'installed')
                .firstOrNull ??
            bundledAsanStarterTheme;
        await store.writeOfflineTheme(_selectedTheme);
      }
    } catch (_) {
      // Keep local/cached catalog intact on transient network failure.
    } finally {
      _loadingRemoteThemes = false;
      notifyListeners();
    }
    return _installedThemes;
  }

  Future<List<InstalledTheme>> loadThemes({bool refreshRemote = true}) async {
    try {
      final state = api is StudioApiClient
          ? await (api as StudioApiClient).getLocalAndCachedThemeState()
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
    if (refreshRemote && api is StudioApiClient) {
      return refreshRemoteThemes();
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
      await _record(
        'theme',
        _l10n.tf('themePanel.switchedLog', {'name': _selectedTheme.name}),
      );
    }
    notifyListeners();
    return ThemeStateInfo(
      selectedTheme: _selectedTheme,
      installedThemes: _installedThemes,
      warnings: result.warnings,
      configAvailable: result.configAvailable,
    );
  }

  Future<List<GitHubRepoSummary>> listGitHubRepositories() =>
      publishing.listGitHubRepositories();

  Future<GitHubRepoSummary> verifyGitHubBackupRepository(String repoName) =>
      publishing.verifyGitHubBackupRepository(repoName);

  Future<void> selectGitHubBackupRepository(String repoName) async {
    await publishing.selectGitHubBackupRepository(repoName);
    notifyListeners();
  }

  Future<List<GitHubRepoSummary>> listGitHubRepositoriesForUser(
    String username,
  ) => publishing.listGitHubRepositoriesForUser(username);

  Future<InstalledTheme> importThemeFromZipBytes(
    Uint8List bytes, {
    bool applyImmediately = true,
  }) async {
    if (api is! StudioApiClient) {
      throw const ApiException('Custom theme import is unavailable.');
    }
    final client = api as StudioApiClient;
    final imported = await client.importCustomThemeZip(bytes);
    return _finalizeImportedTheme(imported, applyImmediately: applyImmediately);
  }

  Future<InstalledTheme> importThemeFromGitHub({
    required String repoFullName,
    String? branch,
    String? subdirectory,
    bool applyImmediately = true,
    bool loadExampleData = false,
    void Function(int completed, int total)? onMediaProgress,
  }) async {
    if (api is! StudioApiClient) {
      throw const ApiException('Custom theme import is unavailable.');
    }
    final normalizedRepo = GitHubPagesPublisher.normalizeRepoReference(
      repoFullName,
      defaultOwner: gitHubStatus?.username,
    );
    String? resolvedRef;
    final files = await publishing.fetchGitHubRepoThemeFiles(
      repoFullName: repoFullName,
      branch: branch,
      subdirectory: subdirectory,
      onResolvedRef: (value) => resolvedRef = value,
    );
    // Resolve and validate the selected downloaded snapshot BEFORE installing
    // or replacing anything. An invalid sample never falls back to Artist.
    final loadSite = loadExampleData && applyImmediately;
    RepositoryNativeSample? native;
    ContentV2? sample;
    if (loadSite) {
      native = await RepositoryNativeSample.resolveValidated(
        files,
        onProgress: onMediaProgress ?? _showSampleMediaProgress,
      );
      sample = native == null
          ? ThemeSampleService.loadAllLanguageSamplesFromThemeFiles(
              files,
              targetLang: _l10n.code,
            )
          : ContentV2.fromJson(native.data);
      if (sample == null)
        throw ApiException(_l10n.t('msg.noExampleDataInRepo'));
      final issues = validateContentV2(sample);
      if (issues.isNotEmpty) throw ApiException(issues.first.message);
    }
    var sourceCanBeBackupDestination = false;
    if (gitHubBackupRepositoryName == null && publishing.hasGitHubToken) {
      try {
        final source = await publishing.verifyGitHubBackupRepository(
          normalizedRepo,
        );
        sourceCanBeBackupDestination = source.isPrivate && source.canPush;
      } on ApiException {
        // A read-only theme does not become a backup destination.
      }
    }
    final client = api as StudioApiClient;
    final sampleContent = sample;
    final sampleMedia = native?.media ?? const <String, String>{};
    final imported = await client.importCustomThemeFiles(
      files,
      repository: normalizedRepo,
      sourceRef: resolvedRef ?? branch,
      sourceSubdirectory: (subdirectory ?? '')
          .trim()
          .replaceAll('\\', '/')
          .replaceAll(RegExp(r'^/+|/+$'), ''),
      requireHugoEngine: loadSite,
      commitOverride: sampleContent == null
          ? null
          : (theme, encodedBundle) async {
              await _commitRepositorySample(
                sampleContent,
                sampleMedia,
                files,
                theme,
                themeBundle: encodedBundle,
              );
            },
    );
    if (sourceCanBeBackupDestination && gitHubBackupRepositoryName == null) {
      // The site import may already have committed; backup target selection
      // is ancillary and cannot invalidate a completed local transaction.
      try {
        await publishing.selectGitHubBackupRepository(normalizedRepo);
      } catch (_) {}
    }
    if (!loadSite)
      return _finalizeImportedTheme(
        imported,
        applyImmediately: applyImmediately,
      );
    try {
      await _record(
        'theme',
        _l10n.tf('themeImport.importedLog', {'name': imported.name}),
      );
    } catch (_) {}
    showMessage(
      _l10n.tf('themeImport.importedMessage', {'name': imported.name}),
    );
    notifyListeners();
    return imported;
  }

  void _showSampleMediaProgress(int completed, int total) {
    if (total > 0 &&
        (completed == 0 || completed == total || completed % 20 == 0)) {
      showMessage('${_l10n.t('themeImport.importing')} ($completed/$total)');
    }
  }

  /// Validate actual embedded Hugo output before a grouped full-site commit.
  /// The selected theme/working content remain unchanged for failures. The
  /// API importer restores the old registered theme bundle if this throws.
  Future<void> _commitRepositorySample(
    ContentV2 sample,
    Map<String, String> sampleMedia,
    Map<String, Uint8List> files,
    InstalledTheme theme, {
    String? themeBundle,
  }) async {
    final issues = validateContentV2(sample);
    if (issues.isNotEmpty) throw ApiException(issues.first.message);
    if (store is! OfflineStore)
      throw const ApiException('Offline sample storage is unavailable.');
    final validatedMedia = Map<String, String>.from(sampleMedia);
    final buildMedia = <String, Uint8List>{};
    for (final src in MediaReferenceCollector.collectReferencedMedia(
      sample,
      includeUnpublished: true,
    )) {
      final dataUrl = validatedMedia[src];
      if (dataUrl != null) {
        buildMedia[src] = Uint8List.fromList(
          base64Decode(dataUrl.substring(dataUrl.indexOf(',') + 1)),
        );
        continue;
      }
      final rel = src.substring(1);
      final bytes = files['static/$rel'] ?? files[rel];
      if (bytes == null || bytes.isEmpty)
        throw const ApiException(
          'The repository sample references a missing local asset.',
        );
      String? mime;
      if (src.startsWith('/media/') ||
          RegExp(r'\.(png|jpe?g|webp)$', caseSensitive: false).hasMatch(rel)) {
        mime = await RepositoryNativeSample.validateImageAsync(bytes);
        if (mime == null)
          throw const ApiException(
            'The repository sample references a corrupt local image.',
          );
      }
      if (src.startsWith('/media/')) {
        if (!RegExp(r'^/media/[a-f0-9-]+\.(webp|png|jpe?g)$').hasMatch(src))
          throw const ApiException('Invalid local media identity.');
        validatedMedia[src] = 'data:$mime;base64,${base64Encode(bytes)}';
      }
      buildMedia[src] = bytes;
    }
    final mergedMedia = mediaService.exportMediaMap();
    for (final entry in validatedMedia.entries) {
      final previous = mergedMedia[entry.key];
      if (previous != null && previous != entry.value)
        throw const ApiException(
          'The repository sample conflicts with existing local media.',
        );
      mergedMedia[entry.key] = entry.value;
    }
    final preview = await _hugoBuilder(
      jsonEncode(sample.toJson()),
      buildMedia,
      themeId: theme.id,
    );
    if (preview == null || !preview.containsKey('index.html')) {
      throw ApiException(_l10n.t('preview.engineUnavailable'));
    }
    // Durable old draft before the atomic replacement; the timer cannot
    // asynchronously reintroduce it after a committed replacement.
    await flushDraft();
    await _cancelPendingDraftWrite();
    final committedMedia = await (store as OfflineStore).writeImportedSample(
      sample,
      validatedMedia,
      theme,
      themeBundle: themeBundle,
    );
    _installedThemes = [
      theme,
      ..._installedThemes.where((t) => t.id != theme.id),
    ];
    _selectedTheme = theme;
    _content = sample;
    _savedSnapshot = sample;
    _dirty = false;
    _needsSetup = false;
    _fieldErrors = {};
    mediaService.adoptCommittedMediaMap(committedMedia);
    mediaService.registerThemeStaticAssets({
      for (final entry in buildMedia.entries)
        if (!entry.key.startsWith('/media/')) entry.key: entry.value,
    });
    _buildContent = sample;
    _buildThemeId = theme.id;
    _buildFiles = preview;
    _previewAvailable = true;
    _previewRevision++;
    publishing.setCloudflareBuildFiles(preview);
    notifyListeners();
  }

  Future<InstalledTheme> _finalizeImportedTheme(
    InstalledTheme imported, {
    required bool applyImmediately,
  }) async {
    _installedThemes = [
      imported,
      ..._installedThemes.where((t) => t.id != imported.id),
    ];
    if (applyImmediately) {
      try {
        await selectTheme(imported.id);
      } catch (_) {
        _selectedTheme = imported;
        _buildContent = null;
        _buildThemeId = null;
        _buildFiles = null;
        _previewAvailable = false;
        _previewRevision++;
        await store.writeOfflineTheme(imported);
      }
    }
    await _record(
      'theme',
      _l10n.tf('themeImport.importedLog', {'name': imported.name}),
    );
    showMessage(
      _l10n.tf('themeImport.importedMessage', {'name': imported.name}),
    );
    notifyListeners();
    return imported;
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
      if (route == 'publish' && kIsWeb && _aiStatus == null) {
        unawaited(loadAiStatus());
      }
    }
  }

  void goBack() {
    if (navigation.goBack()) {
      _fieldErrors = {};
      notifyListeners();
    }
  }

  String resolveMediaUrl(String src) => mediaService.resolveSrc(src);

  void _scheduleDraftWrite(ContentV2 next) {
    _pendingDraftToWrite = next;
    _draftDebounce?.cancel();
    _draftDebounce = Timer(const Duration(milliseconds: 450), () {
      final toWrite = _pendingDraftToWrite;
      _pendingDraftToWrite = null;
      if (toWrite != null) {
        _enqueueDraftWrite(toWrite);
      }
    });
  }

  Future<void> flushDraft() async {
    _draftDebounce?.cancel();
    _draftDebounce = null;
    final toWrite = _pendingDraftToWrite;
    _pendingDraftToWrite = null;
    if (toWrite != null) _enqueueDraftWrite(toWrite);
    final chain = _draftWriteChain;
    if (chain != null) await chain;
  }

  void _enqueueDraftWrite(ContentV2? value) {
    final generation = _draftGeneration;
    Future<void> write() async {
      if (generation == _draftGeneration) await store.writeDraft(value);
    }

    final previous = _draftWriteChain;
    final next = previous == null
        ? write()
        : previous.catchError((Object _) {}).then((_) => write());
    _draftWriteChain = next;
    void finish() {
      if (identical(_draftWriteChain, next)) _draftWriteChain = null;
    }

    unawaited(
      next.then<void>(
        (_) => finish(),
        onError: (Object error, StackTrace stack) {
          // Retain a failed chain until next flush or replacement can report it.
          showMessage(error.toString(), isError: true);
        },
      ),
    );
  }

  Future<void> _cancelPendingDraftWrite() async {
    _draftGeneration++;
    _draftDebounce?.cancel();
    _draftDebounce = null;
    _pendingDraftToWrite = null;
    // Previously started writes must finish before a replacement or tombstone.
    // Queued older-generation writes skip themselves. The next state cannot
    // appear successful and then be resurrected by the old asynchronous write.
    final chain = _draftWriteChain;
    if (chain != null) {
      try {
        await chain;
      } catch (_) {}
    }
    if (identical(_draftWriteChain, chain)) _draftWriteChain = null;
  }

  @override
  void dispose() {
    _draftDebounce?.cancel();
    super.dispose();
  }

  void _updateContent(ContentV2 next, {bool markDirty = true}) {
    _content = next;
    if (markDirty) {
      _dirty = true;
      _previewAvailable = false;
      publishing.setCloudflareBuildFiles({});
      _scheduleDraftWrite(next);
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
      final currentLang = _l10n.code;

      var theme = _selectedTheme;
      if (themeId != null && themeId.trim().isNotEmpty) {
        final targetId = themeId.trim();
        final listed = _installedThemes
            .where((t) => t.id == targetId)
            .firstOrNull;
        if (listed == null) {
          final state = await api.selectTheme(targetId);
          _installedThemes = state.installedThemes;
          theme = state.selectedTheme;
        } else {
          theme = listed;
        }
        if (theme.status != 'installed') {
          theme = await api.installTheme(theme);
          _upsertDiscoveredTheme(theme);
        }
      }

      var created = emptySite;
      var usedBundledStarterSample = false;
      if (mode == 'sample') {
        final themeRepository = theme.repository?.trim();
        final isStarter = theme.id == bundledAsanStarterTheme.id;
        final officialRepository = bundledAsanStarterTheme.repository!;
        final repository = themeRepository != null && themeRepository.isNotEmpty
            ? themeRepository
            : (isStarter ? officialRepository : null);
        final fromGitHub = theme.bundleUrl.startsWith('github://');
        final branch = fromGitHub && theme.bundleUrl.contains('@')
            ? theme.bundleUrl.split('@').last
            : null;
        final isOfficialStarter =
            isStarter &&
            (repository?.toLowerCase() == officialRepository ||
                repository?.toLowerCase() ==
                    'arashashrafii/asan-starter-theme');
        final client = api is StudioApiClient
            ? (api as StudioApiClient).httpClient
            : null;
        if (!isOfficialStarter) {
          final installedFiles = await readInstalledThemeFiles(theme.id);
          final native = await RepositoryNativeSample.resolveValidated(
            installedFiles,
            onProgress: _showSampleMediaProgress,
            explicitSamplePath: theme.sampleUrl,
          );
          if (native != null) {
            var imported = ContentV2.fromJson(native.data);
            if (name != null && name.isNotEmpty)
              imported = imported.copyWith(
                site: imported.site.copyWith(name: name),
              );
            await _commitRepositorySample(
              imported,
              native.media,
              installedFiles,
              theme,
            );
            showMessage(_l10n.t('setup.siteCreatedMessage'));
            return;
          }
        }
        ContentV2? sample;
        if (isOfficialStarter) {
          final accessToken = await ThemeSampleService.readGitHubAccessToken();
          sample = await ThemeSampleService.fetchAsanStarterSamples(
            repository: officialRepository,
            branch: branch ?? 'main',
            targetLang: currentLang,
            client: client,
            accessToken: accessToken,
          );
          usedBundledStarterSample = sample == null;
        }
        sample ??= ThemeSampleService.loadAllLanguageSamplesFromThemeFiles(
          await readInstalledThemeFiles(theme.id),
          targetLang: currentLang,
          explicitSamplePath: theme.sampleUrl,
        );
        if (sample == null && isOfficialStarter) {
          throw ApiException(_l10n.t('setup.starterSampleUnavailable'));
        }
        if (sample == null && repository != null && repository.isNotEmpty) {
          final accessToken = await ThemeSampleService.readGitHubAccessToken();
          sample = await ThemeSampleService.fetchSampleFromGitHub(
            repoFullName: repository,
            branch: branch,
            targetLang: currentLang,
            samplePath: theme.sampleUrl,
            client: client,
            accessToken: accessToken,
            publisher: publishing.gitHub,
          );
        }
        if (sample == null && theme.id != bundledAsanStarterTheme.id)
          throw ApiException(_l10n.t('msg.noExampleDataInRepo'));
        if (!isOfficialStarter && sample != null) {
          final files = await readInstalledThemeFiles(theme.id);
          var imported = sample;
          if (name != null && name.isNotEmpty)
            imported = imported.copyWith(
              site: imported.site.copyWith(name: name),
            );
          await _commitRepositorySample(imported, const {}, files, theme);
          showMessage(_l10n.t('setup.siteCreatedMessage'));
          return;
        }
        created = sample ?? await createPersonalSiteSample();
      }

      if (mode == 'sample') {
        created = created.copyWith(
          site: created.site.copyWith(
            language: currentLang == 'fa' ? 'fa' : created.site.language,
            direction: currentLang == 'fa' ? 'rtl' : created.site.direction,
            name: name != null && name.isNotEmpty ? name : created.site.name,
          ),
        );
      } else {
        created = created.copyWith(
          site: created.site.copyWith(
            name: name == null || name.isEmpty ? created.site.name : name,
            language: currentLang == 'fa' ? 'fa' : 'en',
            direction: currentLang == 'fa' ? 'rtl' : 'ltr',
          ),
        );
      }
      if (themeId != null && themeId.trim().isNotEmpty) {
        await store.writeOfflineTheme(theme);
      }
      _selectedTheme = theme;
      await _cancelPendingDraftWrite();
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
      await _record('create', _l10n.t('setup.siteInitActivity'));
      showMessage(
        _l10n.t(
          usedBundledStarterSample
              ? 'setup.bundledStarterSampleMessage'
              : 'setup.siteCreatedMessage',
        ),
      );
    });
  }

  Future<bool> saveContent({String? activityLabel}) async {
    await flushDraft();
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
        _enqueueDraftWrite(null);
        final cleared = _draftWriteChain;
        if (cleared != null) await cleared;
        _dirty = !identical(_content, current);
      }
      _previewRevision++;
      await _record('save', activityLabel ?? _l10n.t('msg.changesSavedLog'));
      showMessage(_l10n.t('msg.savedLocal'));
      return true;
    } catch (e) {
      showMessage(
        _l10n.tf('msg.saveFailed', {'error': e.toString()}),
        isError: true,
      );
      return false;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<void> discardChanges() async {
    if (_savedSnapshot == null || _busy || _saving) return;
    await _runBusy(() async {
      await _cancelPendingDraftWrite();
      await store.writeDraft(null);
      _content = _savedSnapshot;
      _dirty = false;
      _fieldErrors = {};
      showMessage(_l10n.t('msg.discarded'));
      notifyListeners();
    });
  }

  void updateSiteConfig(SiteConfig site) {
    if (_content == null) return;
    final override = _editingLanguageOverride;
    if (override != null &&
        !site.effectiveEnabledLanguages.contains(override)) {
      _editingLanguageOverride = null;
    }
    _updateContent(_content!.copyWith(site: site));
  }

  /// A record's language resolved against the site default (empty stored
  /// tags mean "site default", per issue #26 P1 migration-on-read).
  String resolvedRecordLanguage(String? tag) =>
      resolveLanguageTag(tag, _content?.defaultLanguage ?? 'en');

  /// Number of pages/collections/items whose resolved language is [tag].
  int countRecordsInLanguage(String tag) {
    final current = _content;
    if (current == null) return 0;
    final normalized = normalizeLanguageTag(tag);
    bool matches(String stored) => resolvedRecordLanguage(stored) == normalized;
    return current.pages.where((p) => matches(p.language)).length +
        current.collections.where((c) => matches(c.language)).length +
        current.items.where((i) => matches(i.language)).length;
  }

  /// Updates the site's default/enabled content languages (issue #26 P3
  /// Settings rules). Returns a localized error message, or null on
  /// success. Rules: the default is always enabled (at least the default
  /// stays enabled); a language that still has record variants cannot be
  /// disabled. Changing default/enabled never renames or re-slugs
  /// records, and the per-site direction field is untouched (it remains
  /// the default language's direction).
  String? updateContentLanguages({
    String? defaultLanguage,
    List<String>? enabledLanguages,
  }) {
    final current = _content;
    if (current == null) return _l10n.t('msg.contentNotLoaded');
    final nextDefault = defaultLanguage == null
        ? current.defaultLanguage
        : normalizeLanguageTag(defaultLanguage);
    if (!isValidLanguageTag(nextDefault)) {
      return _l10n.tf('val.defaultLangInvalid', {
        'tag': defaultLanguage ?? nextDefault,
      });
    }
    final nextEnabled = <String>[];
    if (enabledLanguages == null) {
      nextEnabled.addAll(current.enabledLanguages);
    } else {
      final seen = <String>{};
      for (final tag in enabledLanguages) {
        final normalized = normalizeLanguageTag(tag);
        if (normalized.isNotEmpty && seen.add(normalized)) {
          nextEnabled.add(normalized);
        }
      }
    }
    if (nextEnabled.isEmpty) {
      return _l10n.t('settings.contentLangDisableBlockedDefault');
    }
    if (!nextEnabled.contains(nextDefault)) {
      if (defaultLanguage == null) {
        return _l10n.t('settings.contentLangDisableBlockedDefault');
      }
      return _l10n.tf('val.defaultLangNotEnabled', {'language': nextDefault});
    }
    final removed = current.enabledLanguages
        .where((tag) => !nextEnabled.contains(tag))
        .toList();
    for (final tag in removed) {
      final count = countRecordsInLanguage(tag);
      if (count > 0) {
        return _l10n.tf('settings.contentLangDisableBlockedRecords', {
          'language': tag,
          'count': count,
        });
      }
    }
    updateSiteConfig(
      current.site.copyWith(
        language: nextDefault,
        enabledLanguages: nextEnabled,
      ),
    );
    return null;
  }

  /// Legacy suffixed-translation proposals for the loaded site (issue
  /// #26 P5): deterministic pairings of pre-phase-A merged records,
  /// recomputed from current content. Null when no site is loaded.
  /// Detection is read-only — nothing is applied on load or here.
  LegacyMigrationDetection? get legacyMigrationDetection {
    final current = _content;
    if (current == null) return null;
    return detectLegacyTranslationPairs(current);
  }

  /// Applies confirmed legacy translation pairs (issue #26 P5) through
  /// the pure [applyLegacyTranslationPairs] transform. Returns a
  /// localized error and writes nothing when the transformed content
  /// fails validation; returns null on success (content updated in
  /// place, dirty draft scheduled like every other edit).
  String? applyLegacyMigration(Set<String> confirmedPairKeys) {
    final current = _content;
    if (current == null) return _l10n.t('msg.contentNotLoaded');
    final detection = detectLegacyTranslationPairs(current);
    final result = applyLegacyTranslationPairs(
      current,
      detection.pairs,
      confirmedPairKeys,
    );
    if (!result.ok) {
      return result.issues.isEmpty
          ? _l10n.t('migration.collectionLangMismatch')
          : result.issues.first.message;
    }
    final transformed = result.content;
    if (transformed == null || result.appliedPairs.isEmpty) return null;
    _updateContent(transformed);
    _record(
      'migrate',
      _l10n.tf('migration.logApplied', {'count': result.appliedPairs.length}),
    );
    return null;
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
    // New pages belong to the current editing language (issue #26 P3);
    // default-language pages keep the legacy empty (unset) tag.
    var page = result.page;
    final editing = editingLanguage;
    if (editing != _content!.defaultLanguage) {
      page = page.copyWith(language: editing);
      _updateContent(ContentMutations.updatePage(result.content, page));
    } else {
      _updateContent(result.content);
    }
    _record('create', _l10n.tf('pages.activityCreate', {'title': page.title}));
    return page;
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
      _record(
        'delete',
        _l10n.tf('pages.activityDelete', {'title': result.removed!.title}),
      );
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
    // New collections belong to the current editing language (P3);
    // default-language collections keep the legacy empty tag.
    var collection = result.collection;
    final editing = editingLanguage;
    if (editing != _content!.defaultLanguage) {
      collection = collection.copyWith(language: editing);
      _updateContent(
        ContentMutations.updateCollection(result.content, collection),
      );
    } else {
      _updateContent(result.content);
    }
    _record(
      'create',
      _l10n.tf('collections.activityCreate', {'name': collection.name}),
    );
    return collection;
  }

  void updateCollection(CollectionV2 updated) {
    final current = _content;
    if (current == null) return;
    _updateContent(ContentMutations.updateCollection(current, updated));
  }

  String? deleteCollection(String collectionId) {
    final current = _content;
    if (current == null) return _l10n.t('msg.contentNotLoaded');
    final result = ContentMutations.deleteCollection(current, collectionId);
    if (result.error != null) return result.error;
    _updateContent(result.content!);
    if (result.removed != null) {
      _record(
        'delete',
        _l10n.tf('collections.activityDelete', {'name': result.removed!.name}),
      );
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
    if (current == null) return _l10n.t('msg.contentNotLoaded');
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
    // Items carry their collection variant's language (P3) so the
    // per-language projection never drops them; default-language items
    // keep the legacy empty tag.
    var item = result.item;
    final collectionLang = resolvedRecordLanguage(result.collection.language);
    if (collectionLang != _content!.site.defaultLanguage) {
      item = item.copyWith(language: collectionLang);
      _updateContent(ContentMutations.updateItem(result.content, item));
    } else {
      _updateContent(result.content);
    }
    _record(
      'create',
      _l10n.tf('collections.activityAddItem', {'name': result.collection.name}),
    );
    return item;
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
      _record(
        'delete',
        _l10n.tf('collections.activityDeleteItem', {
          'name': removed.title ?? removed.slug,
        }),
      );
    }
    if (currentRoute == 'item:$itemId' && removed != null) {
      goTo('collection:${removed.collectionId}');
    }
  }

  // ---- Translation variants (issue #26 P3) ----
  // All lookups resolve (translationGroupId, language) first; saves,
  // deletes and validation stay ID-based on the exact variant record.

  /// The editing-language variant of [page]'s group, or null when the
  /// group has no variant in the editing language (missing translation).
  PageV2? pageVariantInEditingLanguage(PageV2 page) =>
      ContentMutations.pageVariant(
        _content,
        page.resolvedTranslationGroupId,
        editingLanguage,
      );

  CollectionV2? collectionVariantInEditingLanguage(CollectionV2 collection) =>
      ContentMutations.collectionVariant(
        _content,
        collection.resolvedTranslationGroupId,
        editingLanguage,
      );

  CollectionItemV2? itemVariantInEditingLanguage(CollectionItemV2 item) =>
      ContentMutations.itemVariant(
        _content,
        item.resolvedTranslationGroupId,
        editingLanguage,
      );

  /// Editing-language variant of the page with [id] (same translation
  /// group), falling back to the record itself when no such variant
  /// exists yet. Editors use this so a group always opens in the
  /// editing language when a variant is available.
  PageV2? resolvePageForEditing(String id) {
    final page = findPage(id);
    if (page == null) return null;
    return pageVariantInEditingLanguage(page) ?? page;
  }

  CollectionV2? resolveCollectionForEditing(String id) {
    final collection = findCollection(id);
    if (collection == null) return null;
    return collectionVariantInEditingLanguage(collection) ?? collection;
  }

  CollectionItemV2? resolveItemForEditing(String id) {
    final item = findItem(id);
    if (item == null) return null;
    return itemVariantInEditingLanguage(item) ?? item;
  }

  /// Creates an empty translation variant of the source page in the
  /// editing language: same translation group, slug copied from the
  /// source as an editable draft, empty title/content. Returns null
  /// when the variant already exists (duplicate (group, language) is
  /// impossible through the UI) or the source is missing. The source
  /// record is never modified.
  PageV2? createPageTranslation(String sourcePageId) {
    final current = _content;
    if (current == null) return null;
    final result = ContentMutations.createPageTranslation(
      current,
      sourcePageId,
      editingLanguage,
    );
    if (result == null) return null;
    _updateContent(result.content);
    _record(
      'create',
      _l10n.tf('pages.activityCreate', {'title': result.sourceTitle}),
    );
    return result.variant;
  }

  /// Creates an empty translation variant of the source collection in
  /// the editing language. Field ids/types stay shared with the source
  /// (collection structure is shared across variants in v1); labels and
  /// category names start empty. Returns null when the variant already
  /// exists or the source is missing.
  CollectionV2? createCollectionTranslation(String sourceCollectionId) {
    final current = _content;
    if (current == null) return null;
    final result = ContentMutations.createCollectionTranslation(
      current,
      sourceCollectionId,
      editingLanguage,
    );
    if (result == null) return null;
    _updateContent(result.content);
    _record(
      'create',
      _l10n.tf('collections.activityCreate', {'name': result.sourceName}),
    );
    return result.variant;
  }

  /// Creates an empty translation variant of the source item in the
  /// editing language, under the editing-language variant of the
  /// item's collection. Returns null when the variant already exists,
  /// the source is missing, or the collection has no editing-language
  /// variant yet (create that translation first).
  CollectionItemV2? createItemTranslation(String sourceItemId) {
    final current = _content;
    if (current == null) return null;
    final result = ContentMutations.createItemTranslation(
      current,
      sourceItemId,
      editingLanguage,
    );
    if (result == null) return null;
    _updateContent(result.content);
    _record(
      'create',
      _l10n.tf('collections.activityAddItem', {'name': result.collectionName}),
    );
    return result.variant;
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
    await flushDraft();
    await _runBusy(() async {
      final dateStr = DateTime.now().toIso8601String().substring(0, 10);
      final nowIso = DateTime.now().toIso8601String();
      final archiveFiles = <String, Uint8List>{};

      final backedUpThemeIds = <String>{};
      final themesToBackup = <InstalledTheme>[_selectedTheme];
      if (store is OfflineStore) {
        final customThemes = await (store as OfflineStore).readCustomThemes();
        for (final custom in customThemes) {
          if (custom.id != _selectedTheme.id) {
            themesToBackup.add(custom);
          }
        }
      }

      for (final theme in themesToBackup) {
        if (!backedUpThemeIds.add(theme.id)) continue;
        final themeFiles = await readInstalledThemeFiles(theme.id);
        if (themeFiles.isEmpty) {
          archiveFiles['themes/${theme.id}/theme.json'] = Uint8List.fromList(
            utf8.encode(
              '${const JsonEncoder.withIndent('  ').convert(theme.toJson())}\n',
            ),
          );
        } else {
          themeFiles.forEach((relPath, data) {
            archiveFiles['themes/${theme.id}/$relPath'] = data;
          });
        }
      }

      final contentBundle = {
        'version': 2,
        'exportedAt': nowIso,
        'selectedTheme': _selectedTheme.toJson(),
        'content': _content!.toJson(),
        'offlineMedia': mediaService.exportMediaMap(),
      };
      archiveFiles['backup/studio-content.json'] = Uint8List.fromList(
        utf8.encode(
          '${const JsonEncoder.withIndent('  ').convert(contentBundle)}\n',
        ),
      );

      final manifest = {
        'version': 3,
        'format': 'asan-studio-full-backup',
        'exportedAt': nowIso,
        'selectedThemeId': _selectedTheme.id,
        'selectedTheme': _selectedTheme.toJson(),
        'themes': themesToBackup.map((t) => t.toJson()).toList(),
      };
      archiveFiles['asan-studio-backup.json'] = Uint8List.fromList(
        utf8.encode(
          '${const JsonEncoder.withIndent('  ').convert(manifest)}\n',
        ),
      );

      final zipBytes = PureDartZip.encode(archiveFiles);
      await FileExportHelper.saveOrShareBytes(
        bytes: zipBytes,
        fileName: 'asan-studio-backup-$dateStr.zip',
        mimeType: 'application/zip',
      );
      await _record('backup', _l10n.t('msg.backupDownloadLog'));
      showMessage(_l10n.t('overview.backupReady'));
    });
  }

  Future<void> restoreBackup(Uint8List bytes, String filename) async {
    await _runBusy(() async {
      await _cancelPendingDraftWrite();

      Map<String, dynamic>? contentBundle;
      Map<String, dynamic>? backupManifest;
      final restoredThemeFiles = <String, Map<String, Uint8List>>{};

      final isZip =
          (bytes.length >= 4 && bytes[0] == 0x50 && bytes[1] == 0x4b) ||
          filename.toLowerCase().endsWith('.zip');

      if (isZip) {
        final archiveFiles = PureDartZip.decodeZipFiles(bytes);
        final contentBytes =
            archiveFiles['backup/studio-content.json'] ??
            archiveFiles['studio-content.json'];
        final manifestBytes = archiveFiles['asan-studio-backup.json'];

        if (manifestBytes != null) {
          final parsed = jsonDecode(utf8.decode(manifestBytes));
          if (parsed is Map<String, dynamic>) {
            backupManifest = parsed;
          }
        }
        if (contentBytes != null) {
          final parsed = jsonDecode(utf8.decode(contentBytes));
          if (parsed is Map<String, dynamic>) {
            contentBundle = parsed;
          }
        } else if (backupManifest != null &&
            backupManifest['content'] is Map<String, dynamic>) {
          contentBundle = backupManifest;
        }

        if (contentBundle == null) {
          throw Exception(_l10n.t('overview.backupInvalid'));
        }

        archiveFiles.forEach((path, fileBytes) {
          if (!path.startsWith('themes/')) return;
          final remainder = path.substring('themes/'.length);
          final slash = remainder.indexOf('/');
          if (slash <= 0 || slash >= remainder.length - 1) return;
          final themeId = remainder.substring(0, slash).trim();
          final relPath = remainder.substring(slash + 1);
          if (themeId.isEmpty || relPath.isEmpty) return;
          restoredThemeFiles.putIfAbsent(
            themeId,
            () => <String, Uint8List>{},
          )[relPath] = fileBytes;
        });
      } else {
        final decoded = jsonDecode(utf8.decode(bytes));
        if (decoded is! Map<String, dynamic>) {
          throw Exception(_l10n.t('overview.backupInvalid'));
        }
        contentBundle = decoded;
      }

      await _applyRestoredPayload(
        contentBundle: contentBundle,
        backupManifest: backupManifest,
        restoredThemeFiles: restoredThemeFiles,
        activityLog: _l10n.t('msg.backupRestoreLog'),
        successMessage: _l10n.t('overview.backupRestored'),
      );
    });
  }

  Future<void> _applyRestoredPayload({
    Map<String, dynamic>? contentBundle,
    Map<String, dynamic>? backupManifest,
    required Map<String, Map<String, Uint8List>> restoredThemeFiles,
    bool applyContent = true,
    bool applyThemes = true,
    required String activityLog,
    required String successMessage,
  }) async {
    InstalledTheme? restoredSelectedTheme;
    if (contentBundle != null || backupManifest != null) {
      final rawSelectedTheme =
          contentBundle?['selectedTheme'] ?? backupManifest?['selectedTheme'];
      if (rawSelectedTheme is Map<String, dynamic>) {
        restoredSelectedTheme = InstalledTheme.fromJson(rawSelectedTheme);
      }
    }

    final manifestThemeMeta = <String, InstalledTheme>{};
    final rawThemesList = backupManifest?['themes'];
    if (rawThemesList is List) {
      for (final entry in rawThemesList.whereType<Map<String, dynamic>>()) {
        final parsed = InstalledTheme.fromJson(entry);
        if (parsed.id.isNotEmpty) {
          manifestThemeMeta[parsed.id] = parsed.copyWith(status: 'installed');
        }
      }
    }

    final restoredThemes = <InstalledTheme>[];
    if (applyThemes) {
      for (final entry in restoredThemeFiles.entries) {
        final themeId = entry.key;
        final themeFiles = entry.value;
        if (themeFiles.isEmpty) continue;

        InstalledTheme? themeMeta =
            manifestThemeMeta[themeId] ??
            (restoredSelectedTheme?.id == themeId
                ? restoredSelectedTheme
                : null);

        final themeJsonBytes = themeFiles['theme.json'];
        if (themeMeta == null && themeJsonBytes != null) {
          try {
            final parsedJson = jsonDecode(utf8.decode(themeJsonBytes));
            if (parsedJson is Map<String, dynamic>) {
              themeMeta = InstalledTheme.fromJson(parsedJson);
            }
          } catch (_) {}
        }

        if (isValidHugoThemeStructure(themeFiles.keys.toList())) {
          final themeZip = PureDartZip.encode(themeFiles);
          registerLocalThemeBundle(themeId, themeZip);
          if (store is OfflineStore) {
            final offline = store as OfflineStore;
            if (themeMeta != null && themeId != bundledAsanStarterTheme.id) {
              await offline.writeCustomThemeBundle(
                themeMeta.copyWith(status: 'installed'),
                base64Encode(themeZip),
              );
            } else {
              await offline.writeInstalledThemeBundle(
                themeId,
                base64Encode(themeZip),
              );
            }
          }
          if (themeMeta != null) {
            restoredThemes.add(themeMeta.copyWith(status: 'installed'));
          }
        }
      }

      if (restoredSelectedTheme != null || restoredThemes.isNotEmpty) {
        final targetTheme = restoredSelectedTheme ?? restoredThemes.first;
        final matchingRestored = restoredThemes
            .where((t) => t.id == targetTheme.id)
            .firstOrNull;
        _selectedTheme =
            matchingRestored ?? targetTheme.copyWith(status: 'installed');
        await store.writeOfflineTheme(_selectedTheme);
        for (final t in restoredThemes) {
          if (!_installedThemes.any((item) => item.id == t.id)) {
            _installedThemes = [..._installedThemes, t];
          } else {
            _installedThemes = _installedThemes
                .map((item) => item.id == t.id ? t : item)
                .toList();
          }
        }
      }
    }

    if (applyContent && contentBundle != null) {
      final rawContent = contentBundle['content'] is Map<String, dynamic>
          ? contentBundle['content'] as Map<String, dynamic>
          : contentBundle;
      final restored = ContentV2.fromJson(rawContent);
      if (contentBundle['offlineMedia'] is Map<String, dynamic>) {
        await mediaService.importMediaMap(
          contentBundle['offlineMedia'] as Map<String, dynamic>,
        );
      }
      _content = restored;
      _dirty = false;
      await store.writePendingSync(false);
      await store.writeOfflineContent(restored);
      await store.writeDraft(null);
      _savedSnapshot = restored;
      _needsSetup = false;
      await refreshMediaStats();
    }

    _buildContent = null;
    _buildThemeId = null;
    _buildFiles = null;
    _previewAvailable = false;
    publishing.setCloudflareBuildFiles({});
    _previewRevision++;
    await _record('restore', activityLog);
    showMessage(successMessage);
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

  Future<void> loadGitHubOAuthStatus() async {
    await publishing.loadGitHubOAuthStatus();
    notifyListeners();
  }

  Future<void> loadGitHubState() async {
    try {
      await publishing.loadGitHubState();
    } catch (_) {
      // The Publish screen displays the retryable error from publishing.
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
    final referenced = MediaReferenceCollector.collectReferencedMedia(data);
    final mediaBytes = <String, Uint8List>{};
    for (final src in referenced) {
      var bytes = mediaService.bytesForSrc(src);
      bytes ??= await mediaService.bundledBytesForSrc(src);
      if (bytes != null && bytes.isNotEmpty) {
        mediaBytes[src] = bytes;
      }
    }
    // Theme-static assets (/images/..., /favicon.svg, site logo) are not CMS
    // user media: resolve them from the selected theme's static/ files
    // (bundled starter zip and GitHub-installed themes alike) so the Hugo
    // build (preview/ZIP/publish alike) emits the same files. Hugo also
    // syncs the theme's static/ files itself; the media staging bridges
    // consume this map.
    final unresolved = referenced
        .where((src) => !mediaBytes.containsKey(src))
        .toList();
    if (unresolved.isNotEmpty && _selectedTheme.id.isNotEmpty) {
      try {
        final themeFiles = await readInstalledThemeFiles(_selectedTheme.id);
        final resolvedThemeAssets = <String, Uint8List>{};
        for (final src in unresolved) {
          final rel = src.replaceFirst(RegExp(r'^/+'), '');
          final candidates = ['static/$rel', rel];
          Uint8List? bytes;
          for (final candidate in candidates) {
            bytes = themeFiles[candidate];
            if (bytes != null && bytes.isNotEmpty) break;
          }
          // Tolerate wrapper-prefixed installed bundles (theme/static/...).
          if ((bytes == null || bytes.isEmpty) && candidates.length == 2) {
            final suffix = '/static/$rel';
            for (final entry in themeFiles.entries) {
              if (entry.key.endsWith(suffix) && entry.value.isNotEmpty) {
                bytes = entry.value;
                break;
              }
            }
          }
          if (bytes != null && bytes.isNotEmpty) {
            mediaBytes[src] = bytes;
            resolvedThemeAssets[src] = bytes;
          }
        }
        if (resolvedThemeAssets.isNotEmpty) {
          mediaService.registerThemeStaticAssets(resolvedThemeAssets);
        }
      } catch (_) {
        // Unresolved theme assets degrade to the previous behavior
        // (references without backing files) rather than failing the build.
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
    // Embedded Hugo is the only renderer for preview, ZIP export, and
    // publishing. A missing/failed engine is a loud localized error (via
    // the busy/error plumbing of the callers), never a substitute file map:
    // nothing is cached on failure, so preview cannot silently render
    // different HTML than the selected theme defines.
    Map<String, Uint8List>? hugoFiles;
    try {
      hugoFiles = await _hugoBuilder(
        jsonEncode(content.toJson()),
        media,
        themeId: theme.id,
      );
    } catch (e) {
      throw ApiException(
        _l10n.tf('preview.engineFailed', {'error': e.toString()}),
      );
    }
    if (hugoFiles == null) {
      throw ApiException(_l10n.t('preview.engineUnavailable'));
    }
    final files = hugoFiles;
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
      throw StateError(_l10n.t('msg.contentNotLoaded'));
    }
    final siteFiles = await _buildStaticSiteFiles(current);
    publishing.setCloudflareBuildFiles(siteFiles);
    return PureDartZip.encode(siteFiles);
  }

  Future<void> buildLocalSite() async {
    if (_busy || _content == null) return;
    await flushDraft();
    await _runBusy(() async {
      _buildFiles = null;
      _buildContent = null;
      _buildThemeId = null;
      final files = await _buildStaticSiteFiles(_content!);
      publishing.setCloudflareBuildFiles(files);
      _previewAvailable = true;
      _previewRevision++;
      await _record('publish', _l10n.t('msg.offlineOutputLog'));
      showMessage(
        _l10n.tf('preview.offlineReady', {'count': '${files.length}'}),
      );
    });
  }

  Future<void> downloadStaticZip() async {
    if (_busy || _content == null) return;
    await flushDraft();
    if (!kIsWeb && _dirty) {
      final ok = await saveContent(activityLabel: _l10n.t('msg.saveBeforeZip'));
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
      await _record('export', _l10n.t('msg.exportZipLog'));
      showMessage(_l10n.t('preview.zipReady'));
    });
  }

  Future<void> connectCloudflareWithToken(String token) async {
    await _runBusy(
      () async {
        await publishing.connectCloudflareWithToken(token);
        showMessage(_l10n.t('msg.cfConnectedToken'));
      },
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> disconnectCloudflare() async {
    await _runBusy(() async {
      await publishing.disconnectCloudflare();
      showMessage(_l10n.t('msg.cfDisconnected'));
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
      showMessage(_l10n.tf('msg.cfProjectCreated', {'name': projectName}));
    });
  }

  Future<Map<String, Uint8List>> _prepareStaticFilesForPublish() async {
    await flushDraft();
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
      final ok = await saveContent(
        activityLabel: _l10n.t('msg.saveBeforePublish'),
      );
      if (!ok) return;
    }
    await _runBusy(() async {
      if (environment == 'production') {
        final current = _content!;
        await _prepareStaticFilesForPublish();
        final targetProject =
            (projectName != null && projectName.trim().isNotEmpty)
            ? PublishingController.normalizeCloudflareProjectName(
                projectName,
                fallbackSeed: current.site.name,
              )
            : _cloudflareProjectName(current.site.name);
        await publishing.useCloudflareProject(targetProject);
      }
      await _capturePostPublishBackupSnapshot();
      final result = await publishing.publishCloudflare(
        environment,
        onProgress: notifyListeners,
      );
      await _record(
        'publish',
        environment == 'production'
            ? '${_l10n.t('publish.providerCloudflare')} (Production)'
            : '${_l10n.t('publish.providerCloudflare')} (Preview)',
      );
      showMessage(
        result.message ??
            (result.verified
                ? _l10n.t('msg.cfPublishedVerified')
                : _l10n.t('msg.cfPublishedUploaded')),
      );
      await _backupAfterPublish();
    });
  }

  Future<void> connectGitHubWithOAuth({
    String? repoName,
    String? branch,
    GitHubDeviceAuthorizationPrompt? onDeviceAuthorization,
  }) async {
    await _runBusy(
      () async {
        await publishing.connectGitHubWithOAuth(
          repoName: repoName,
          branch: branch,
          onDeviceAuthorization: onDeviceAuthorization,
        );
        showMessage(_l10n.t('msg.ghConnected'));
      },
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> completeGitHubCallback(
    String callbackUrl, {
    String? repoName,
    String? branch,
  }) async {
    await _runBusy(
      () async {
        await publishing.completeGitHubCallback(
          callbackUrl,
          repoName: repoName,
          branch: branch,
        );
        showMessage(_l10n.t('msg.ghConnected'));
      },
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> cancelPendingGitHubAuth() async {
    await _runBusy(
      publishing.cancelPendingGitHubAuth,
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> selectGitHubRepository(String repoName) async {
    await publishing.selectGitHubRepository(repoName);
    notifyListeners();
  }

  Future<GitHubRepoSummary?> createGitHubRepository({
    required String repoName,
    bool isPrivate = false,
  }) async {
    GitHubRepoSummary? created;
    await _runBusy(
      () async {
        created = await publishing.createGitHubRepository(
          repoName: repoName,
          isPrivate: isPrivate,
        );
      },
      showError: false,
      clearPreviousMessage: true,
    );
    return created;
  }

  Future<void> connectGitHubByUsername({
    required String username,
    String? repoName,
    String? branch,
  }) async {
    await _runBusy(
      () async {
        await publishing.connectGitHubByUsername(
          username: username,
          repoName: repoName,
          branch: branch,
        );
        showMessage(_l10n.t('msg.ghConnected'));
      },
      showError: false,
      clearPreviousMessage: true,
    );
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
        showMessage(_l10n.t('msg.ghConnected'));
      },
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> disconnectGitHub() async {
    await _runBusy(() async {
      await publishing.disconnectGitHub();
      showMessage(_l10n.t('msg.ghDisconnected'));
    });
  }

  Future<void> publishGitHub({
    String? repoName,
    String branch = 'gh-pages',
  }) async {
    if (_busy || _saving || _content == null) return;
    if (_dirty) {
      final ok = await saveContent(
        activityLabel: _l10n.t('msg.saveBeforePublish'),
      );
      if (!ok) return;
    }
    await _runBusy(() async {
      final files = await _prepareStaticFilesForPublish();
      await _capturePostPublishBackupSnapshot();
      final result = publishing.hasGitHubToken
          ? await publishing.publishGitHub(
              files: files,
              derivedRepoSlug: _cloudflareProjectName(_content!.site.name),
              repoNameOverride: repoName,
              branch: branch,
              onProgress: notifyListeners,
            )
          : await _aiService.publishGitHubFallback(
              googleEmail: _accountEmail?.trim() ?? '',
              githubUsername: gitHubStatus?.username,
              siteName: _content!.site.name,
              repoName: repoName,
              branch: branch,
              files: files,
            );
      if (!publishing.hasGitHubToken) {
        publishing.lastPublishResult = result;
        publishing.publishedUrlsByProvider['github-pages'] = result.url;
        if (publishing.selectedProviderId == 'github-pages') {
          publishing.publishedUrl = result.url;
        }
      }
      await _record('publish', _l10n.t('publish.providerGitHub'));
      showMessage(result.message ?? _l10n.t('msg.ghPublished'));
      await _backupAfterPublish();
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
        showMessage(_l10n.t('msg.arvanConnected'));
      },
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> disconnectArvan() async {
    await _runBusy(() async {
      await publishing.disconnectArvan();
      showMessage(_l10n.t('msg.arvanDisconnected'));
    });
  }

  Future<void> publishArvan({
    String? bucketName,
    String? region,
    String? endpoint,
  }) async {
    if (_busy || _saving || _content == null) return;
    if (_dirty) {
      final ok = await saveContent(
        activityLabel: _l10n.t('msg.saveBeforePublish'),
      );
      if (!ok) return;
    }
    await _runBusy(() async {
      final files = await _prepareStaticFilesForPublish();
      await _capturePostPublishBackupSnapshot();
      final result = await publishing.publishArvan(
        files: files,
        derivedBucketSlug: _cloudflareProjectName(_content!.site.name),
        bucketNameOverride: bucketName,
        regionOverride: region,
        endpointOverride: endpoint,
        onProgress: notifyListeners,
      );
      await _record('publish', _l10n.t('publish.providerArvan'));
      showMessage(result.message ?? _l10n.t('msg.arvanPublished'));
      await _backupAfterPublish();
    });
  }

  Future<void> connectFtp(FtpCredentials creds) async {
    await _runBusy(
      () async {
        await publishing.connectFtp(creds);
        showMessage(_l10n.t('msg.ftpConnected'));
      },
      showError: false,
      clearPreviousMessage: true,
    );
  }

  Future<void> disconnectFtp() async {
    await _runBusy(() async {
      await publishing.disconnectFtp();
      showMessage(_l10n.t('msg.ftpDisconnected'));
    });
  }

  Future<void> publishFtp({FtpCredentials? overrideCredentials}) async {
    if (_busy || _saving || _content == null) return;
    if (_dirty) {
      final ok = await saveContent(
        activityLabel: _l10n.t('msg.saveBeforePublish'),
      );
      if (!ok) return;
    }
    await _runBusy(() async {
      final files = await _prepareStaticFilesForPublish();
      await _capturePostPublishBackupSnapshot();
      final result = await publishing.publishFtp(
        files: files,
        overrideCredentials: overrideCredentials,
        onProgress: notifyListeners,
      );
      await _record('publish', _l10n.t('publish.providerFtp'));
      showMessage(result.message ?? _l10n.t('msg.ftpPublished'));
      await _backupAfterPublish();
    });
  }

  // ---- AI Services & Google-Username Fallback Publishing (Features 1-6) ----
  Map<String, dynamic>? _currentSiteContext() {
    final c = _content;
    if (c == null) return null;
    return {
      'siteName': c.site.name,
      'tagline': c.site.tagline,
      'siteLanguage': c.site.language,
      'pages': c.pages.map((p) => {'title': p.title, 'slug': p.slug}).toList(),
      'collections': c.collections
          .map((col) => {'name': col.name, 'slug': col.slug, 'kind': col.kind})
          .toList(),
    };
  }

  Future<AiChatResponse> chatWithAi({
    required List<AiChatMessage> messages,
    Map<String, dynamic>? fieldContext,
    Map<String, dynamic>? workflowContext,
    Map<String, dynamic>? helpContext,
  }) {
    return _aiService.chat(
      messages: messages,
      locale: _localeCode,
      userEmail: _accountEmail,
      fieldContext: fieldContext,
      workflowContext: workflowContext,
      helpContext: helpContext,
      siteContext: _currentSiteContext(),
    );
  }

  Future<AiGeneratedImageResult> generateAiImage({
    required String prompt,
    String style = 'editorial illustration',
  }) {
    return _aiService.generateImage(
      prompt: prompt,
      locale: _localeCode,
      style: style,
      userEmail: _accountEmail,
    );
  }

  Future<InstalledTheme> generateAiTheme(
    String prompt, {
    bool applyImmediately = true,
    List<AiChatMessage>? chatHistory,
  }) async {
    final generated = await _aiService.generateTheme(
      prompt: prompt,
      locale: _localeCode,
      userEmail: _accountEmail,
      chatHistory: chatHistory,
    );
    late final InstalledTheme installed;
    if (store is OfflineStore) {
      installed = await _aiService.buildAndRegisterThemeBundle(
        theme: generated.theme,
        files: generated.files,
        store: store as OfflineStore,
      );
    } else {
      installed = generated.theme.copyWith(
        status: 'installed',
        compatible: true,
      );
    }
    _installedThemes = [
      installed,
      ..._installedThemes.where((t) => t.id != installed.id),
    ];
    if (applyImmediately) {
      try {
        await selectTheme(installed.id);
      } catch (_) {
        _selectedTheme = installed;
        await store.writeOfflineTheme(installed);
      }
    }
    showMessage(_l10n.tf('ai.themeSuccess', {'name': installed.name}));
    notifyListeners();
    return installed;
  }

  Future<Map<String, Uint8List>> readInstalledThemeFiles(String themeId) async {
    if (store is OfflineStore) {
      final b64 = await (store as OfflineStore).readInstalledThemeBundle(
        themeId,
      );
      if (b64 != null && b64.isNotEmpty) {
        try {
          final files = PureDartZip.decodeZipFiles(base64Decode(b64));
          if (files.isNotEmpty) return files;
        } catch (_) {}
      }
    }
    if (themeId == 'asan-starter' || themeId == bundledAsanStarterTheme.id) {
      try {
        final bundled = await loadBundledTheme(defaultThemeVersion);
        final files = PureDartZip.decodeZipFiles(bundled);
        if (files.isNotEmpty) return files;
      } catch (_) {}
    }
    final matched =
        _installedThemes.where((t) => t.id == themeId).firstOrNull ??
        (_selectedTheme.id == themeId ? _selectedTheme : null);
    if (matched == null) return const {};
    return {
      'theme.json': Uint8List.fromList(
        utf8.encode(
          '${const JsonEncoder.withIndent('  ').convert(matched.toJson())}\n',
        ),
      ),
    };
  }

  Future<void> downloadThemeSourceZip(InstalledTheme theme) async {
    final files = await readInstalledThemeFiles(theme.id);
    final payload = files.isNotEmpty
        ? files
        : {
            'theme.json': Uint8List.fromList(
              utf8.encode(
                '${const JsonEncoder.withIndent('  ').convert(theme.toJson())}\n',
              ),
            ),
          };
    final zipBytes = PureDartZip.encode(payload);
    await FileExportHelper.saveOrShareBytes(
      bytes: zipBytes,
      fileName: '${theme.id}-theme-source.zip',
      mimeType: 'application/zip',
    );
    showMessage(_l10n.t('ai.themeSourceZipReady'));
  }

  /// Builds deterministic theme source + CMS data files for GitHub Sync / Diff.
  Future<Map<String, Uint8List>> buildGitHubSyncFiles({
    InstalledTheme? theme,
  }) async {
    if (_content != null) {
      await flushDraft();
    }
    final targetTheme = theme ?? _selectedTheme;
    final syncFiles = <String, Uint8List>{};

    final themeFiles = await readInstalledThemeFiles(targetTheme.id);
    if (themeFiles.isEmpty) {
      syncFiles['themes/${targetTheme.id}/theme.json'] = Uint8List.fromList(
        utf8.encode(
          '${const JsonEncoder.withIndent('  ').convert(targetTheme.toJson())}\n',
        ),
      );
    } else {
      themeFiles.forEach((relPath, bytes) {
        syncFiles['themes/${targetTheme.id}/$relPath'] = bytes;
      });
    }

    if (_content != null) {
      final bundle = {
        'version': 2,
        'selectedTheme': targetTheme.toJson(),
        'content': _content!.toJson(),
        'offlineMedia': mediaService.exportMediaMap(),
      };
      syncFiles['backup/studio-content.json'] = Uint8List.fromList(
        utf8.encode('${const JsonEncoder.withIndent('  ').convert(bundle)}\n'),
      );
    }

    final manifest = {
      'version': 3,
      'format': 'asan-studio-full-backup',
      'selectedThemeId': targetTheme.id,
      'selectedTheme': targetTheme.toJson(),
      'themes': [targetTheme.toJson()],
    };
    syncFiles['asan-studio-backup.json'] = Uint8List.fromList(
      utf8.encode('${const JsonEncoder.withIndent('  ').convert(manifest)}\n'),
    );

    return syncFiles;
  }

  Future<GitHubRepoSyncStatus?> inspectGitHubSync({
    String? repoName,
    String branch = 'main',
    InstalledTheme? theme,
  }) async {
    final siteTitle = _content?.site.name ?? 'asan-studio-site';
    final localFiles = await buildGitHubSyncFiles(theme: theme);
    try {
      final status = await publishing.inspectGitHubSyncStatus(
        derivedRepoSlug: _cloudflareProjectName(siteTitle),
        repoNameOverride: repoName,
        branch: branch,
        localFiles: localFiles,
      );
      notifyListeners();
      return status;
    } catch (_) {
      notifyListeners();
      rethrow;
    }
  }

  /// Deterministic fingerprint of a backup snapshot (sorted paths + bytes),
  /// used to skip redundant writes when nothing changed since the last
  /// successful backup to the same destination.
  static String backupSnapshotFingerprint(Map<String, Uint8List> files) {
    final output = <int>[];
    final paths = files.keys.toList()..sort();
    for (final path in paths) {
      final bytes = files[path]!;
      output.addAll(utf8.encode(path));
      output.add(0);
      output.addAll(utf8.encode('${bytes.length}'));
      output.add(0);
      output.addAll(bytes);
      output.add(0);
    }
    return sha256.convert(output).toString();
  }

  void _rememberSuccessfulBackup({
    required Map<String, Uint8List> files,
    String? destination,
  }) {
    _lastSuccessfulBackupFingerprint = backupSnapshotFingerprint(files);
    final clean = destination?.trim() ?? '';
    _lastSuccessfulBackupDestination = clean.isNotEmpty ? clean : null;
  }

  /// Shared write path for manual backups and the automatic backup that
  /// follows a successful publish. Re-verifies the destination is a private
  /// repository with write access before any mutation (in
  /// [GitHubPagesPublisher.backupSourceAndData]) and keeps the #12 theme
  /// source protections intact.
  Future<CloudflarePublishResult> _pushBackupFilesToGitHub({
    required Map<String, Uint8List> files,
    required InstalledTheme theme,
    String? repoName,
    String branch = 'main',
    String? commitMessage,
  }) async {
    if (!publishing.hasGitHubToken) {
      throw const ApiException(
        'Sign in with GitHub to choose a private backup repository with write access.',
      );
    }
    final targetRepo = (repoName?.trim().isNotEmpty ?? false)
        ? repoName!.trim()
        : gitHubBackupRepositoryName;
    if (targetRepo == null || targetRepo.trim().isEmpty) {
      throw const ApiException(
        'Choose a private GitHub backup repository with write access first.',
      );
    }

    final siteTitle = _content?.site.name ?? 'asan-studio-site';
    final effectiveMsg =
        (commitMessage != null && commitMessage.trim().isNotEmpty)
        ? commitMessage.trim()
        : 'Update theme source & site data via Asan Studio';
    // When the backup destination is also the theme source repository,
    // theme source paths must never be overwritten or pruned by backup
    // writes. Known subdirectory imports map to exact source paths;
    // older imports without a recorded subdirectory protect both the
    // repository-root layout and the standard themes/<id>/ layout.
    Set<String>? protectedRepoPaths;
    final sourceRepository = theme.repository?.trim() ?? '';
    if (sourceRepository.isNotEmpty) {
      try {
        final normalizedSource = GitHubPagesPublisher.normalizeRepoReference(
          sourceRepository,
          defaultOwner: gitHubStatus?.username,
        );
        final normalizedDest = GitHubPagesPublisher.normalizeRepoReference(
          targetRepo,
          defaultOwner: gitHubStatus?.username,
        );
        if (normalizedSource.toLowerCase() == normalizedDest.toLowerCase()) {
          Map<String, Uint8List> bundleFiles = const {};
          try {
            bundleFiles = await readInstalledThemeFiles(theme.id);
          } catch (_) {}
          final relPaths = bundleFiles.isEmpty
              ? const {'theme.json'}
              : bundleFiles.keys.toSet();
          final sub = theme.sourceSubdirectory
              .trim()
              .replaceAll('\\', '/')
              .replaceAll(RegExp(r'^/+|/+$'), '');
          protectedRepoPaths = <String>{};
          for (final relPath in relPaths) {
            if (sub.isNotEmpty) {
              protectedRepoPaths.add('$sub/$relPath');
            } else {
              protectedRepoPaths.add(relPath);
              protectedRepoPaths.add('themes/${theme.id}/$relPath');
            }
          }
        }
      } catch (_) {
        protectedRepoPaths = null;
      }
    }
    final result = await publishing.backupGitHub(
      files: files,
      derivedRepoSlug: _cloudflareProjectName(siteTitle),
      repoNameOverride: targetRepo,
      branch: branch,
      commitMessage: effectiveMsg,
      pruneThemePrefix: 'themes/${theme.id}',
      protectedRepoPaths: protectedRepoPaths,
      onProgress: notifyListeners,
    );
    try {
      await publishing.inspectGitHubSyncStatus(
        derivedRepoSlug: _cloudflareProjectName(siteTitle),
        repoNameOverride: result.projectName ?? targetRepo,
        branch: branch,
        localFiles: files,
      );
    } catch (_) {}
    return result;
  }

  Future<CloudflarePublishResult> backupThemeAndDataToGitHub({
    InstalledTheme? theme,
    String? repoName,
    String branch = 'main',
    String? commitMessage,
  }) async {
    final targetTheme = theme ?? _selectedTheme;
    final backupFiles = await buildGitHubSyncFiles(theme: targetTheme);

    _busy = true;
    notifyListeners();
    try {
      final result = await _pushBackupFilesToGitHub(
        files: backupFiles,
        theme: targetTheme,
        repoName: repoName,
        branch: branch,
        commitMessage: commitMessage,
      );
      _rememberSuccessfulBackup(
        files: backupFiles,
        destination: result.projectName,
      );
      await _record('backup', 'GitHub (${result.projectName ?? 'repo'})');
      showMessage(
        result.message ??
            _l10n.tf('ai.themeBackupSuccess', {
              'repo': result.projectName ?? 'GitHub',
            }),
      );
      return result;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Captures the exact project snapshot that is about to be published so
  /// the post-publish backup (and any later retry) sends the same version,
  /// even if the content is edited afterwards. Capture failures never block
  /// the publish itself; they surface as a separate backup failure.
  Future<void> _capturePostPublishBackupSnapshot() async {
    _postPublishBackupResult = null;
    _postPublishBackupError = null;
    _postPublishBackupStatus = PostPublishBackupStatus.idle;
    _pendingPostPublishBackupCaptureError = null;
    _pendingPostPublishBackupTheme = _selectedTheme;
    try {
      _pendingPostPublishBackupFiles = await buildGitHubSyncFiles(
        theme: _selectedTheme,
      );
    } catch (e) {
      _pendingPostPublishBackupFiles = null;
      _pendingPostPublishBackupCaptureError = e.toString();
    }
  }

  /// Backs up the captured publish snapshot to the configured private
  /// GitHub destination. Never throws: a backup failure is reported through
  /// [postPublishBackupError] separately and never invalidates the already
  /// successful publish. The captured snapshot is retained on failure so
  /// [retryPostPublishBackup] can retry only the backup.
  Future<void> _backupAfterPublish() async {
    final captureError = _pendingPostPublishBackupCaptureError;
    if (captureError != null) {
      _postPublishBackupStatus = PostPublishBackupStatus.failed;
      _postPublishBackupError = captureError;
      _postPublishBackupResult = null;
      notifyListeners();
      return;
    }
    final files = _pendingPostPublishBackupFiles;
    if (files == null) return;
    final theme = _pendingPostPublishBackupTheme ?? _selectedTheme;
    final fingerprint = backupSnapshotFingerprint(files);
    final destination = gitHubBackupRepositoryName?.trim() ?? '';
    if (destination.isNotEmpty &&
        _lastSuccessfulBackupFingerprint == fingerprint &&
        (_lastSuccessfulBackupDestination ?? '').toLowerCase() ==
            destination.toLowerCase()) {
      _postPublishBackupResult = CloudflarePublishResult(
        url: 'https://github.com/$destination',
        verified: true,
        providerId: 'github-backup',
        projectName: destination,
        totalFiles: files.length,
        uploadedFiles: 0,
        unchangedFiles: files.length,
        message: _l10n.t('publish.backupAfterPublishUnchanged'),
      );
      _postPublishBackupError = null;
      _postPublishBackupStatus = PostPublishBackupStatus.unchanged;
      _pendingPostPublishBackupFiles = null;
      notifyListeners();
      return;
    }
    try {
      final result = await _pushBackupFilesToGitHub(files: files, theme: theme);
      _rememberSuccessfulBackup(files: files, destination: result.projectName);
      _postPublishBackupResult = result;
      _postPublishBackupError = null;
      _postPublishBackupStatus =
          (result.uploadedFiles ?? 0) == 0 && (result.deletedFiles ?? 0) == 0
          ? PostPublishBackupStatus.unchanged
          : PostPublishBackupStatus.succeeded;
      _pendingPostPublishBackupFiles = null;
      try {
        await _record('backup', 'GitHub (${result.projectName ?? 'repo'})');
      } catch (_) {}
    } catch (e) {
      _postPublishBackupStatus = PostPublishBackupStatus.failed;
      _postPublishBackupError = e.toString();
      _postPublishBackupResult = null;
      // Keep the publish result/error channel separate: the site publish
      // already succeeded, so a backup failure must not surface as a
      // publish error.
      publishing.clearError();
      // Keep _pendingPostPublishBackupFiles for retryPostPublishBackup.
    }
    notifyListeners();
  }

  /// Retries only the post-publish backup of the captured snapshot, without
  /// republishing the site.
  Future<void> retryPostPublishBackup() async {
    if (_busy ||
        _pendingPostPublishBackupFiles == null ||
        _postPublishBackupStatus != PostPublishBackupStatus.failed) {
      return;
    }
    await _runBusy(() async {
      _postPublishBackupError = null;
      _postPublishBackupStatus = PostPublishBackupStatus.idle;
      notifyListeners();
      await _backupAfterPublish();
    });
  }

  Future<GitHubPullResult> pullThemeAndDataFromGitHub({
    required String repoFullName,
    String? branch,
    bool includeContent = true,
    bool includeThemes = true,
  }) async {
    _busy = true;
    notifyListeners();
    try {
      await _cancelPendingDraftWrite();
      final pulled = await publishing.pullGitHub(
        repoFullName: repoFullName,
        branch: branch,
        onProgress: notifyListeners,
      );
      if (includeContent &&
          pulled.contentBundle == null &&
          (!includeThemes || pulled.themeBundles.isEmpty)) {
        throw ApiException(_l10n.t('github.pullEmptyError'));
      }
      await _applyRestoredPayload(
        contentBundle: includeContent ? pulled.contentBundle : null,
        backupManifest: pulled.backupManifest,
        restoredThemeFiles: includeThemes ? pulled.themeBundles : const {},
        applyContent: includeContent && pulled.contentBundle != null,
        applyThemes: includeThemes && pulled.themeBundles.isNotEmpty,
        activityLog: 'GitHub Pull (${pulled.repoFullName}@${pulled.branch})',
        successMessage: _l10n.tf('github.pullSuccess', {
          'repo': pulled.repoFullName,
          'branch': pulled.branch,
        }),
      );
      try {
        final localFiles = await buildGitHubSyncFiles();
        await publishing.inspectGitHubSyncStatus(
          derivedRepoSlug: _cloudflareProjectName(
            _content?.site.name ?? 'asan-studio-site',
          ),
          repoNameOverride: pulled.repoFullName,
          branch: pulled.branch,
          localFiles: localFiles,
        );
      } catch (_) {}
      return pulled;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<PageV2> createPageWithAi({
    required String prompt,
    bool generateImages = true,
    List<AiChatMessage>? chatHistory,
  }) async {
    final current = _content;
    if (current == null) {
      throw ApiException(_l10n.t('msg.contentNotLoaded'));
    }
    // AI context and section matching are scoped to the editing
    // language (issue #26 P3): paired variants share slugs across
    // languages, so matching must resolve (group, language) rather
    // than taking the first collection with a given slug.
    final aiLanguage = editingLanguage;
    final existingCols = current.collections
        .where(
          (c) =>
              resolveLanguageTag(c.language, current.site.defaultLanguage) ==
              aiLanguage,
        )
        .map((c) => {'name': c.name, 'slug': c.slug, 'kind': c.kind})
        .toList();
    final generated = await _aiService.generatePage(
      prompt: prompt,
      locale: _localeCode,
      existingCollections: existingCols,
      userEmail: _accountEmail,
      chatHistory: chatHistory,
    );

    final blocks = <PageBlockV2>[];
    final pendingRichBlocks = <RichTextBlockV2>[];

    void flushRichBlocks() {
      if (pendingRichBlocks.isEmpty) return;
      blocks.add(
        RichTextPageBlock(
          placementId: newUuid(),
          document: RichTextDocumentV2(blocks: List.of(pendingRichBlocks)),
        ),
      );
      pendingRichBlocks.clear();
    }

    for (final section in generated.sections) {
      if (section.kind == 'collectionView' &&
          section.collectionSlug.isNotEmpty) {
        final col = current.collections
            .where(
              (c) =>
                  resolveLanguageTag(
                            c.language,
                            current.site.defaultLanguage,
                          ) ==
                          aiLanguage &&
                      c.slug == section.collectionSlug ||
                  (resolveLanguageTag(
                            c.language,
                            current.site.defaultLanguage,
                          ) ==
                          aiLanguage &&
                      c.name.toLowerCase() ==
                          section.collectionSlug.toLowerCase()),
            )
            .firstOrNull;
        if (col != null) {
          flushRichBlocks();
          blocks.add(
            CollectionViewPageBlock(
              placementId: newUuid(),
              collectionId: col.id,
              view: col.listLayout == 'list' ? 'list' : 'grid',
              limit: 6,
            ),
          );
          continue;
        }
      }

      if (section.kind == 'image' && generateImages) {
        final imgPrompt = section.imagePrompt.isNotEmpty
            ? section.imagePrompt
            : '${generated.title} — ${section.heading}';
        if (imgPrompt.trim().isNotEmpty) {
          try {
            final art = await generateAiImage(prompt: imgPrompt);
            if (art.pngBytes != null && art.pngBytes!.isNotEmpty) {
              final media = await uploadImage(
                art.pngBytes!,
                alt: section.imageAlt.isNotEmpty ? section.imageAlt : art.alt,
              );
              flushRichBlocks();
              blocks.add(
                ImagePageBlock(
                  placementId: newUuid(),
                  media: media,
                  align: 'center',
                  size: 'large',
                ),
              );
              continue;
            }
          } catch (_) {
            // Skip failed optional image generation rather than blocking page creation.
          }
        }
      }

      if (section.heading.isNotEmpty) {
        pendingRichBlocks.add(
          RichFormattedBlock(
            type: 'heading',
            level: 2,
            size: 'normal',
            align: 'start',
            children: [RichTextNode(text: section.heading)],
          ),
        );
      }
      if (section.body.isNotEmpty) {
        for (final para in section.body.split(RegExp(r'\n\s*\n'))) {
          final clean = para.trim();
          if (clean.isNotEmpty) {
            pendingRichBlocks.add(
              RichFormattedBlock(
                type: 'paragraph',
                size: 'normal',
                align: 'start',
                children: [RichTextNode(text: clean)],
              ),
            );
          }
        }
      }
    }
    flushRichBlocks();
    if (blocks.isEmpty) {
      blocks.add(
        RichTextPageBlock(
          placementId: newUuid(),
          document: RichTextDocumentV2.empty(),
        ),
      );
    }

    var uniqueSlug = slugify(generated.slug);
    if (uniqueSlug.isEmpty) uniqueSlug = 'page-${current.pages.length + 1}';
    // AI-created records are site-default language (issue #26); slug
    // uniqueness is per language, so other-language variants may share it.
    final aiDefaultTag = current.site.defaultLanguage;
    if (current.pages.any(
          (p) =>
              p.slug == uniqueSlug &&
              resolveLanguageTag(p.language, aiDefaultTag) == aiDefaultTag,
        ) ||
        current.collections.any(
          (c) =>
              c.slug == uniqueSlug &&
              resolveLanguageTag(c.language, aiDefaultTag) == aiDefaultTag,
        )) {
      uniqueSlug = '$uniqueSlug-${current.pages.length + 1}';
    }

    final page = PageV2(
      id: newUuid(),
      slug: uniqueSlug,
      title: generated.title,
      published: generated.published,
      description: generated.seoDescription.isNotEmpty
          ? DescriptionV2(source: 'manual', value: generated.seoDescription)
          : const DescriptionV2(source: 'auto'),
      blocks: blocks,
    );

    _updateContent(current.copyWith(pages: [...current.pages, page]));
    await _record(
      'create',
      _l10n.tf('pages.activityCreate', {'title': page.title}),
    );
    showMessage(_l10n.tf('ai.pageSuccess', {'title': page.title}));
    return page;
  }

  Future<List<CollectionV2>> createOrImportCollectionsWithAi({
    required String mode,
    required String prompt,
    String rawInput = '',
    bool generateImages = false,
    List<AiChatMessage>? chatHistory,
  }) async {
    final current = _content;
    if (current == null) {
      throw ApiException(_l10n.t('msg.contentNotLoaded'));
    }
    final defs = await _aiService.generateCollections(
      mode: mode,
      prompt: prompt,
      rawInput: rawInput,
      locale: _localeCode,
      userEmail: _accountEmail,
      chatHistory: chatHistory,
    );

    var working = current;
    final createdCollections = <CollectionV2>[];
    var totalItems = 0;

    for (final def in defs) {
      final kind = def.kind == 'gallery' ? 'gallery' : 'content';
      final layout = kind == 'gallery'
          ? (def.listLayout == 'masonry' ? 'masonry' : 'grid')
          : (def.listLayout == 'list' ? 'list' : 'grid');

      var colSlug = slugify(def.slug);
      if (colSlug.isEmpty)
        colSlug = 'collection-${working.collections.length + 1}';
      final aiColDefaultTag = working.site.defaultLanguage;
      if (working.collections.any(
            (c) =>
                c.slug == colSlug &&
                resolveLanguageTag(c.language, aiColDefaultTag) ==
                    aiColDefaultTag,
          ) ||
          working.pages.any(
            (p) =>
                p.slug == colSlug &&
                resolveLanguageTag(p.language, aiColDefaultTag) ==
                    aiColDefaultTag,
          )) {
        colSlug = '$colSlug-${working.collections.length + 1}';
      }

      final created = ContentMutations.createCollection(
        working,
        name: def.name.isEmpty ? colSlug : def.name,
        slug: colSlug,
        kind: kind,
        layout: layout,
        loading: 'show-more',
      );
      working = created.content;
      var collection = created.collection;

      final tagField = collection.fields
          .where((f) => f.type == 'category')
          .firstOrNull;
      final galleryField = collection.fields
          .where((f) => f.type == 'gallery')
          .firstOrNull;
      final richField = collection.fields
          .where((f) => f.type == 'text' && f.format == 'rich')
          .firstOrNull;
      final plainField = collection.fields
          .where((f) => f.type == 'text' && f.format == 'plain')
          .firstOrNull;

      for (final tag in def.tags) {
        if (tagField != null && tag.isNotEmpty) {
          working = ContentMutations.addTagToCollection(
            working,
            collection.id,
            tagField.id,
            tag,
          );
        }
      }
      collection = working.collections.firstWhere((c) => c.id == collection.id);

      for (final itemDef in def.items) {
        final itemTitle = itemDef.title.isNotEmpty
            ? itemDef.title
            : itemDef.slug;
        for (final tag in itemDef.tags) {
          if (tagField != null && tag.isNotEmpty) {
            working = ContentMutations.addTagToCollection(
              working,
              collection.id,
              tagField.id,
              tag,
            );
          }
        }
        collection = working.collections.firstWhere(
          (c) => c.id == collection.id,
        );
        final updatedTagField = collection.fields
            .where((f) => f.type == 'category')
            .firstOrNull;

        final added = ContentMutations.createItem(
          working,
          collection.id,
          title: itemTitle,
        );
        working = added.content;
        var item = added.item;
        final values = Map<String, dynamic>.from(item.values);

        if (updatedTagField != null && itemDef.tags.isNotEmpty) {
          final tagIds = <String>[];
          for (final tagName in itemDef.tags) {
            final match = updatedTagField.categories
                .where((c) => c.name.toLowerCase() == tagName.toLowerCase())
                .firstOrNull;
            if (match != null) tagIds.add(match.id);
          }
          values[updatedTagField.id] = tagIds;
        }

        if (richField != null && itemDef.body.isNotEmpty) {
          final blocks = itemDef.body
              .split(RegExp(r'\n\s*\n'))
              .map((p) => p.trim())
              .where((p) => p.isNotEmpty)
              .map(
                (p) => RichFormattedBlock(
                  type: 'paragraph',
                  size: 'normal',
                  align: 'start',
                  children: [RichTextNode(text: p)],
                ),
              )
              .toList();
          values[richField.id] = RichTextDocumentV2(blocks: blocks).toJson();
        }
        if (plainField != null && itemDef.date.isNotEmpty) {
          values[plainField.id] = itemDef.date;
        }

        MediaRef? cover;
        if (generateImages) {
          final imgPrompt = itemDef.imagePrompt.isNotEmpty
              ? itemDef.imagePrompt
              : itemTitle;
          try {
            final art = await generateAiImage(prompt: imgPrompt);
            if (art.pngBytes != null && art.pngBytes!.isNotEmpty) {
              cover = await uploadImage(art.pngBytes!, alt: art.alt);
              if (galleryField != null) {
                values[galleryField.id] = [cover.toJson()];
              }
            }
          } catch (_) {}
        }

        item = item.copyWith(
          title: itemTitle,
          published: itemDef.published,
          coverImage: cover,
          description: itemDef.description.isNotEmpty
              ? DescriptionV2(source: 'manual', value: itemDef.description)
              : item.description,
          values: values,
        );
        working = ContentMutations.updateItem(working, item);
        totalItems++;
      }

      createdCollections.add(collection);
    }

    _updateContent(working);
    for (final c in createdCollections) {
      await _record(
        'create',
        _l10n.tf('collections.activityCreate', {'name': c.name}),
      );
    }
    showMessage(
      _l10n.tf('ai.collectionSuccess', {
        'collections': '${createdCollections.length}',
        'items': '$totalItems',
      }),
    );
    return createdCollections;
  }

  Future<void> publishCloudflareFallback({
    String environment = 'production',
  }) async {
    if (_busy || _saving || _content == null) return;
    final email = _accountEmail?.trim() ?? '';
    if (email.isEmpty) {
      showMessage(_l10n.t('account.requiredForPublish'), isError: true);
      return;
    }
    if (_dirty) {
      final ok = await saveContent(
        activityLabel: _l10n.t('msg.saveBeforePublish'),
      );
      if (!ok) return;
    }
    await _runBusy(() async {
      final files = await _prepareStaticFilesForPublish();
      await _capturePostPublishBackupSnapshot();
      final result = await _aiService.publishCloudflareFallback(
        googleEmail: email,
        siteName: _content!.site.name,
        environment: environment,
        files: files,
      );
      publishing.lastPublishResult = result;
      publishing.publishedUrlsByProvider['cloudflare-pages'] = result.url;
      if (publishing.selectedProviderId == 'cloudflare-pages') {
        publishing.publishedUrl = result.url;
      }
      await _record(
        'publish',
        '${_l10n.t('publish.providerCloudflare')} ($email)',
      );
      showMessage(result.message ?? _l10n.t('msg.cfPublishedVerified'));
      await _backupAfterPublish();
    });
  }

  Future<void> publishGitHubFallback({String branch = 'gh-pages'}) async {
    if (_busy || _saving || _content == null) return;
    final email = _accountEmail?.trim() ?? '';
    if (email.isEmpty) {
      showMessage(_l10n.t('account.requiredForPublish'), isError: true);
      return;
    }
    if (_dirty) {
      final ok = await saveContent(
        activityLabel: _l10n.t('msg.saveBeforePublish'),
      );
      if (!ok) return;
    }
    await _runBusy(() async {
      final files = await _prepareStaticFilesForPublish();
      await _capturePostPublishBackupSnapshot();
      final result = await _aiService.publishGitHubFallback(
        googleEmail: email,
        siteName: _content!.site.name,
        branch: branch,
        files: files,
      );
      publishing.lastPublishResult = result;
      publishing.publishedUrlsByProvider['github-pages'] = result.url;
      if (publishing.selectedProviderId == 'github-pages') {
        publishing.publishedUrl = result.url;
      }
      await _record('publish', '${_l10n.t('publish.providerGitHub')} ($email)');
      showMessage(result.message ?? _l10n.t('msg.ghPublished'));
      await _backupAfterPublish();
    });
  }

  void openSetupScreen() {
    if (_needsSetup) return;
    _needsSetup = true;
    notifyListeners();
  }

  void closeSetupScreen() {
    if (!_needsSetup || _content == null) return;
    _needsSetup = false;
    notifyListeners();
  }

  Future<bool> resetSiteData() async {
    Object? cacheCleanupError;
    var resetCompleted = false;
    await _runBusy(() async {
      await _cancelPendingDraftWrite();
      if (store is OfflineStore) {
        await (store as OfflineStore).clearOfflineContent();
      } else {
        await store.writeOfflineContent(ContentV2.empty());
        await store.writeDraft(null);
        await store.writePendingSync(false);
      }
      if (kIsWeb) {
        try {
          await clearProjectWebCacheEntries(mediaService.bundledAssets);
        } catch (error) {
          cacheCleanupError = error;
        }
      }
      _content = null;
      _savedSnapshot = null;
      _dirty = false;
      _buildContent = null;
      _buildThemeId = null;
      _buildFiles = null;
      _previewAvailable = false;
      publishing.setCloudflareBuildFiles({});
      _needsSetup = true;
      resetCompleted = cacheCleanupError == null;
      notifyListeners();
    });
    if (cacheCleanupError != null) {
      showMessage(_l10n.t('settings.deleteDataCacheFailed'), isError: true);
      return false;
    }
    return resetCompleted;
  }

  Future<bool> importThemeExampleData({
    String? githubRepo,
    String? language,
  }) async {
    bool success = false;
    await _runBusy(() async {
      final targetLang = language ?? _l10n.code;
      ContentV2? loadedSample;

      // 1. Try explicit or active theme GitHub repository
      final repoToTry = githubRepo?.trim().isNotEmpty == true
          ? githubRepo!.trim()
          : (_selectedTheme.repository?.trim().isNotEmpty == true
                ? _selectedTheme.repository!.trim()
                : null);

      final isOfficialStarter =
          repoToTry != null &&
          ThemeSampleService.isAsanStarterRepository(repoToTry);
      final activeRepo =
          repoToTry != null &&
          repoToTry.toLowerCase() == _selectedTheme.repository?.toLowerCase();
      final branch =
          activeRepo &&
              _selectedTheme.bundleUrl.startsWith('github://') &&
              _selectedTheme.bundleUrl.contains('@')
          ? _selectedTheme.bundleUrl.split('@').last
          : null;

      if (repoToTry != null) {
        try {
          final accessToken = await ThemeSampleService.readGitHubAccessToken();
          if (isOfficialStarter) {
            // Same bilingual merge as setup's initializeSite so Settings
            // and GitHub theme import produce exactly the setup content.
            // A null result means GitHub was unreachable; fall through to
            // the installed theme files below instead of failing.
            loadedSample = await ThemeSampleService.fetchAsanStarterSamples(
              repository: ThemeSampleService.asanStarterRepository,
              targetLang: targetLang,
              branch: branch ?? 'main',
              client: api is StudioApiClient
                  ? (api as StudioApiClient).httpClient
                  : null,
              accessToken: accessToken,
            );
          } else {
            // Explicit older content-only sources may provide a raw sample
            // without a theme bundle. Retain that compatible refresh path only
            // when it has no local media to resolve. Active theme imports must
            // use the exact selected ref's full snapshot.
            if (!activeRepo) {
              loadedSample = await ThemeSampleService.fetchSampleFromGitHub(
                repoFullName: repoToTry,
                targetLang: targetLang,
                client: api is StudioApiClient
                    ? (api as StudioApiClient).httpClient
                    : null,
                accessToken: accessToken,
                publisher: publishing.gitHub,
              );
            }
            if (activeRepo ||
                loadedSample == null ||
                MediaReferenceCollector.collectReferencedMedia(
                  loadedSample,
                  includeUnpublished: true,
                ).isNotEmpty) {
              String? resolvedRef;
              final fetched = await publishing.fetchGitHubRepoThemeFiles(
                repoFullName: repoToTry,
                branch: branch,
                subdirectory:
                    activeRepo && _selectedTheme.sourceSubdirectory.isNotEmpty
                    ? _selectedTheme.sourceSubdirectory
                    : null,
                onResolvedRef: (value) => resolvedRef = value,
              );
              final native = await RepositoryNativeSample.resolveValidated(
                fetched,
                onProgress: _showSampleMediaProgress,
              );
              final sample = native == null
                  ? ThemeSampleService.loadAllLanguageSamplesFromThemeFiles(
                      fetched,
                      targetLang: targetLang,
                    )
                  : ContentV2.fromJson(native.data);
              if (sample == null)
                throw ApiException(_l10n.t('msg.noExampleDataInRepo'));
              if (activeRepo) {
                if (api is! StudioApiClient)
                  throw const ApiException(
                    'Custom theme import is unavailable.',
                  );
                final themeId = _selectedTheme.id;
                await (api as StudioApiClient).importCustomThemeFiles(
                  fetched,
                  repository: repoToTry,
                  sourceRef: resolvedRef ?? branch,
                  sourceSubdirectory: _selectedTheme.sourceSubdirectory,
                  requireHugoEngine: true,
                  commitOverride: (theme, bundle) async {
                    if (theme.id != themeId)
                      throw const ApiException(
                        'Repository theme identity changed; import it as a new theme.',
                      );
                    await _commitRepositorySample(
                      sample,
                      native?.media ?? const {},
                      fetched,
                      theme,
                      themeBundle: bundle,
                    );
                  },
                );
              } else {
                final refs = MediaReferenceCollector.collectReferencedMedia(
                  sample,
                  includeUnpublished: true,
                );
                if (refs.any((src) => !src.startsWith('/media/')))
                  throw const ApiException(
                    'Theme-static assets require importing the matching theme first.',
                  );
                await _commitRepositorySample(
                  sample,
                  native?.media ?? const {},
                  fetched,
                  _selectedTheme,
                );
              }
              success = true;
              return;
            }
          }
        } catch (error) {
          showMessage(error.toString(), isError: true);
          return;
        }
      }

      if (repoToTry != null && loadedSample == null && !isOfficialStarter) {
        showMessage(_l10n.t('msg.noExampleDataInRepo'), isError: true);
        return;
      }

      // 2. Custom ZIP/theme samples use the exact installed bundle. Only the
      // official bundled starter may enter its established bilingual fallback.
      if (loadedSample == null && _selectedTheme.id.isNotEmpty) {
        final themeFiles = await readInstalledThemeFiles(_selectedTheme.id);
        if (_selectedTheme.id != bundledAsanStarterTheme.id) {
          final native = await RepositoryNativeSample.resolveValidated(
            themeFiles,
            onProgress: _showSampleMediaProgress,
            explicitSamplePath: _selectedTheme.sampleUrl,
          );
          final sample = native == null
              ? ThemeSampleService.loadAllLanguageSamplesFromThemeFiles(
                  themeFiles,
                  targetLang: targetLang,
                  explicitSamplePath: _selectedTheme.sampleUrl,
                )
              : ContentV2.fromJson(native.data);
          if (sample == null)
            throw ApiException(_l10n.t('msg.noExampleDataInRepo'));
          await _commitRepositorySample(
            sample,
            native?.media ?? const {},
            themeFiles,
            _selectedTheme,
          );
          success = true;
          return;
        }
        loadedSample = ThemeSampleService.loadAllLanguageSamplesFromThemeFiles(
          themeFiles,
          targetLang: targetLang,
          explicitSamplePath: _selectedTheme.sampleUrl,
        );
      }

      // 3. Fallback to bundled sample
      if (loadedSample == null) {
        if (_selectedTheme.id != bundledAsanStarterTheme.id ||
            repoToTry != null && !isOfficialStarter) {
          showMessage(_l10n.t('msg.noExampleDataInRepo'), isError: true);
          return;
        }
        loadedSample = await createPersonalSiteSample();
      }

      var sampleContent = loadedSample;
      if (targetLang == 'fa') {
        sampleContent = sampleContent.copyWith(
          site: sampleContent.site.copyWith(language: 'fa', direction: 'rtl'),
        );
      }

      await _cancelPendingDraftWrite();
      await store.writeOfflineContent(sampleContent);
      await store.writeDraft(null);
      await store.writePendingSync(false);
      _content = sampleContent;
      _savedSnapshot = sampleContent;
      _buildContent = null;
      _buildThemeId = null;
      success = true;
      notifyListeners();
    });
    return success;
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
