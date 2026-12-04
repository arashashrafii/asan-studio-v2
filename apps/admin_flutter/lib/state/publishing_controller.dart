import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/interfaces/studio_interfaces.dart';
import '../services/api_client.dart';
import '../services/arvan_cloud_publisher.dart';
import '../services/ftp_publisher.dart';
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
      subtitle: 'انتشار مستقیم خروجی استاتیک Hugo روی شبکهٔ جهانی Cloudflare',
      supported: true,
      status: 'active',
      supportsAlternativePath: true,
      notes: [
        'ورود با OAuth یا توکن API؛ ذخیرهٔ امن در Android Keystore و حافظهٔ تب در Web.',
      ],
    ),
    PublishProviderInfo(
      id: 'github-pages',
      name: 'GitHub Pages',
      subtitle: 'ساخت خودکار مخزن و انتشار افزایشی روی github.io',
      supported: true,
      status: 'active',
      supportsAlternativePath: true,
      notes: [
        'در هر انتشار فقط فایل‌های جدید یا تغییریافته ارسال و فایل‌های حذف‌شده پاک می‌شوند.',
      ],
    ),
    PublishProviderInfo(
      id: 'arvan-cloud',
      name: 'ابر آروان',
      subtitle: 'انتشار خودکار در فضای ابری آروان با فعال‌سازی میزبانی وب',
      supported: true,
      status: 'active',
      supportsAlternativePath: true,
      notes: [
        'امضای درخواست در دستگاه و ارسال افزایشی فقط برای فایل‌های تغییریافته.',
      ],
    ),
    PublishProviderInfo(
      id: 'ftp',
      name: 'FTP / FTPS',
      subtitle: 'انتشار مستقیم افزایشی روی هاست اشتراکی یا سرور اختصاصی',
      supported: true,
      status: 'active',
      supportsAlternativePath: true,
      notes: [
        'مقایسهٔ فایل‌ها با مانیفست SHA-256 و همگام‌سازی فقط تغییرات.',
      ],
    ),
  ];

  static const _publishedUrlPrefPrefix = 'studio-published-url-';

  final PublishingApiGateway api;
  final GitHubPagesPublisher gitHub;
  final ArvanCloudPublisher arvan;
  final FtpPublisher ftp;

  List<PublishProviderInfo> providers = defaultProviders;
  String selectedProviderId = 'cloudflare-pages';
  CloudflareStatus? cloudflareStatus;
  GitHubPagesStatus? gitHubStatus;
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
  bool _hasBuildFiles = false;

  PublishingController({
    required this.api,
    GitHubPagesPublisher? gitHub,
    ArvanCloudPublisher? arvan,
    FtpPublisher? ftp,
  }) : gitHub = gitHub ?? GitHubPagesPublisher(),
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

  Future<void> loadAllHostStates() async {
    await _loadPersistedPublishedUrls();
    try {
      gitHubStatus = await gitHub.loadStatus();
    } catch (_) {}
    try {
      arvanStatus = await arvan.loadStatus();
    } catch (_) {}
    try {
      ftpStatus = await ftp.loadStatus();
    } catch (_) {}
    await loadCloudflareState();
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
    progressMessage = 'در حال ورود امن به Cloudflare در مرورگر سیستم...';
    try {
      await api.connectCloudflare();
      await loadCloudflareState();
      if (cloudflareStatus?.authenticated != true) {
        throw const ApiException(
          'بازگشت از ورود انجام شد اما حساب فعالی در Cloudflare تأیید نشد. دوباره تلاش کنید.',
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
    progressMessage = 'در حال بررسی توکن و اتصال به Cloudflare...';
    try {
      await api.connectCloudflareWithToken(token);
      await loadCloudflareState();
      if (cloudflareStatus?.authenticated != true) {
        throw const ApiException(
          'توکن بررسی شد اما حساب فعالی در Cloudflare تأیید نشد.',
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
    progressMessage = 'در حال تأیید و تکمیل اتصال Cloudflare...';
    try {
      await api.completeCloudflareCallback(callbackUrl);
      await loadCloudflareState();
      if (cloudflareStatus?.authenticated != true) {
        throw const ApiException(
          'نشانی بازگشت بررسی شد اما حساب فعالی در Cloudflare تأیید نشد.',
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
    progressMessage = 'در حال قطع اتصال حساب Cloudflare...';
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
    progressMessage = 'در حال انتخاب حساب Cloudflare...';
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
    progressMessage = 'در حال ثبت پروژه مقصد...';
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
        'نام پروژه باید فقط شامل حروف کوچک انگلیسی، عدد و خط تیره باشد.',
      );
      lastError = err.message;
      lastFailedAction = 'create_project';
      throw err;
    }
    clearError();
    progressMessage = 'در حال ساخت پروژه جدید در Cloudflare Pages...';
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
        ? 'در حال بررسی خروجی، بارگذاری فایل‌های تغییریافته و انتشار نهایی (Production)...'
        : 'در حال بررسی خروجی، بارگذاری فایل‌های تغییریافته و انتشار نسخه پیش‌نمایش...';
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

  Future<GitHubPagesStatus> connectGitHub({
    required String token,
    String? repoName,
    String? branch,
  }) async {
    clearError();
    progressMessage = 'در حال بررسی و اتصال به حساب GitHub...';
    try {
      gitHubStatus = await gitHub.connect(
        token: token,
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

  Future<void> disconnectGitHub() async {
    clearError();
    progressMessage = 'در حال قطع اتصال GitHub...';
    try {
      await gitHub.disconnect();
      gitHubStatus = await gitHub.loadStatus();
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
    progressMessage = 'در حال همگام‌سازی فایل‌های تغییریافته با GitHub Pages...';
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

  Future<ArvanCloudStatus> connectArvan({
    required String accessKey,
    required String secretKey,
    String? bucketName,
    String? region,
    String? endpoint,
  }) async {
    clearError();
    progressMessage = 'در حال بررسی کلیدهای دسترسی ابر آروان...';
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
    progressMessage = 'در حال قطع اتصال ابر آروان...';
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
    progressMessage = 'در حال آپلود فایل‌های تغییریافته در ابر آروان...';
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
    progressMessage = 'در حال بررسی اتصال به سرور FTP...';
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
    progressMessage = 'در حال پاک کردن اطلاعات اتصال FTP...';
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
    progressMessage = 'در حال همگام‌سازی فایل‌های تغییریافته با سرور FTP...';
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
