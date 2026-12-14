import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/interfaces/studio_interfaces.dart';
import '../services/api_client.dart';
import '../services/arvan_cloud_publisher.dart';
import '../services/ftp_publisher.dart';
import '../services/github_oauth_service.dart';
import '../services/github_pages_publisher.dart';

/// Coordinates destination selection, Hugo local static builds, and multi-host incremental deployments (SRP / DIP).
class PublishingController {
  static final RegExp validProjectNamePattern = RegExp(
    r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$',
  );

  static const List<PublishProviderInfo> defaultProviders = [
    PublishProviderInfo(
      id: 'cloudflare-pages',
      name: 'Cloudflare Pages',
      subtitle: 'Direct Hugo static output deployment on Cloudflare global edge',
      supported: true,
      status: 'active',
      supportsAlternativePath: true,
      notes: [
        'Connect via OAuth, API Token, or Google username managed fallback.',
      ],
    ),
    PublishProviderInfo(
      id: 'github-pages',
      name: 'GitHub Pages',
      subtitle: 'Automatic repository setup and incremental deployment to github.io',
      supported: true,
      status: 'active',
      supportsAlternativePath: true,
      notes: [
        'Only added/modified files are uploaded and deleted files are cleaned incrementally.',
      ],
    ),
    PublishProviderInfo(
      id: 'arvan-cloud',
      name: 'ArvanCloud Object Storage',
      subtitle: 'Automatic bucket sync with static website hosting enabled',
      supported: true,
      status: 'active',
      supportsAlternativePath: true,
      notes: [
        'Requests signed locally on device with SHA-256 incremental diffing.',
      ],
    ),
    PublishProviderInfo(
      id: 'ftp',
      name: 'FTP / FTPS',
      subtitle: 'Direct incremental sync to shared hosting or private server',
      supported: true,
      status: 'active',
      supportsAlternativePath: true,
      notes: [
        'Compares files using remote SHA-256 manifest and uploads deltas only.',
      ],
    ),
  ];

  static List<PublishProviderInfo> localizedProviders(StudioLocalizations l10n) {
    return [
      PublishProviderInfo(
        id: 'cloudflare-pages',
        name: l10n.t('publish.providerCloudflare'),
        subtitle: l10n.t('publish.subtitle'),
        supported: true,
        status: 'active',
        supportsAlternativePath: true,
        notes: defaultProviders[0].notes,
      ),
      PublishProviderInfo(
        id: 'github-pages',
        name: l10n.t('publish.providerGitHub'),
        subtitle: defaultProviders[1].subtitle,
        supported: true,
        status: 'active',
        supportsAlternativePath: true,
        notes: defaultProviders[1].notes,
      ),
      PublishProviderInfo(
        id: 'arvan-cloud',
        name: l10n.t('publish.providerArvan'),
        subtitle: defaultProviders[2].subtitle,
        supported: true,
        status: 'active',
        supportsAlternativePath: true,
        notes: defaultProviders[2].notes,
      ),
      PublishProviderInfo(
        id: 'ftp',
        name: l10n.t('publish.providerFtp'),
        subtitle: defaultProviders[3].subtitle,
        supported: true,
        status: 'active',
        supportsAlternativePath: true,
        notes: defaultProviders[3].notes,
      ),
    ];
  }

  static const _publishedUrlPrefPrefix = 'studio-published-url-';

  final PublishingApiGateway api;
  final GitHubPagesPublisher gitHub;
  final GitHubOAuthService gitHubOAuth;
  final ArvanCloudPublisher arvan;
  final FtpPublisher ftp;

  List<PublishProviderInfo> providers = defaultProviders;
  String selectedProviderId = 'cloudflare-pages';
  CloudflareStatus? cloudflareStatus;
  GitHubPagesStatus? gitHubStatus;
  GitHubOAuthStatus? gitHubOAuthStatus;
  GitHubRepoSyncStatus? gitHubSyncStatus;
  ArvanCloudStatus? arvanStatus;
  FtpStatus? ftpStatus;
  List<CloudflareProject> cloudflareProjects = const [];
  CloudflarePublishResult? lastPublishResult;
  String? publishedUrl;
  final Map<String, String> publishedUrlsByProvider = {};
  String? localBuildDir;
  String? progressMessage;
  String? lastError;
  String? lastFailedAction;
  bool hasPendingCloudflareAuth = false;
  bool hasPendingGitHubAuth = false;
  bool _hasBuildFiles = false;

  PublishingController({
    required this.api,
    GitHubPagesPublisher? gitHub,
    GitHubOAuthService? gitHubOAuth,
    ArvanCloudPublisher? arvan,
    FtpPublisher? ftp,
  }) : gitHub = gitHub ?? GitHubPagesPublisher(),
       gitHubOAuth = gitHubOAuth ?? GitHubOAuthService(),
       arvan = arvan ?? ArvanCloudPublisher(),
       ftp = ftp ?? FtpPublisher();

  static bool isValidProjectName(String name) =>
      validProjectNamePattern.hasMatch(name.trim());

  static String normalizeCloudflareProjectName(
    String raw, {
    String? fallbackSeed,
  }) {
    var name = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    if (name.length > 63) name = name.substring(0, 63);
    name = name.replaceAll(RegExp(r'^-+|-+$'), '');
    if (name.isNotEmpty) return name;
    final seed = (fallbackSeed != null && fallbackSeed.isNotEmpty)
        ? fallbackSeed
        : raw;
    final suffix = sha256
        .convert(utf8.encode(seed))
        .toString()
        .substring(0, 10);
    return 'site-$suffix';
  }

  Stream<String> get cloudflareIncomingCallbacks =>
      api.cloudflareIncomingCallbacks;
  Stream<String> get gitHubIncomingCallbacks =>
      gitHubOAuth.incomingCallbacks;

  String? publishedUrlFor(String providerId) =>
      publishedUrlsByProvider[providerId];

  bool get isCloudflareConnected => cloudflareStatus?.authenticated == true;
  bool get hasSelectedAccount => (cloudflareStatus?.accountId ?? '').isNotEmpty;
  bool get hasSelectedProject =>
      (cloudflareStatus?.projectName ?? '').isNotEmpty;
  bool get isGitHubConnected => gitHubStatus?.connected == true;
  bool get isArvanConnected => arvanStatus?.connected == true;
  bool get isFtpConfigured => ftpStatus?.configured == true;

  bool canPublish({
    required bool previewAvailable,
    required bool busy,
    required bool dirty,
  }) {
    return selectedProviderId == 'cloudflare-pages' &&
        isCloudflareConnected &&
        hasSelectedAccount &&
        hasSelectedProject &&
        _hasBuildFiles &&
        previewAvailable &&
        !busy &&
        !dirty;
  }

  void clearError() {
    lastError = null;
    lastFailedAction = null;
  }

  bool selectProvider(String providerId) {
    final target = providers.where((p) => p.id == providerId).firstOrNull;
    if (target == null || !target.supported) {
      return false;
    }
    selectedProviderId = target.id;
    publishedUrl = publishedUrlsByProvider[target.id];
    clearError();
    return true;
  }

  Future<void> _loadPersistedPublishedUrls() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final provider in providers) {
        final saved = prefs.getString('$_publishedUrlPrefPrefix${provider.id}');
        if (saved != null && saved.trim().isNotEmpty) {
          publishedUrlsByProvider[provider.id] = saved.trim();
        }
      }
      publishedUrl = publishedUrlsByProvider[selectedProviderId];
    } catch (_) {}
  }

  Future<void> _savePublishedUrl(String providerId, String url) async {
    final clean = url.trim();
    if (clean.isEmpty) return;
    publishedUrlsByProvider[providerId] = clean;
    if (selectedProviderId == providerId) {
      publishedUrl = clean;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_publishedUrlPrefPrefix$providerId', clean);
    } catch (_) {}
  }

  Future<void> _clearPublishedUrl(String providerId) async {
    publishedUrlsByProvider.remove(providerId);
    if (selectedProviderId == providerId) {
      publishedUrl = null;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_publishedUrlPrefPrefix$providerId');
    } catch (_) {}
  }

  Future<void> _refreshPendingAuthFlag() async {
    if (isCloudflareConnected) {
      hasPendingCloudflareAuth = false;
      return;
    }
    try {
      hasPendingCloudflareAuth = await api.hasPendingCloudflareAuth();
    } catch (_) {
      hasPendingCloudflareAuth = false;
    }
  }

  Future<void> _refreshPendingGitHubAuthFlag() async {
    if (isGitHubConnected) {
      hasPendingGitHubAuth = false;
      return;
    }
    try {
      hasPendingGitHubAuth = await gitHubOAuth.hasPendingAuthorization();
    } catch (_) {
      hasPendingGitHubAuth = false;
    }
  }

  Future<void> loadAllHostStates() async {
    await _loadPersistedPublishedUrls();
    try {
      await loadGitHubState();
    } catch (_) {}
    try {
      arvanStatus = await arvan.loadStatus();
    } catch (_) {}
    try {
      ftpStatus = await ftp.loadStatus();
    } catch (_) {}
    await loadCloudflareState();
  }

  Future<void> loadGitHubState() async {
    try {
      gitHubOAuthStatus = await gitHubOAuth.getStatus();
    } catch (_) {}
    try {
      gitHubStatus = await gitHub.loadStatus();
      if (gitHubStatus?.connected != true) {
        final completed = await gitHubOAuth.completePendingAuthorization();
        if (completed != null) {
          gitHubStatus = await gitHub.connect(
            token: completed.accessToken,
            authMode: 'oauth',
          );
          hasPendingGitHubAuth = false;
          return;
        }
        await _refreshPendingGitHubAuthFlag();
      } else {
        hasPendingGitHubAuth = false;
      }
    } catch (e) {
      await _refreshPendingGitHubAuthFlag();
      rethrow;
    }
  }

  Future<void> loadGitHubOAuthStatus() async {
    try {
      gitHubOAuthStatus = await gitHubOAuth.getStatus();
    } catch (_) {}
    await _refreshPendingGitHubAuthFlag();
  }

  Future<void> loadCloudflareState() async {
    clearError();
    try {
      cloudflareStatus = await api.getCloudflareStatus();
      if (cloudflareStatus?.authenticated == true) {
        hasPendingCloudflareAuth = false;
        cloudflareProjects = await api.getCloudflareProjects();
      } else {
        cloudflareProjects = const [];
        await _refreshPendingAuthFlag();
      }
    } catch (e) {
      if (e is ApiException && e.statusCode == 401) {
        cloudflareStatus = const CloudflareStatus(
          authenticated: false,
          connectionState: 'disconnected',
        );
        cloudflareProjects = const [];
        await _refreshPendingAuthFlag();
      }
      lastError = e.toString();
      lastFailedAction = 'refresh';
      rethrow;
    }
  }

  Future<void> connectCloudflare() async {
    clearError();
    progressMessage = 'Opening secure Cloudflare login in browser...';
    try {
      await api.connectCloudflare();
      await loadCloudflareState();
      if (cloudflareStatus?.authenticated != true) {
        throw const ApiException(
          'Login returned, but no active Cloudflare account was verified.',
        );
      }
      hasPendingCloudflareAuth = false;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction ??= 'connect';
      await _refreshPendingAuthFlag();
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<void> connectCloudflareWithToken(String token) async {
    clearError();
    progressMessage = 'Verifying token and connecting to Cloudflare...';
    try {
      await api.connectCloudflareWithToken(token);
      await loadCloudflareState();
      if (cloudflareStatus?.authenticated != true) {
        throw const ApiException(
          'Token verified, but no active Cloudflare account was found.',
        );
      }
      hasPendingCloudflareAuth = false;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'connect_token';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<void> completeCloudflareCallback(String callbackUrl) async {
    clearError();
    progressMessage = 'Completing Cloudflare verification...';
    try {
      await api.completeCloudflareCallback(callbackUrl);
      await loadCloudflareState();
      if (cloudflareStatus?.authenticated != true) {
        throw const ApiException(
          'Callback verified, but no active Cloudflare account was confirmed.',
        );
      }
      hasPendingCloudflareAuth = false;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'connect';
      await _refreshPendingAuthFlag();
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<void> cancelPendingCloudflareAuth() async {
    await api.cancelPendingCloudflareAuth();
    hasPendingCloudflareAuth = false;
    clearError();
  }

  Future<void> disconnectCloudflare() async {
    clearError();
    progressMessage = 'Disconnecting Cloudflare account...';
    try {
      await api.disconnectCloudflare();
      cloudflareStatus = const CloudflareStatus(
        authenticated: false,
        accounts: [],
        connectionState: 'disconnected',
      );
      cloudflareProjects = const [];
      hasPendingCloudflareAuth = false;
      if (lastPublishResult?.providerId == 'cloudflare-pages' ||
          lastPublishResult?.providerId == null) {
        lastPublishResult = null;
      }
      await _clearPublishedUrl('cloudflare-pages');
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'disconnect';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<void> selectCloudflareAccount(String accountId) async {
    clearError();
    progressMessage = 'Selecting Cloudflare account...';
    try {
      await api.selectCloudflareAccount(accountId);
      await loadCloudflareState();
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'refresh';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<void> selectCloudflareProject(String projectName) async {
    clearError();
    progressMessage = 'Selecting Cloudflare Pages project...';
    try {
      await api.selectCloudflareProject(projectName);
      await loadCloudflareState();
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'refresh';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<void> createCloudflareProject(String projectName) async {
    final normalized = projectName.trim();
    if (!isValidProjectName(normalized)) {
      const err = ApiException(
        'Project name may only contain lowercase letters, digits, and hyphens.',
      );
      lastError = err.message;
      lastFailedAction = 'create_project';
      throw err;
    }
    clearError();
    progressMessage = 'Creating project on Cloudflare Pages...';
    try {
      await api.createCloudflareProject(normalized);
      await loadCloudflareState();
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'create_project';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  static bool _isProjectNameConflict(ApiException error) {
    if (error.statusCode == 409) return true;
    final lower = error.message.toLowerCase();
    return lower.contains('already exists') ||
        lower.contains('already taken') ||
        lower.contains('in use') ||
        lower.contains('subdomain');
  }

  String _scopedFallbackProjectName(String baseName) {
    final accountId = cloudflareStatus?.accountId ?? 'studio';
    final suffix = sha256
        .convert(utf8.encode('$accountId:$baseName'))
        .toString()
        .substring(0, 6);
    final maxPrefixLen = 63 - 1 - suffix.length;
    var prefix = baseName.length > maxPrefixLen
        ? baseName.substring(0, maxPrefixLen)
        : baseName;
    prefix = prefix.replaceAll(RegExp(r'-+$'), '');
    if (prefix.isEmpty) return 'site-$suffix';
    return '$prefix-$suffix';
  }

  Future<void> useCloudflareProject(String name) async {
    if (cloudflareStatus?.projectName == name) return;
    final projects = await api.getCloudflareProjects();
    if (projects.any((project) => project.name == name)) {
      await selectCloudflareProject(name);
      return;
    }
    final existing = await api.findCloudflareProject(name);
    if (existing != null) {
      await selectCloudflareProject(existing.name);
      return;
    }
    try {
      await _createCloudflareProjectForPublish(name);
    } on ApiException catch (e) {
      if (!_isProjectNameConflict(e)) rethrow;
      final existingInAccount = await api.findCloudflareProject(name);
      if (existingInAccount != null) {
        await selectCloudflareProject(existingInAccount.name);
        return;
      }
      final fallback = _scopedFallbackProjectName(name);
      if (projects.any((project) => project.name == fallback)) {
        await selectCloudflareProject(fallback);
        return;
      }
      final existingFallback = await api.findCloudflareProject(fallback);
      if (existingFallback != null) {
        await selectCloudflareProject(existingFallback.name);
        return;
      }
      await _createCloudflareProjectForPublish(fallback);
    }
  }

  Future<void> _createCloudflareProjectForPublish(String name) async {
    try {
      await createCloudflareProject(name);
    } on ApiException catch (error) {
      final status = error.statusCode;
      if (status == null || status < 500 || status >= 600) rethrow;
      await Future<void>.delayed(const Duration(seconds: 1));
      // Cloudflare may have created the project before returning a server error.
      final existing = await api.findCloudflareProject(name);
      if (existing != null) {
        await selectCloudflareProject(existing.name);
      } else {
        await createCloudflareProject(name);
      }
    }
  }

  void setCloudflareBuildFiles(Map<String, Uint8List> files) {
    api.setCloudflareBuildFiles(files);
    _hasBuildFiles = files.isNotEmpty;
  }

  Future<CloudflarePublishResult> publishCloudflare(
    String environment, {
    void Function()? onProgress,
  }) async {
    clearError();
    progressMessage = environment == 'production'
        ? 'Checking output, uploading changed files, and publishing Production...'
        : 'Checking output, uploading changed files, and publishing Preview...';
    try {
      final result = await api.publishCloudflare(
        environment,
        onProgress: (message) {
          progressMessage = message;
          onProgress?.call();
        },
      );
      lastPublishResult = result;
      await _savePublishedUrl('cloudflare-pages', result.url);
      return result;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = environment == 'production'
          ? 'publish_production'
          : 'publish_preview';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  bool get hasGitHubToken => gitHub.hasToken;
  String? get gitHubBackupRepositoryName => gitHub.backupRepositoryName;
  bool get gitHubOAuthConfigured => gitHubOAuthStatus?.configured == true;
  String? get gitHubOAuthCallbackUrl => gitHubOAuthStatus?.callbackUrl;

  Future<GitHubPagesStatus> connectGitHubWithOAuth({
    String? repoName,
    String? branch,
    GitHubDeviceAuthorizationPrompt? onDeviceAuthorization,
  }) async {
    clearError();
    progressMessage = 'Opening GitHub sign-in...';
    try {
      final result = await gitHubOAuth.connect(
        onDeviceAuthorization: onDeviceAuthorization,
      );
      gitHubStatus = await gitHub.connect(
        token: result.accessToken,
        tokenPair: result.tokenPair,
        repoName: repoName,
        branch: branch,
        authMode: 'oauth',
      );
      hasPendingGitHubAuth = false;
      return gitHubStatus!;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'connect_github_oauth';
      await _refreshPendingGitHubAuthFlag();
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<GitHubPagesStatus> completeGitHubCallback(
    String callbackUrl, {
    String? repoName,
    String? branch,
  }) async {
    clearError();
    progressMessage = 'Completing GitHub verification...';
    try {
      final result =
          await gitHubOAuth.completeAuthorizationWithCallback(callbackUrl);
      gitHubStatus = await gitHub.connect(
        token: result.accessToken,
        tokenPair: result.tokenPair,
        repoName: repoName,
        branch: branch,
        authMode: 'oauth',
      );
      hasPendingGitHubAuth = false;
      return gitHubStatus!;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'connect_github_oauth';
      await _refreshPendingGitHubAuthFlag();
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<void> cancelPendingGitHubAuth() async {
    await gitHubOAuth.cancelPendingAuthorization();
    hasPendingGitHubAuth = false;
    clearError();
  }

  Future<GitHubPagesStatus> selectGitHubRepository(String repoName) async {
    clearError();
    gitHubStatus = await gitHub.selectRepository(repoName);
    return gitHubStatus!;
  }

  Future<GitHubRepoSummary> createGitHubRepository({
    required String repoName,
    bool isPrivate = false,
  }) async {
    clearError();
    progressMessage = 'Creating GitHub repository...';
    try {
      final created = await gitHub.createRepository(
        repoName: repoName,
        isPrivate: isPrivate,
      );
      gitHubStatus = await gitHub.loadStatus();
      return created;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'create_github_repo';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<GitHubPagesStatus> connectGitHubByUsername({
    required String username,
    String? repoName,
    String? branch,
  }) async {
    clearError();
    progressMessage = 'Verifying GitHub username...';
    try {
      gitHubStatus = await gitHub.connectWithUsername(
        username: username,
        repoName: repoName,
        branch: branch,
      );
      return gitHubStatus!;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'connect_github';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<GitHubPagesStatus> connectGitHub({
    required String token,
    String? repoName,
    String? branch,
  }) async {
    clearError();
    progressMessage = 'Verifying and connecting GitHub account...';
    try {
      gitHubStatus = await gitHub.connect(
        token: token,
        repoName: repoName,
        branch: branch,
        authMode: 'token',
      );
      return gitHubStatus!;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'connect_github';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<void> disconnectGitHub() async {
    clearError();
    progressMessage = 'Disconnecting GitHub account...';
    try {
      await gitHub.disconnect();
      await gitHubOAuth.cancelPendingAuthorization();
      hasPendingGitHubAuth = false;
      gitHubStatus = await gitHub.loadStatus();
      gitHubSyncStatus = null;
      if (lastPublishResult?.providerId == 'github-pages') {
        lastPublishResult = null;
      }
      await _clearPublishedUrl('github-pages');
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'disconnect_github';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<CloudflarePublishResult> publishGitHub({
    required Map<String, Uint8List> files,
    required String derivedRepoSlug,
    String? repoNameOverride,
    String branch = 'gh-pages',
    void Function()? onProgress,
  }) async {
    clearError();
    progressMessage = 'Syncing changed files to GitHub Pages...';
    try {
      final result = await gitHub.publish(
        rawFiles: files,
        derivedRepoSlug: derivedRepoSlug,
        repoNameOverride: repoNameOverride,
        branch: branch,
        onProgress: (message) {
          progressMessage = message;
          onProgress?.call();
        },
      );
      gitHubStatus = await gitHub.loadStatus();
      lastPublishResult = result;
      await _savePublishedUrl('github-pages', result.url);
      return result;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'publish_github';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<GitHubRepoSyncStatus> inspectGitHubSyncStatus({
    required String derivedRepoSlug,
    String? repoNameOverride,
    String branch = 'main',
    Map<String, Uint8List>? localFiles,
  }) async {
    clearError();
    try {
      gitHubSyncStatus = await gitHub.inspectRepoSyncStatus(
        derivedRepoSlug: derivedRepoSlug,
        repoNameOverride: repoNameOverride,
        branch: branch,
        localFiles: localFiles,
      );
      return gitHubSyncStatus!;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'inspect_github_sync';
      rethrow;
    }
  }

  Future<CloudflarePublishResult> backupGitHub({
    required Map<String, Uint8List> files,
    required String derivedRepoSlug,
    String? repoNameOverride,
    String branch = 'main',
    String commitMessage = 'Back up theme source & CMS data via Asan Studio',
    String? pruneThemePrefix,
    Set<String>? protectedRepoPaths,
    void Function()? onProgress,
  }) async {
    clearError();
    progressMessage = 'Pushing theme source and data to GitHub...';
    try {
      final result = await gitHub.backupSourceAndData(
        files: files,
        derivedRepoSlug: derivedRepoSlug,
        repoNameOverride: repoNameOverride,
        branch: branch,
        commitMessage: commitMessage,
        pruneThemePrefix: pruneThemePrefix,
        protectedRepoPaths: protectedRepoPaths,
        onProgress: (message) {
          progressMessage = message;
          onProgress?.call();
        },
      );
      gitHubStatus = await gitHub.loadStatus();
      return result;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'backup_github';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<GitHubPullResult> pullGitHub({
    required String repoFullName,
    String? branch,
    void Function()? onProgress,
  }) async {
    clearError();
    progressMessage = 'Pulling theme source and site data from GitHub...';
    try {
      final result = await gitHub.pullSourceAndData(
        repoFullName: repoFullName,
        branch: branch,
        onProgress: (message) {
          progressMessage = message;
          onProgress?.call();
        },
      );
      gitHubStatus = await gitHub.loadStatus();
      return result;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'pull_github';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<List<GitHubRepoSummary>> listGitHubRepositories() =>
      gitHub.listUserRepositories();

  Future<GitHubRepoSummary> verifyGitHubBackupRepository(String repoName) =>
      gitHub.verifyPrivateWritableRepository(repoName);

  Future<GitHubPagesStatus> selectGitHubBackupRepository(String repoName) async {
    clearError();
    try {
      gitHubStatus = await gitHub.selectBackupRepository(repoName);
      return gitHubStatus!;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'select_github_backup_repo';
      rethrow;
    }
  }

  Future<List<GitHubRepoSummary>> listGitHubRepositoriesForUser(
    String username,
  ) => gitHub.listRepositoriesForUser(username);

  Future<Map<String, Uint8List>> fetchGitHubRepoThemeFiles({
    required String repoFullName,
    String? branch,
    String? subdirectory,
    bool requireAuth = false,
  }) =>
      gitHub.fetchRepoThemeFiles(
        repoFullName: repoFullName,
        branch: branch,
        subdirectory: subdirectory,
        requireAuth: requireAuth,
      );

  Future<ArvanCloudStatus> connectArvan({
    required String accessKey,
    required String secretKey,
    String? bucketName,
    String? region,
    String? endpoint,
  }) async {
    clearError();
    progressMessage = 'Verifying ArvanCloud credentials...';
    try {
      arvanStatus = await arvan.connect(
        accessKey: accessKey,
        secretKey: secretKey,
        bucketName: bucketName,
        region: region,
        endpoint: endpoint,
      );
      return arvanStatus!;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'connect_arvan';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<void> disconnectArvan() async {
    clearError();
    progressMessage = 'Disconnecting ArvanCloud...';
    try {
      await arvan.disconnect();
      arvanStatus = await arvan.loadStatus();
      if (lastPublishResult?.providerId == 'arvan-cloud') {
        lastPublishResult = null;
      }
      await _clearPublishedUrl('arvan-cloud');
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'disconnect_arvan';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<CloudflarePublishResult> publishArvan({
    required Map<String, Uint8List> files,
    required String derivedBucketSlug,
    String? bucketNameOverride,
    String? regionOverride,
    String? endpointOverride,
    void Function()? onProgress,
  }) async {
    clearError();
    progressMessage = 'Uploading changed files to ArvanCloud...';
    try {
      final result = await arvan.publish(
        rawFiles: files,
        derivedBucketSlug: derivedBucketSlug,
        bucketNameOverride: bucketNameOverride,
        regionOverride: regionOverride,
        endpointOverride: endpointOverride,
        onProgress: (message) {
          progressMessage = message;
          onProgress?.call();
        },
      );
      arvanStatus = await arvan.loadStatus();
      lastPublishResult = result;
      await _savePublishedUrl('arvan-cloud', result.url);
      return result;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'publish_arvan';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<FtpStatus> connectFtp(FtpCredentials creds) async {
    clearError();
    progressMessage = 'Testing FTP connection...';
    try {
      ftpStatus = await ftp.saveAndTestConnection(creds);
      return ftpStatus!;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'connect_ftp';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<void> disconnectFtp() async {
    clearError();
    progressMessage = 'Clearing FTP credentials...';
    try {
      await ftp.disconnect();
      ftpStatus = await ftp.loadStatus();
      if (lastPublishResult?.providerId == 'ftp') {
        lastPublishResult = null;
      }
      await _clearPublishedUrl('ftp');
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'disconnect_ftp';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }

  Future<CloudflarePublishResult> publishFtp({
    required Map<String, Uint8List> files,
    FtpCredentials? overrideCredentials,
    void Function()? onProgress,
  }) async {
    clearError();
    progressMessage = 'Syncing changed files via FTP...';
    try {
      final result = await ftp.publish(
        rawFiles: files,
        overrideCredentials: overrideCredentials,
        onProgress: (message) {
          progressMessage = message;
          onProgress?.call();
        },
      );
      ftpStatus = await ftp.loadStatus();
      lastPublishResult = result;
      await _savePublishedUrl('ftp', result.url);
      return result;
    } catch (e) {
      lastError = e.toString();
      lastFailedAction = 'publish_ftp';
      rethrow;
    } finally {
      progressMessage = null;
    }
  }
}
