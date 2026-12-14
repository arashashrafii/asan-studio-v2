import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:crypto/crypto.dart';
import 'package:blake3_dart/blake3_dart.dart' show blake3Hex;
import 'package:http/http.dart' as http;
import '../core/interfaces/studio_interfaces.dart';
import '../models/theme_config.dart';
import '../models/content_v2.dart';
import 'pure_dart_zip.dart';
import 'cloudflare_oauth.dart';
import 'local_hugo_engine.dart';
import 'offline_store.dart';
import 'bundled_sample_assets.dart';
import 'github_pages_publisher.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

const defaultThemeRepository = String.fromEnvironment('ASAN_THEME_REPOSITORY', defaultValue: '');
const defaultThemeVersion = String.fromEnvironment('ASAN_THEME_VERSION', defaultValue: '1.0.0');
const themeDiscoveryTopic = 'asan-studio-theme';

typedef HugoSiteBuilder = Future<Map<String, Uint8List>?> Function(
  String contentJson,
  Map<String, Uint8List> media, {
  String themeId,
});

typedef LocalThemeLister = Future<List<InstalledTheme>> Function();

class ThemeCatalogResult {
  final List<InstalledTheme> themes;
  final bool fromCache;
  final bool rateLimited;
  final String? warning;

  const ThemeCatalogResult({
    required this.themes,
    this.fromCache = false,
    this.rateLimited = false,
    this.warning,
  });
}

class _GitHubRateLimitException implements Exception {
  final String message;
  const _GitHubRateLimitException(this.message);
  @override
  String toString() => message;
}

final _themeIdSlugPattern = RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$');
final _sha256HexPattern = RegExp(r'^[a-fA-F0-9]{64}$');
final _repoFullNamePattern = RegExp(r'^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$');

String? _resolveManifestPreviewUrl(
  dynamic rawPreviewUrl,
  dynamic rawPreview, {
  required String fullName,
  required String branch,
}) {
  String? candidate;
  if (rawPreviewUrl is String && rawPreviewUrl.trim().isNotEmpty) {
    candidate = rawPreviewUrl.trim();
  } else if (rawPreview is String && rawPreview.trim().isNotEmpty) {
    candidate = rawPreview.trim();
  }
  if (candidate == null) return null;

  if (candidate.startsWith('https://')) {
    final uri = Uri.tryParse(candidate);
    if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
      return uri.toString();
    }
    return null;
  }
  if (candidate.contains('://') ||
      candidate.startsWith('data:') ||
      candidate.startsWith('javascript:') ||
      candidate.contains('..') ||
      candidate.contains('\\')) {
    return null;
  }
  final cleaned = candidate.replaceFirst(RegExp(r'^/+'), '');
  if (cleaned.isEmpty) return null;
  return Uri.https('raw.githubusercontent.com', '/$fullName/$branch/$cleaned')
      .toString();
}

InstalledTheme? parseValidatedGitHubThemeManifest(
  String rawJson, {
  required String fullName,
  required String branch,
}) {
  dynamic decoded;
  try {
    decoded = jsonDecode(rawJson);
  } catch (_) {
    return null;
  }
  if (decoded is! Map<String, dynamic>) return null;

  final rawId = decoded['id'];
  final rawName = decoded['name'];
  final rawVersion = decoded['version'];
  final rawContract = decoded['studioContractVersion'];

  if (rawId is! String ||
      rawName is! String ||
      rawVersion is! String ||
      rawContract is! String) {
    return null;
  }

  final id = rawId.trim().toLowerCase();
  final name = rawName.trim();
  final version = rawVersion.trim();
  final contract = rawContract.trim();

  if (!_themeIdSlugPattern.hasMatch(id) ||
      name.isEmpty ||
      version.isEmpty ||
      contract != '1') {
    return null;
  }

  final hasExplicitBundle = decoded.containsKey('bundle') && decoded['bundle'] != null;
  final rawSha256 = decoded['bundleSha256'];
  final hasSha256 = rawSha256 is String && rawSha256.trim().isNotEmpty;

  String? sha256Hex;
  final String bundleUrl;

  if (hasExplicitBundle) {
    final rawBundle = decoded['bundle'];
    if (rawBundle is! String || rawBundle.trim().isEmpty) return null;
    if (rawSha256 is! String || !_sha256HexPattern.hasMatch(rawSha256.trim().toLowerCase())) {
      return null;
    }
    final uri = Uri.tryParse(rawBundle.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return null;
    }
    bundleUrl = uri.toString();
    sha256Hex = rawSha256.trim().toLowerCase();
  } else if (hasSha256) {
    sha256Hex = rawSha256.trim().toLowerCase();
    if (!_sha256HexPattern.hasMatch(sha256Hex)) {
      return null;
    }
    bundleUrl = Uri.https(
      'github.com',
      '/$fullName/releases/download/v${Uri.encodeComponent(version)}/theme.zip',
    ).toString();
  } else if (rawSha256 != null) {
    return null;
  } else {
    // Supports contract-v1 GitHub repositories without release archives (e.g. asan-starter-theme).
    bundleUrl = 'github://$fullName@${branch.trim().isEmpty ? 'main' : branch.trim()}';
    sha256Hex = null;
  }

  final previewUrl = _resolveManifestPreviewUrl(
    decoded['previewUrl'],
    decoded['preview'],
    fullName: fullName,
    branch: branch,
  );
  final categories = InstalledTheme.parseCategories(
    decoded['categories'],
    decoded['category'],
  );

  final tokens = <String, String>{};
  final rawTokens = decoded['tokens'];
  if (rawTokens is Map) {
    rawTokens.forEach((key, value) {
      if (key is String && value is String && value.trim().isNotEmpty) {
        tokens[key] = value.trim();
      }
    });
  }

  return InstalledTheme(
    id: id,
    name: name,
    version: version,
    description: (decoded['description'] as String? ?? '').trim(),
    categories: categories,
    contractVersion: contract,
    bundleUrl: bundleUrl,
    compatible: true,
    status: 'available',
    previewUrl: previewUrl,
    bundleSha256: sha256Hex,
    sampleUrl: (decoded['sample'] as String?)?.trim(),
    repository: fullName,
    tokens: tokens.isEmpty ? bundledAsanStarterTheme.tokens : tokens,
  );
}

const _hugoStandardDirs = {
  'archetypes',
  'assets',
  'config',
  'content',
  'data',
  'i18n',
  'layouts',
  'static',
};

const _hugoConfigFiles = {
  'hugo.json',
  'hugo.toml',
  'hugo.yaml',
  'hugo.yml',
  'config.json',
  'config.toml',
  'config.yaml',
  'config.yml',
  'theme.toml',
};

/// Verifies archive entries follow the official Hugo directory structure:
/// https://gohugo.io/getting-started/directory-structure/
bool isValidHugoThemeStructure(List<String> entryPaths) {
  if (entryPaths.isEmpty) return false;
  var normalized = entryPaths;
  final topLevels = <String>{};
  var hasRootFile = false;
  for (final p in entryPaths) {
    final slash = p.indexOf('/');
    if (slash < 0) {
      hasRootFile = true;
      break;
    }
    topLevels.add(p.substring(0, slash));
  }
  if (!hasRootFile &&
      topLevels.length == 1 &&
      !_hugoStandardDirs.contains(topLevels.first)) {
    final prefix = '${topLevels.first}/';
    normalized = entryPaths
        .map((p) => p.substring(prefix.length))
        .where((p) => p.isNotEmpty)
        .toList();
  }

  var hasConfig = false;
  var hasLayoutHtml = false;
  for (final p in normalized) {
    final lower = p.toLowerCase();
    if (_hugoConfigFiles.contains(lower)) {
      hasConfig = true;
    } else if (lower.startsWith('config/') &&
        (lower.endsWith('.toml') ||
            lower.endsWith('.yaml') ||
            lower.endsWith('.yml') ||
            lower.endsWith('.json'))) {
      hasConfig = true;
    }
    if (lower.startsWith('layouts/') && lower.endsWith('.html')) {
      hasLayoutHtml = true;
    }
  }
  return hasConfig && hasLayoutHtml;
}

Map<String, Uint8List> _cleanAndUnwrapThemeFiles(Map<String, Uint8List> rawFiles) {
  final filtered = <String, Uint8List>{};
  rawFiles.forEach((rawPath, bytes) {
    var clean = rawPath.replaceAll('\\', '/').trim();
    while (clean.startsWith('./')) {
      clean = clean.substring(2);
    }
    clean = clean.replaceFirst(RegExp(r'^/+'), '');
    if (clean.isEmpty ||
        clean.startsWith('__MACOSX/') ||
        clean == '__MACOSX' ||
        clean.startsWith('.git/') ||
        clean.endsWith('/.DS_Store') ||
        clean == '.DS_Store') {
      return;
    }
    PureDartZip.validateEntryPath(clean);
    filtered[clean] = bytes;
  });

  if (filtered.isEmpty) return filtered;

  final topLevels = <String>{};
  var hasRootMarker = false;
  for (final path in filtered.keys) {
    final slash = path.indexOf('/');
    if (slash < 0) {
      hasRootMarker = true;
      break;
    }
    topLevels.add(path.substring(0, slash));
  }

  if (!hasRootMarker &&
      topLevels.length == 1 &&
      !_hugoStandardDirs.contains(topLevels.first)) {
    final prefix = '${topLevels.first}/';
    final unwrapped = <String, Uint8List>{};
    filtered.forEach((path, bytes) {
      if (path.startsWith(prefix)) {
        final next = path.substring(prefix.length);
        if (next.isNotEmpty) unwrapped[next] = bytes;
      }
    });
    if (unwrapped.isNotEmpty) return unwrapped;
  }
  return filtered;
}

List<InstalledTheme> _dedupeThemes(Iterable<InstalledTheme> themes) {
  final seen = <String>{};
  final result = <InstalledTheme>[];
  for (final theme in themes) {
    if (!theme.compatible) continue;
    if (seen.add(theme.id)) {
      result.add(theme);
    }
  }
  return result;
}

String? _extractGitHubRepoFullName(String? raw) {
  if (raw == null) return null;
  var value = raw.trim();
  if (value.isEmpty) return null;
  if (value.startsWith('https://github.com/') ||
      value.startsWith('http://github.com/')) {
    final uri = Uri.tryParse(value);
    if (uri != null && uri.pathSegments.length >= 2) {
      value = '${uri.pathSegments[0]}/${uri.pathSegments[1]}';
    }
  }
  value = value.replaceFirst(RegExp(r'\.git$'), '');
  return _repoFullNamePattern.hasMatch(value) ? value : null;
}

bool _isLegacyDeletedTheme(InstalledTheme theme) {
  final id = theme.id.trim().toLowerCase();
  final repo = _extractGitHubRepoFullName(theme.repository)?.toLowerCase();
  return id == 'corporate' || repo == 'arashashrafii/asan-theme-corporate';
}

bool _isRetiredBundledTheme(InstalledTheme theme) =>
    theme.id.trim().toLowerCase() == 'atelier' || _isLegacyDeletedTheme(theme);

Future<List<InstalledTheme>> _readCachedCatalog(OfflineStore store) async {
  final cached = await store.readThemeCatalog();
  if (cached == null || cached.trim().isEmpty) return const [];
  try {
    final decoded = jsonDecode(cached);
    if (decoded is! List) return const [];
    return _dedupeThemes(
      decoded
          .whereType<Map<String, dynamic>>()
          .map(InstalledTheme.fromJson)
          .where((t) => !_isLegacyDeletedTheme(t)),
    );
  } catch (_) {
    return const [];
  }
}

bool _isGitHubRateLimitResponse(http.Response response) {
  if (response.statusCode == 429) return true;
  if (response.statusCode == 403) {
    final remaining = response.headers['x-ratelimit-remaining'];
    if (remaining == '0') return true;
    final body = response.body.toLowerCase();
    if (body.contains('rate limit')) return true;
  }
  return false;
}

Future<ThemeCatalogResult> discoverThemeCatalogIncremental({
  http.Client? httpClient,
  OfflineStore? store,
  String? repository,
  void Function(InstalledTheme theme)? onThemeDiscovered,
  void Function(List<String> prunedThemeIds)? onPrunedIds,
}) async {
  final offlineStore = store ?? OfflineStore();
  final ownsClient = httpClient == null;
  final client = httpClient ?? http.Client();
  try {
    final catalog = <InstalledTheme>[];
    final seenIds = <String>{};
    final liveRepoNames = <String>{};
    const perPage = 100;
    const maxConcurrent = 6;
    var active = 0;
    final pendingFetches = <Future<void>>[];

    Future<void> fetchManifest(({String fullName, String branch}) repo) async {
      while (active >= maxConcurrent) {
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }
      active++;
      try {
        final manifestUri = Uri.https(
          'raw.githubusercontent.com',
          '/${repo.fullName}/${repo.branch}/theme.json',
        );
        final raw = await client
            .get(manifestUri)
            .timeout(const Duration(seconds: 5));
        if (_isGitHubRateLimitResponse(raw)) {
          throw const _GitHubRateLimitException(
            'محدودیت درخواست GitHub هنگام دریافت مانیفست رخ داد.',
          );
        }
        if (raw.statusCode != 200) return;
        final theme = parseValidatedGitHubThemeManifest(
          utf8.decode(raw.bodyBytes),
          fullName: repo.fullName,
          branch: repo.branch,
        );
        if (theme != null &&
            !_isLegacyDeletedTheme(theme) &&
            seenIds.add(theme.id)) {
          catalog.add(theme);
          onThemeDiscovered?.call(theme);
        }
      } on _GitHubRateLimitException {
        rethrow;
      } catch (_) {
        // Ignore individual broken/missing theme manifests without blocking others.
      } finally {
        active--;
      }
    }

    for (var page = 1; page <= 10; page++) {
      final uri = Uri.https('api.github.com', '/search/repositories', {
        'q': 'topic:$themeDiscoveryTopic is:public',
        'sort': 'updated',
        'order': 'desc',
        'per_page': '$perPage',
        'page': '$page',
      });
      final response = await client
          .get(
            uri,
            headers: const {
              'Accept': 'application/vnd.github+json',
              'X-GitHub-Api-Version': '2022-11-28',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (_isGitHubRateLimitResponse(response)) {
        throw const _GitHubRateLimitException(
          'محدودیت درخواست GitHub موقتاً فعال شده است؛ فهرست ذخیره‌شده نمایش داده می‌شود.',
        );
      }
      if (response.statusCode != 200) {
        throw StateError('GitHub returned ${response.statusCode}');
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) {
        throw const FormatException('Invalid GitHub search response');
      }
      final items = body['items'];
      if (items is! List) {
        throw const FormatException('Missing search items');
      }
      var discoveredOnPage = 0;
      for (final item in items.whereType<Map<String, dynamic>>()) {
        if (item['private'] == true || item['disabled'] == true) continue;
        final fullName = (item['full_name'] as String?)?.trim() ?? '';
        if (!_repoFullNamePattern.hasMatch(fullName)) continue;
        final rawBranch = (item['default_branch'] as String?)?.trim() ?? '';
        final branch = rawBranch.isNotEmpty ? rawBranch : 'main';
        discoveredOnPage++;
        liveRepoNames.add(fullName.toLowerCase());
        pendingFetches.add(fetchManifest((fullName: fullName, branch: branch)));
      }
      final totalCount = (body['total_count'] as num?)?.toInt() ?? items.length;
      if (items.length < perPage ||
          liveRepoNames.length >= totalCount ||
          discoveredOnPage == 0) {
        break;
      }
    }

    await Future.wait(pendingFetches);

    // Overwrite cached catalog with live GitHub repositories so deleted repos disappear.
    await offlineStore.writeThemeCatalog(
      jsonEncode(catalog.map((t) => t.toJson()).toList()),
    );

    // Also prune any locally stored GitHub-linked custom/installed themes whose
    // repository no longer exists on GitHub (HTTP 404 / 410).
    final customThemes = await offlineStore.readCustomThemes();
    if (customThemes.isNotEmpty) {
      final keptCustom = <InstalledTheme>[];
      final prunedIds = <String>[];
      var customChanged = false;
      for (final custom in customThemes) {
        if (_isLegacyDeletedTheme(custom)) {
          await offlineStore.removeInstalledThemeBundle(custom.id);
          unregisterLocalThemeBundle(custom.id);
          prunedIds.add(custom.id);
          customChanged = true;
          continue;
        }
        final repoFullName = _extractGitHubRepoFullName(custom.repository);
        if (repoFullName != null &&
            !liveRepoNames.contains(repoFullName.toLowerCase())) {
          try {
            final checkResp = await client
                .get(
                  Uri.https('api.github.com', '/repos/$repoFullName'),
                  headers: const {
                    'Accept': 'application/vnd.github+json',
                    'X-GitHub-Api-Version': '2022-11-28',
                  },
                )
                .timeout(const Duration(seconds: 5));
            if (checkResp.statusCode == 404 || checkResp.statusCode == 410) {
              await offlineStore.removeInstalledThemeBundle(custom.id);
              unregisterLocalThemeBundle(custom.id);
              prunedIds.add(custom.id);
              customChanged = true;
              continue;
            }
          } catch (_) {
            // Preserve custom theme if GitHub cannot be reached right now.
          }
        }
        keptCustom.add(custom);
      }
      if (customChanged) {
        await offlineStore.writeCustomThemes(keptCustom);
      }
      if (prunedIds.isNotEmpty) {
        onPrunedIds?.call(prunedIds);
      }
    }

    return ThemeCatalogResult(themes: catalog);
  } on _GitHubRateLimitException catch (e) {
    final cached = await _readCachedCatalog(offlineStore);
    return ThemeCatalogResult(
      themes: cached,
      fromCache: true,
      rateLimited: true,
      warning: e.message,
    );
  } catch (_) {
    final cached = await _readCachedCatalog(offlineStore);
    return ThemeCatalogResult(
      themes: cached,
      fromCache: true,
      warning: cached.isNotEmpty
          ? 'اتصال به GitHub برقرار نشد؛ آخرین فهرست معتبر آفلاین نمایش داده می‌شود.'
          : null,
    );
  } finally {
    if (ownsClient) client.close();
  }
}

Future<ThemeCatalogResult> discoverThemeCatalogWithStatus({
  http.Client? httpClient,
  OfflineStore? store,
  String? repository,
}) => discoverThemeCatalogIncremental(
  httpClient: httpClient,
  store: store,
  repository: repository,
);

Future<List<InstalledTheme>> discoverThemeCatalog({
  http.Client? httpClient,
  OfflineStore? store,
  String? repository,
}) async {
  final result = await discoverThemeCatalogWithStatus(
    httpClient: httpClient,
    store: store,
    repository: repository,
  );
  return result.themes;
}

class MediaStats {
  final int hostedMediaCount;
  final int originalsCount;
  final int totalMediaBytes;

  const MediaStats({
    required this.hostedMediaCount,
    required this.originalsCount,
    required this.totalMediaBytes,
  });

  factory MediaStats.fromJson(Map<String, dynamic> json) => MediaStats(
    hostedMediaCount: (json['hostedMediaCount'] as num?)?.toInt() ?? 0,
    originalsCount: (json['originalsCount'] as num?)?.toInt() ?? 0,
    totalMediaBytes: (json['totalMediaBytes'] as num?)?.toInt() ?? 0,
  );
}

class PublishProviderInfo {
  final String id;
  final String name;
  final String subtitle;
  final bool supported;
  final String status;
  final String? reason;
  final bool supportsAlternativePath;
  final List<String> notes;

  const PublishProviderInfo({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.supported,
    required this.status,
    this.reason,
    this.supportsAlternativePath = false,
    this.notes = const [],
  });

  factory PublishProviderInfo.fromJson(Map<String, dynamic> json) =>
      PublishProviderInfo(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        subtitle: json['subtitle'] as String? ?? '',
        supported: json['supported'] as bool? ?? false,
        status: json['status'] as String? ?? 'coming-soon',
        reason: json['reason'] as String?,
        supportsAlternativePath:
            json['supportsAlternativePath'] as bool? ?? false,
        notes: (json['notes'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(),
      );
}

class CloudflareAccount {
  final String id;
  final String name;

  const CloudflareAccount({required this.id, required this.name});

  factory CloudflareAccount.fromJson(Map<String, dynamic> json) =>
      CloudflareAccount(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
      );
}

class CloudflareProject {
  final String name;
  final String productionBranch;
  final String? subdomain;

  const CloudflareProject({
    required this.name,
    required this.productionBranch,
    this.subdomain,
  });

  factory CloudflareProject.fromJson(Map<String, dynamic> json) =>
      CloudflareProject(
        name: json['name'] as String? ?? '',
        productionBranch:
            (json['production_branch'] ?? json['productionBranch']) as String? ??
            'main',
        subdomain: json['subdomain'] as String?,
      );
}

class CloudflareStatus {
  final bool authenticated;
  final List<CloudflareAccount> accounts;
  final String? accountId;
  final String? accountName;
  final String? projectName;
  final String? projectProductionBranch;
  final String connectionState;
  final String? authMode;
  final String? statusError;
  final bool retryable;

  const CloudflareStatus({
    required this.authenticated,
    this.accounts = const [],
    this.accountId,
    this.accountName,
    this.projectName,
    this.projectProductionBranch,
    this.connectionState = 'disconnected',
    this.authMode,
    this.statusError,
    this.retryable = false,
  });

  factory CloudflareStatus.fromJson(Map<String, dynamic> json) =>
      CloudflareStatus(
        authenticated: json['authenticated'] as bool? ?? false,
        accounts: (json['accounts'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(CloudflareAccount.fromJson)
            .toList(),
        accountId: json['accountId'] as String?,
        accountName: json['accountName'] as String?,
        projectName: json['projectName'] as String?,
        projectProductionBranch: json['projectProductionBranch'] as String?,
        connectionState:
            json['connectionState'] as String? ??
            ((json['authenticated'] as bool? ?? false)
                ? 'connected'
                : 'disconnected'),
        authMode: json['authMode'] as String?,
        statusError: json['statusError'] as String?,
        retryable: json['retryable'] as bool? ?? false,
      );
}

class StudioApiClient implements StudioApiGateway {
  final http.Client _http;
  final CloudflareAuth _cloudflareAuth;
  final OfflineStore _store;
  final HugoSiteBuilder _hugoBuilder;
  final LocalThemeLister _localThemeLister;
  String? _cloudflareToken;
  bool _cloudflareAccountsLoaded = false;
  List<CloudflareAccount> _cloudflareAccounts = const [];
  List<CloudflareProject> _cloudflareProjects = const [];
  String? _cloudflareAccountId;
  String? _cloudflareProjectName;
  String? _cloudflareProjectProductionBranch;
  Map<String, Uint8List> _cloudflareBuildFiles = const {};

  StudioApiClient({
    http.Client? httpClient,
    CloudflareAuth? cloudflareAuth,
    OfflineStore? store,
    HugoSiteBuilder? hugoBuilder,
    LocalThemeLister? localThemeLister,
  }) : _http = httpClient ?? http.Client(),
       _cloudflareAuth = cloudflareAuth ?? CloudflareOAuthSession(),
       _store = store ?? OfflineStore(),
       _hugoBuilder = hugoBuilder ?? buildWithLocalHugo,
       _localThemeLister = localThemeLister ?? listLocalHugoThemes;

  @override
  bool get cloudflareOAuthConfigured => _cloudflareAuth.configured;

  http.Client get httpClient => _http;

  @override
  Stream<String> get cloudflareIncomingCallbacks =>
      _cloudflareAuth.incomingCallbacks;

  static const _cloudflareApiRoot = 'https://api.cloudflare.com/client/v4';
  static const _maxCloudflareFiles = 20000;
  static const _maxCloudflareFileBytes = 25 * 1024 * 1024;
  static const _maxCloudflareTotalBytes = 250 * 1024 * 1024;
  static const _maxCloudflareUploadBatchBytes = 2 * 1024 * 1024;
  static const _maxCloudflareUploadBatchFiles = 32;

  Uri _cloudflareUri(String path) => kIsWeb
      ? Uri.base.resolve('/api/cloudflare-pages$path')
      : Uri.parse('$_cloudflareApiRoot$path');

  Map<String, String> _cloudflareHeaders({String? token}) => {
    'Authorization': 'Bearer ${token ?? _cloudflareToken ?? ''}',
    'Accept': 'application/json',
  };

  Future<Map<String, dynamic>> _cloudflareRequest(
    String method,
    String path, {
    Object? body,
    String? token,
  }) async {
    final operation = _cloudflareOperation(method, path);
    final timeout = path == '/pages/assets/upload'
        ? const Duration(minutes: 5)
        : const Duration(minutes: 2);
    try {
      if (token == null) {
        await _refreshCloudflareBearerToken();
      }
      final request = http.Request(method, _cloudflareUri(path))
        ..headers.addAll(_cloudflareHeaders(token: token));
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      final streamed = await _http.send(request).timeout(timeout);
      final response = await http.Response.fromStream(
        streamed,
      ).timeout(timeout);
      return _parseCloudflareResponse(response, operation: operation);
    } on TimeoutException {
      throw ApiException(
        '$operation ناموفق بود (HTTP 504). Cloudflare در مهلت تعیین‌شده پاسخ نداد.',
        statusCode: 504,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401 &&
          (token == null || token == _cloudflareToken)) {
        await _cloudflareAuth.clearLocalSession();
        _clearCloudflareRuntimeState();
      }
      rethrow;
    }
  }

  Future<void> _refreshCloudflareBearerToken() async {
    await _cloudflareAuth.completePendingAuthorization();
    final token = await _cloudflareAuth.accessToken();
    if (token == null || token.isEmpty) {
      _clearCloudflareRuntimeState();
      throw const ApiException('ابتدا حساب Cloudflare را متصل کنید.');
    }
    _cloudflareToken = token;
  }

  Future<void> _loadCloudflareAccounts() async {
    final accountsResponse = await _cloudflareRequest(
      'GET',
      '/accounts?per_page=50',
    );
    final accounts = _cloudflareResultList(accountsResponse)
        .whereType<Map<String, dynamic>>()
        .map(CloudflareAccount.fromJson)
        .where((account) => account.id.isNotEmpty)
        .toList();
    if (accounts.isEmpty) {
      throw const ApiException(
        'این حساب Cloudflare به هیچ حسابی دسترسی ندارد. مجوز account-settings.read را بررسی کنید.',
      );
    }
    _cloudflareAccounts = accounts;
    final savedAccountId = await _cloudflareAuth.readPreference('account');
    _cloudflareAccountId = accounts.any((item) => item.id == savedAccountId)
        ? savedAccountId
        : accounts.first.id;
    await _cloudflareAuth.writePreference('account', _cloudflareAccountId!);
    _cloudflareAccountsLoaded = true;
  }

  Future<void> _restoreCloudflareSession() async {
    if (_cloudflareAuth.configured) {
      await _cloudflareAuth.completePendingAuthorization();
    }
    final token = await _cloudflareAuth.accessToken();
    if (token == null || token.isEmpty) {
      _clearCloudflareRuntimeState();
      return;
    }
    _cloudflareToken = token;
    if (!_cloudflareAccountsLoaded) await _loadCloudflareAccounts();
  }

  void _clearCloudflareRuntimeState() {
    _cloudflareToken = null;
    _cloudflareAccountsLoaded = false;
    _cloudflareAccounts = const [];
    _cloudflareProjects = const [];
    _cloudflareAccountId = null;
    _cloudflareProjectName = null;
    _cloudflareProjectProductionBranch = null;
  }

  String _cloudflareOperation(String method, String path) {
    if (path.endsWith('/pages/projects')) {
      return method == 'POST' ? 'ساخت پروژه' : 'دریافت پروژه‌ها';
    }
    if (path.contains('/deployments/')) return 'بررسی وضعیت انتشار';
    if (path.contains('/pages/projects/')) {
      return path.endsWith('/upload-token')
          ? 'دریافت مجوز بارگذاری'
          : 'یافتن پروژه';
    }
    if (path.endsWith('/check-missing')) return 'بررسی فایل‌های تغییریافته';
    if (path.endsWith('/upload')) return 'بارگذاری فایل‌ها';
    if (path.endsWith('/upsert-hashes')) return 'ثبت فایل‌ها';
    return 'دریافت حساب Cloudflare';
  }

  Map<String, dynamic> _parseCloudflareResponse(
    http.Response response, {
    required String operation,
  }) {
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException(
        '$operation: Cloudflare پاسخ JSON معتبر برنگرداند (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        '$operation: قالب پاسخ Cloudflare معتبر نیست (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    final errors = decoded['errors'];
    final messages = errors is List
        ? errors
              .whereType<Map<String, dynamic>>()
              .map((item) => item['message'])
              .whereType<String>()
              .toList()
        : const <String>[];
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['success'] == false) {
      final codes = errors is List
          ? errors
                .whereType<Map<String, dynamic>>()
                .map((item) => item['code'])
                .whereType<int>()
                .join(', ')
          : '';
      final details = codes.isEmpty
          ? 'HTTP ${response.statusCode}'
          : 'HTTP ${response.statusCode}, Cloudflare $codes';
      throw ApiException(
        ['$operation ناموفق بود ($details).', ...messages].join('\n'),
        statusCode: response.statusCode,
      );
    }
    return decoded;
  }

  Map<String, dynamic> _cloudflareResult(Map<String, dynamic> response) {
    final result = response['result'];
    if (result is! Map<String, dynamic>) {
      throw const ApiException('Cloudflare پاسخ مورد انتظار را برنگرداند.');
    }
    return result;
  }

  List<dynamic> _cloudflareResultList(Map<String, dynamic> response) {
    final result = response['result'];
    if (result is! List) {
      throw const ApiException('Cloudflare پاسخ فهرست معتبر برنگرداند.');
    }
    return result;
  }

  String _selectedCloudflareAccountId() {
    final accountId = _cloudflareAccountId;
    if (_cloudflareToken == null || accountId == null || accountId.isEmpty) {
      throw const ApiException('ابتدا حساب Cloudflare را متصل و انتخاب کنید.');
    }
    return accountId;
  }

  String _selectedCloudflareProjectName() {
    final projectName = _cloudflareProjectName;
    if (projectName == null || projectName.isEmpty) {
      throw const ApiException('ابتدا پروژه Cloudflare Pages را انتخاب کنید.');
    }
    return projectName;
  }

  void _requireCloudflareBuildFiles() {
    if (_cloudflareBuildFiles.isEmpty) {
      throw const ApiException('ابتدا خروجی استاتیک سایت را بسازید.');
    }
    if (_cloudflareBuildFiles.length > _maxCloudflareFiles) {
      throw const ApiException('تعداد فایل‌های خروجی بیش از حد مجاز است.');
    }
    var totalBytes = 0;
    for (final entry in _cloudflareBuildFiles.entries) {
      PureDartZip.validateEntryPath(entry.key);
      if (entry.key == '_worker.js' ||
          entry.key == 'functions' ||
          entry.key == '.env' ||
          entry.key.startsWith('.env/')) {
        throw ApiException('فایل غیرمجاز در خروجی سایت: ${entry.key}');
      }
      if (entry.value.length > _maxCloudflareFileBytes) {
        throw ApiException('حجم فایل «${entry.key}» بیش از 25 مگابایت است.');
      }
      totalBytes += entry.value.length;
      if (totalBytes > _maxCloudflareTotalBytes) {
        throw const ApiException('حجم کل خروجی سایت بیش از 250 مگابایت است.');
      }
    }
  }

  String _contentTypeFor(String path) {
    final extension = path.split('.').last.toLowerCase();
    return switch (extension) {
      'css' => 'text/css; charset=utf-8',
      'html' => 'text/html; charset=utf-8',
      'js' || 'mjs' => 'text/javascript; charset=utf-8',
      'json' || 'webmanifest' => 'application/json; charset=utf-8',
      'svg' => 'image/svg+xml',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'ico' => 'image/x-icon',
      'woff' => 'font/woff',
      'woff2' => 'font/woff2',
      'xml' => 'application/xml; charset=utf-8',
      'txt' => 'text/plain; charset=utf-8',
      'pdf' => 'application/pdf',
      _ => 'application/octet-stream',
    };
  }

  Future<List<InstalledTheme>> _mergeInstalledAndCatalogThemes(
    List<InstalledTheme> embedded,
    List<InstalledTheme> catalog,
  ) async {
    final byId = <String, InstalledTheme>{};
    for (final t in embedded) {
      // Keep legacy bundles available to the offline engine, but out of the catalog.
      if (_isRetiredBundledTheme(t)) continue;
      byId.putIfAbsent(t.id, () => t.copyWith(status: 'installed'));
    }
    byId.putIfAbsent(bundledAsanStarterTheme.id, () => bundledAsanStarterTheme);
    final customThemes = await _store.readCustomThemes();
    for (final custom in customThemes) {
      if (_isLegacyDeletedTheme(custom) || byId.containsKey(custom.id)) continue;
      final saved = await _store.readInstalledThemeBundle(custom.id);
      if (saved != null && saved.isNotEmpty) {
        try {
          registerLocalThemeBundle(custom.id, base64Decode(saved));
          byId[custom.id] = custom.copyWith(status: 'installed');
        } catch (_) {}
      }
    }
    for (final item in catalog) {
      if (!item.compatible || byId.containsKey(item.id)) continue;
      final saved = await _store.readInstalledThemeBundle(item.id);
      if (saved != null && saved.isNotEmpty) {
        try {
          registerLocalThemeBundle(item.id, base64Decode(saved));
          byId[item.id] = item.copyWith(status: 'installed');
          continue;
        } catch (_) {}
      }
      byId[item.id] = item.copyWith(status: 'available');
    }
    return byId.values.toList();
  }

  /// Resolves an [InstalledTheme] against locally stored custom bundles so a
  /// freshly discovered remote catalog entry keeps its 'installed' status when cached.
  Future<InstalledTheme> resolveThemeStatus(InstalledTheme item) async {
    final saved = await _store.readInstalledThemeBundle(item.id);
    if (saved != null && saved.isNotEmpty) {
      try {
        registerLocalThemeBundle(item.id, base64Decode(saved));
        return item.copyWith(status: 'installed');
      } catch (_) {}
    }
    return item;
  }

  Future<ThemeStateInfo> getLocalAndCachedThemeState() =>
      getThemeState(refreshRemote: false);

  Future<ThemeCatalogResult> streamRemoteThemeCatalog({
    void Function(InstalledTheme resolvedTheme)? onThemeDiscovered,
    void Function(List<String> prunedThemeIds)? onPrunedIds,
  }) async {
    return discoverThemeCatalogIncremental(
      httpClient: _http,
      store: _store,
      onThemeDiscovered: (rawTheme) async {
        final resolved = await resolveThemeStatus(rawTheme);
        onThemeDiscovered?.call(resolved);
      },
      onPrunedIds: onPrunedIds,
    );
  }

  @override
  Future<ThemeStateInfo> getThemeState({bool refreshRemote = true}) async {
    final discovered = await _localThemeLister();
    final embedded = discovered.isNotEmpty
        ? discovered
        : const [bundledAsanStarterTheme];
    try {
      final bundled = await loadBundledTheme(defaultThemeVersion);
      registerLocalThemeBundle('asan-starter', bundled);
    } catch (_) {
      // The embedded catalog remains available if the Flutter asset is absent.
    }
    final catalogResult = refreshRemote
        ? await discoverThemeCatalogWithStatus(
            httpClient: _http,
            store: _store,
          )
        : ThemeCatalogResult(
            themes: await _readCachedCatalog(_store),
            fromCache: true,
          );
    final merged = await _mergeInstalledAndCatalogThemes(
      embedded,
      catalogResult.themes,
    );
    return ThemeStateInfo(
      selectedTheme: embedded.first,
      installedThemes: merged,
      warnings: catalogResult.warning != null
          ? [ThemeWarning(severity: 'warning', message: catalogResult.warning!)]
          : const [],
      configAvailable: true,
    );
  }

  @override
  Future<ThemeStateInfo> selectTheme(String themeId) async {
    final discovered = await _localThemeLister();
    final embedded = discovered.isNotEmpty
        ? discovered
        : const [bundledAsanStarterTheme];
    final cachedCatalog = await _readCachedCatalog(_store);
    final merged = await _mergeInstalledAndCatalogThemes(
      embedded,
      cachedCatalog,
    );
    final normalized = themeId.trim();
    final match = merged.where((t) => t.id == normalized).firstOrNull;
    if (match == null || match.status != 'installed') {
      throw ApiException('قالب «$normalized» در فهرست قالب‌های Hugo نصب نیست.');
    }
    return ThemeStateInfo(
      selectedTheme: match,
      installedThemes: merged,
      warnings: const [],
      configAvailable: true,
    );
  }

  @override
  Future<InstalledTheme> installTheme(
    InstalledTheme theme, {
    Future<Map<String, Uint8List>> Function(String fullName, {String? branch})?
        repoFetcher,
  }) async {
    if (!theme.compatible) {
      throw const ApiException('این قالب مانیفست یا بستهٔ سازگار ندارد.');
    }

    late final Map<String, Uint8List> unpackedFiles;

    if (theme.bundleUrl.startsWith('github://')) {
      final spec = theme.bundleUrl.substring('github://'.length);
      final atIdx = spec.indexOf('@');
      final fullName = (atIdx > 0 ? spec.substring(0, atIdx) : spec).trim();
      final branch = atIdx > 0 ? spec.substring(atIdx + 1).trim() : 'main';
      if (!_repoFullNamePattern.hasMatch(fullName)) {
        throw const ApiException('نشانی مخزن GitHub قالب معتبر نیست.');
      }
      final fetched = repoFetcher != null
          ? await repoFetcher(fullName, branch: branch.isEmpty ? 'main' : branch)
          : await GitHubPagesPublisher(httpClient: _http).fetchRepoThemeFiles(
              repoFullName: fullName,
              branch: branch.isEmpty ? 'main' : branch,
            );
      try {
        unpackedFiles = _cleanAndUnwrapThemeFiles(fetched);
      } catch (_) {
        throw const ApiException('مسیر فایل‌های مخزن قالب ناامن یا نامعتبر است.');
      }
    } else {
      final bundleUri = Uri.tryParse(theme.bundleUrl);
      if (bundleUri == null ||
          bundleUri.scheme != 'https' ||
          bundleUri.host.isEmpty) {
        throw const ApiException('این قالب مانیفست یا بستهٔ سازگار ندارد.');
      }
      final expectedSha = theme.bundleSha256?.trim().toLowerCase() ?? '';
      if (!_sha256HexPattern.hasMatch(expectedSha)) {
        throw const ApiException('هش SHA-256 در مانیفست قالب معتبر نیست.');
      }

      final response = await _http
          .get(bundleUri)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw ApiException(
          'دریافت بستهٔ قالب ناموفق بود (${response.statusCode}).',
        );
      }
      final bytes = response.bodyBytes;
      if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4b) {
        throw const ApiException('بستهٔ دریافتی ZIP معتبر نیست.');
      }
      final actualSha = sha256.convert(bytes).toString().toLowerCase();
      if (actualSha != expectedSha) {
        throw const ApiException('هش بسته با مانیفست تطبیق ندارد.');
      }

      try {
        unpackedFiles = _cleanAndUnwrapThemeFiles(
          PureDartZip.decodeZipFiles(bytes),
        );
      } catch (_) {
        throw const ApiException(
          'بستهٔ دریافتی ZIP معتبر نیست یا مسیر ناامن دارد.',
        );
      }
    }

    if (!isValidHugoThemeStructure(unpackedFiles.keys.toList())) {
      throw const ApiException(
        'ساختار پوشه‌ها و فایل‌های قالب با استاندارد Hugo مطابقت ندارد.',
      );
    }

    final canonicalZip = PureDartZip.encode(unpackedFiles);
    final old = await _store.readInstalledThemeBundle(theme.id);
    registerLocalThemeBundle(theme.id, canonicalZip);
    void restorePreviousBundle() {
      if (old != null && old.isNotEmpty) {
        try {
          registerLocalThemeBundle(theme.id, base64Decode(old));
          return;
        } catch (_) {}
      }
      unregisterLocalThemeBundle(theme.id);
    }

    Map<String, Uint8List>? validation;
    try {
      validation = await _hugoBuilder(
        jsonEncode(ContentV2.empty().toJson()),
        const {},
        themeId: theme.id,
      );
    } catch (_) {
      restorePreviousBundle();
      throw const ApiException(
        'قالب با موتور Hugo این برنامه ساخته نشد؛ قالب فعال تغییر نکرد.',
      );
    }
    if (validation == null || !validation.containsKey('index.html')) {
      restorePreviousBundle();
      throw const ApiException(
        'قالب با موتور Hugo این برنامه ساخته نشد؛ قالب فعال تغییر نکرد.',
      );
    }

    try {
      await _store.writeInstalledThemeBundle(
        theme.id,
        base64Encode(canonicalZip),
      );
    } catch (e) {
      restorePreviousBundle();
      throw ApiException('ذخیرهٔ آفلاین بستهٔ قالب ناموفق بود: $e');
    }
    return theme.copyWith(status: 'installed');
  }

  /// Validates and installs a user-supplied custom Hugo theme from a `.zip` archive.
  Future<InstalledTheme> importCustomThemeZip(
    Uint8List zipBytes, {
    String? repository,
    bool requireHugoEngine = false,
  }) async {
    if (zipBytes.length < 22 || zipBytes[0] != 0x50 || zipBytes[1] != 0x4b) {
      throw const ApiException('The selected file is not a valid ZIP archive.');
    }
    final Map<String, Uint8List> unpacked;
    try {
      unpacked = PureDartZip.decodeZipFiles(zipBytes);
    } catch (e) {
      throw ApiException('Could not extract ZIP archive: $e');
    }
    return importCustomThemeFiles(
      unpacked,
      repository: repository,
      requireHugoEngine: requireHugoEngine,
    );
  }

  /// Validates an unpacked custom theme directory against Asan Studio Contract v1
  /// and Hugo directory structure, tests compilation, and persists it offline.
  Future<InstalledTheme> importCustomThemeFiles(
    Map<String, Uint8List> rawFiles, {
    String? repository,
    String? sourceSubdirectory,
    bool requireHugoEngine = false,
  }) async {
    final Map<String, Uint8List> files;
    try {
      files = _cleanAndUnwrapThemeFiles(rawFiles);
    } catch (e) {
      throw ApiException('Invalid file path in theme package: $e');
    }
    if (files.isEmpty) {
      throw const ApiException('The theme package is empty.');
    }

    final manifestBytes = files['theme.json'];
    if (manifestBytes == null || manifestBytes.isEmpty) {
      throw const ApiException(
        'Missing theme.json in theme root (Asan Studio Theme Contract v1 required).',
      );
    }

    final dynamic decodedManifest;
    try {
      decodedManifest = jsonDecode(utf8.decode(manifestBytes));
    } catch (_) {
      throw const ApiException('theme.json contains invalid JSON.');
    }
    if (decodedManifest is! Map<String, dynamic>) {
      throw const ApiException('theme.json must contain a JSON object.');
    }

    final rawId = (decodedManifest['id'] as String?)?.trim().toLowerCase() ?? '';
    final rawName = (decodedManifest['name'] as String?)?.trim() ?? '';
    final rawVersion =
        (decodedManifest['version'] as String?)?.trim().isNotEmpty == true
            ? (decodedManifest['version'] as String).trim()
            : '1.0.0';
    final rawContract =
        (decodedManifest['studioContractVersion'] as String?)?.trim() ?? '';

    if (rawContract != '1') {
      throw const ApiException(
        'Unsupported or missing studioContractVersion in theme.json (expected "1").',
      );
    }
    if (!_themeIdSlugPattern.hasMatch(rawId)) {
      throw const ApiException(
        'Invalid theme "id" in theme.json (use lowercase letters, numbers, and hyphens).',
      );
    }
    if (rawName.isEmpty) {
      throw const ApiException('Missing theme "name" in theme.json.');
    }

    if (!isValidHugoThemeStructure(files.keys.toList())) {
      throw const ApiException(
        'Theme structure is not valid Hugo format (requires hugo.toml/json/yaml and layouts/*.html).',
      );
    }

    final categories = InstalledTheme.parseCategories(
      decodedManifest['categories'],
      decodedManifest['category'],
    );
    final tokens = <String, String>{};
    final rawTokens = decodedManifest['tokens'];
    if (rawTokens is Map) {
      rawTokens.forEach((key, value) {
        if (key is String && value is String && value.trim().isNotEmpty) {
          tokens[key] = value.trim();
        }
      });
    }

    String? previewUrl;
    Uint8List? previewBytes;
    final rawPreviewUrl = (decodedManifest['previewUrl'] as String?)?.trim();
    final rawPreview = (decodedManifest['preview'] as String?)?.trim();
    if (rawPreviewUrl != null && rawPreviewUrl.startsWith('https://')) {
      previewUrl = rawPreviewUrl;
    } else if (rawPreview != null && rawPreview.startsWith('https://')) {
      previewUrl = rawPreview;
    } else {
      final candidatePath = (rawPreview ?? 'preview.png')
          .replaceAll('\\', '/')
          .replaceFirst(RegExp(r'^/+'), '');
      final imgBytes =
          files[candidatePath] ??
          files['preview.png'] ??
          files['preview.jpg'] ??
          files['preview.webp'];
      if (imgBytes != null && imgBytes.isNotEmpty && imgBytes.length <= 1024 * 1024) {
        previewBytes = imgBytes;
      }
    }

    final theme = InstalledTheme(
      id: rawId,
      name: rawName,
      version: rawVersion,
      description: (decodedManifest['description'] as String? ?? '').trim(),
      categories: categories,
      contractVersion: '1',
      bundleUrl: repository != null && repository.trim().isNotEmpty
          ? 'github://${repository.trim()}'
          : 'custom://$rawId',
      compatible: true,
      status: 'installed',
      previewUrl: previewUrl,
      previewBytes: previewBytes,
      repository: repository?.trim(),
      sourceSubdirectory: (sourceSubdirectory ?? '')
          .trim()
          .replaceAll('\\', '/')
          .replaceAll(RegExp(r'^/+|/+$'), ''),
      tokens: tokens.isEmpty ? bundledAsanStarterTheme.tokens : tokens,
    );

    final canonicalZip = PureDartZip.encode(files);
    final oldBundle = await _store.readInstalledThemeBundle(theme.id);
    registerLocalThemeBundle(theme.id, canonicalZip);
    void rollback() {
      if (oldBundle != null && oldBundle.isNotEmpty) {
        try {
          registerLocalThemeBundle(theme.id, base64Decode(oldBundle));
          return;
        } catch (_) {}
      }
      unregisterLocalThemeBundle(theme.id);
    }

    try {
      final validation = await _hugoBuilder(
        jsonEncode(ContentV2.empty().toJson()),
        const {},
        themeId: theme.id,
      );
      if (requireHugoEngine && validation == null) {
        rollback();
        throw const ApiException(
          'Hugo engine did not return built output for this custom theme.',
        );
      }
      if (validation != null && !validation.containsKey('index.html')) {
        rollback();
        throw const ApiException(
          'Hugo build succeeded without producing index.html. Check layouts/.',
        );
      }
    } catch (e) {
      rollback();
      if (e is ApiException) rethrow;
      throw ApiException('Custom theme failed Hugo validation: $e');
    }

    try {
      await _store.writeInstalledThemeBundle(
        theme.id,
        base64Encode(canonicalZip),
      );
      final existingCustom = await _store.readCustomThemes();
      final updatedCustom = [
        theme,
        ...existingCustom.where((t) => t.id != theme.id),
      ];
      await _store.writeCustomThemes(updatedCustom);
    } catch (e) {
      rollback();
      throw ApiException('Failed to store custom theme offline: $e');
    }

    return theme;
  }

  @override
  Future<CloudflareStatus> getCloudflareStatus() async {
    await _restoreCloudflareSession();
    final connected = _cloudflareToken != null;
    final account = _cloudflareAccounts
        .where((item) => item.id == _cloudflareAccountId)
        .firstOrNull;
    return CloudflareStatus(
      authenticated: connected,
      accounts: _cloudflareAccounts,
      accountId: _cloudflareAccountId,
      accountName: account?.name,
      projectName: _cloudflareProjectName,
      projectProductionBranch: _cloudflareProjectProductionBranch,
      connectionState: connected ? 'connected' : 'disconnected',
      authMode: connected ? _cloudflareAuth.authMode : null,
    );
  }

  @override
  Future<List<CloudflareProject>> getCloudflareProjects() async {
    await _restoreCloudflareSession();
    final accountId = _selectedCloudflareAccountId();
    final response = await _cloudflareRequest(
      'GET',
      '/accounts/$accountId/pages/projects',
    );
    _cloudflareProjects = _cloudflareResultList(response)
        .whereType<Map<String, dynamic>>()
        .map(CloudflareProject.fromJson)
        .where((project) => project.name.isNotEmpty)
        .toList();
    final savedProjectName = await _cloudflareAuth.readPreference('project');
    final savedProject = _cloudflareProjects
        .where((project) => project.name == savedProjectName)
        .firstOrNull;
    _cloudflareProjectName = savedProject?.name;
    _cloudflareProjectProductionBranch = savedProject?.productionBranch;
    return _cloudflareProjects;
  }

  @override
  Future<CloudflareProject?> findCloudflareProject(String projectName) async {
    await _restoreCloudflareSession();
    final accountId = _selectedCloudflareAccountId();
    try {
      final response = await _cloudflareRequest(
        'GET',
        '/accounts/$accountId/pages/projects/${Uri.encodeComponent(projectName)}',
      );
      final item = _cloudflareResult(response);
      final name = item['name'] as String?;
      if (name == null || name.isEmpty) return null;
      final project = CloudflareProject.fromJson(item);
      if (!_cloudflareProjects.any((p) => p.name == project.name)) {
        _cloudflareProjects = [..._cloudflareProjects, project];
      }
      return project;
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<bool> hasPendingCloudflareAuth() =>
      _cloudflareAuth.hasPendingAuthorization();

  @override
  Future<void> connectCloudflare() async {
    await _cloudflareAuth.connect();
    _clearCloudflareRuntimeState();
    await _restoreCloudflareSession();
  }

  @override
  Future<void> connectCloudflareWithToken(String token) async {
    final clean = token.trim();
    if (clean.isEmpty) {
      throw const ApiException('لطفاً توکن API کلودفلر را وارد کنید.');
    }
    final accountsResponse = await _cloudflareRequest(
      'GET',
      '/accounts?per_page=50',
      token: clean,
    );
    final accounts = _cloudflareResultList(accountsResponse)
        .whereType<Map<String, dynamic>>()
        .map(CloudflareAccount.fromJson)
        .where((account) => account.id.isNotEmpty)
        .toList();
    if (accounts.isEmpty) {
      throw const ApiException(
        'این توکن به هیچ حساب Cloudflare دسترسی ندارد. مجوز Account Settings: Read را بررسی کنید.',
      );
    }
    await _cloudflareAuth.setApiToken(clean);
    _clearCloudflareRuntimeState();
    _cloudflareToken = clean;
    _cloudflareAccounts = accounts;
    final savedAccountId = await _cloudflareAuth.readPreference('account');
    _cloudflareAccountId = accounts.any((item) => item.id == savedAccountId)
        ? savedAccountId
        : accounts.first.id;
    await _cloudflareAuth.writePreference('account', _cloudflareAccountId!);
    _cloudflareAccountsLoaded = true;
    await getCloudflareProjects();
  }

  @override
  Future<void> completeCloudflareCallback(String callbackUrl) async {
    await _cloudflareAuth.completeAuthorizationWithCallback(callbackUrl);
    _clearCloudflareRuntimeState();
    await _restoreCloudflareSession();
  }

  @override
  Future<void> cancelPendingCloudflareAuth() =>
      _cloudflareAuth.cancelPendingAuthorization();

  @override
  Future<void> disconnectCloudflare() async {
    try {
      await _cloudflareAuth.disconnect();
    } finally {
      _clearCloudflareRuntimeState();
      _cloudflareBuildFiles = const {};
    }
  }

  @override
  Future<void> selectCloudflareAccount(String accountId) async {
    await _restoreCloudflareSession();
    if (!_cloudflareAccounts.any((account) => account.id == accountId)) {
      throw const ApiException('حساب انتخاب‌شده در فهرست حساب‌های متصل نیست.');
    }
    _cloudflareAccountId = accountId;
    await _cloudflareAuth.writePreference('account', accountId);
    await _cloudflareAuth.writePreference('project', '');
    _cloudflareProjectName = null;
    _cloudflareProjectProductionBranch = null;
    _cloudflareProjects = const [];
  }

  @override
  Future<void> selectCloudflareProject(String projectName) async {
    var project = _cloudflareProjects
        .where((item) => item.name == projectName)
        .firstOrNull;
    project ??= await findCloudflareProject(projectName);
    if (project == null) {
      throw const ApiException('پروژه در فهرست Cloudflare Pages پیدا نشد.');
    }
    _cloudflareProjectName = project.name;
    _cloudflareProjectProductionBranch = project.productionBranch;
    await _cloudflareAuth.writePreference('project', project.name);
  }

  @override
  Future<CloudflareProject> createCloudflareProject(String projectName) async {
    await _restoreCloudflareSession();
    final accountId = _selectedCloudflareAccountId();
    final response = await _cloudflareRequest(
      'POST',
      '/accounts/$accountId/pages/projects',
      body: {'name': projectName, 'production_branch': 'main'},
    );
    final created = _cloudflareResult(response);
    final project = CloudflareProject(
      name: created['name'] as String? ?? projectName,
      productionBranch: created['production_branch'] as String? ?? 'main',
      subdomain: created['subdomain'] as String?,
    );
    _cloudflareProjects = [..._cloudflareProjects, project];
    _cloudflareProjectName = project.name;
    _cloudflareProjectProductionBranch = project.productionBranch;
    await _cloudflareAuth.writePreference('project', project.name);
    return project;
  }

  @override
  void setCloudflareBuildFiles(Map<String, Uint8List> files) {
    _cloudflareBuildFiles = Map.unmodifiable(files);
  }

  @override
  Future<CloudflarePublishResult> publishCloudflare(
    String environment, {
    void Function(String message)? onProgress,
  }) async {
    if (environment != 'preview' && environment != 'production') {
      throw const ApiException('محیط انتشار Cloudflare نامعتبر است.');
    }
    _requireCloudflareBuildFiles();
    final accountId = _selectedCloudflareAccountId();
    final projectName = _selectedCloudflareProjectName();
    final projectPath =
        '/accounts/$accountId/pages/projects/${Uri.encodeComponent(projectName)}';
    onProgress?.call('در حال دریافت مجوز موقت بارگذاری از Cloudflare...');
    final uploadTokenResult = _cloudflareResult(
      await _cloudflareRequest('GET', '$projectPath/upload-token'),
    );
    final uploadToken = uploadTokenResult['jwt'] as String?;
    if (uploadToken == null || uploadToken.isEmpty) {
      throw const ApiException(
        'Cloudflare توکن بارگذاری فایل‌ها را برنگرداند.',
      );
    }

    final hashes = <String, ({Uint8List bytes, String contentType})>{};
    final manifest = <String, String>{};
    for (final entry in _cloudflareBuildFiles.entries) {
      final value = base64Encode(entry.value);
      final filename = entry.key.split('/').last;
      final separator = filename.lastIndexOf('.');
      final extension = separator > 0 ? filename.substring(separator + 1) : '';
      // Match Wrangler's Pages asset key so the deployment can serve the blob.
      final hash = blake3Hex(utf8.encode('$value$extension')).substring(0, 32);
      manifest['/${entry.key}'] = hash;
      hashes[hash] = (
        bytes: entry.value,
        contentType: _contentTypeFor(entry.key),
      );
    }
    onProgress?.call('در حال بررسی فایل‌های تغییرکرده...');
    final missingResponse = await _cloudflareRequest(
      'POST',
      '/pages/assets/check-missing',
      token: uploadToken,
      body: {'hashes': hashes.keys.toList()},
    );
    final missingHashes = _cloudflareResultList(
      missingResponse,
    ).whereType<String>().toSet();
    final fileEntries = hashes.entries.toList();
    final totalBytesToUpload = fileEntries
        .where((entry) => missingHashes.contains(entry.key))
        .fold<int>(0, (sum, entry) => sum + entry.value.bytes.length);
    var batch = <Map<String, dynamic>>[];
    var batchSize = 0;
    var uploadedBytes = 0;
    Future<void> sendBatch(List<Map<String, dynamic>> assets) async {
      Future<void> send() => _cloudflareRequest(
        'POST',
        '/pages/assets/upload',
        token: uploadToken,
        body: assets,
      );
      try {
        await send();
      } on ApiException catch (error) {
        if (error.statusCode != 413 &&
            error.statusCode != 502 &&
            error.statusCode != 503 &&
            error.statusCode != 504) {
          rethrow;
        }
        if (assets.length == 1) {
          if (error.statusCode == 413) rethrow;
          await Future<void>.delayed(const Duration(seconds: 1));
          await send();
          return;
        }
        final midpoint = assets.length ~/ 2;
        onProgress?.call('در حال تلاش دوباره با دسته‌های کوچک‌تر...');
        // Upload keys are content hashes. Repeating an upload is safe if a
        // timed-out request had already stored some of its files.
        await sendBatch(assets.sublist(0, midpoint));
        await sendBatch(assets.sublist(midpoint));
      }
    }

    Future<void> uploadBatch() async {
      if (batch.isEmpty) return;
      await sendBatch(batch);
      uploadedBytes += batchSize;
      onProgress?.call(
        'بارگذاری فایل‌ها: ${(uploadedBytes * 100 / (totalBytesToUpload == 0 ? 1 : totalBytesToUpload)).round()}٪',
      );
      batch = [];
      batchSize = 0;
    }

    for (final entry in fileEntries) {
      final hash = entry.key;
      if (!missingHashes.contains(hash)) continue;
      if (batch.isNotEmpty &&
          (batch.length >= _maxCloudflareUploadBatchFiles ||
              batchSize + entry.value.bytes.length >
                  _maxCloudflareUploadBatchBytes)) {
        await uploadBatch();
      }
      batch.add({
        'key': hash,
        'value': base64Encode(entry.value.bytes),
        'metadata': {'contentType': entry.value.contentType},
        'base64': true,
      });
      batchSize += entry.value.bytes.length;
    }
    if (missingHashes.isEmpty) {
      onProgress?.call(
        'تمام فایل‌ها از قبل در Cloudflare موجود هستند؛ در حال ثبت نسخهٔ جدید...',
      );
    } else {
      await uploadBatch();
    }
    onProgress?.call(
      'در حال ثبت پیوند فایل‌ها و آماده‌سازی نسخه نهایی انتشار...',
    );
    await _cloudflareRequest(
      'POST',
      '/pages/assets/upsert-hashes',
      token: uploadToken,
      body: {'hashes': hashes.keys.toList()},
    );

    await _refreshCloudflareBearerToken();
    final request = http.MultipartRequest(
      'POST',
      _cloudflareUri('$projectPath/deployments'),
    );
    request.headers.addAll(_cloudflareHeaders());
    request.fields['manifest'] = jsonEncode(manifest);
    request.fields['branch'] = environment == 'production'
        ? (_cloudflareProjectProductionBranch ?? 'main')
        : 'studio-preview';
    late final Map<String, dynamic> deploymentResponse;
    try {
      final streamed = await _http
          .send(request)
          .timeout(const Duration(minutes: 5));
      final response = await http.Response.fromStream(
        streamed,
      ).timeout(const Duration(minutes: 5));
      deploymentResponse = _parseCloudflareResponse(
        response,
        operation: 'ثبت انتشار',
      );
    } on TimeoutException {
      throw const ApiException(
        'ثبت انتشار ناموفق بود (HTTP 504). Cloudflare در مهلت تعیین‌شده پاسخ نداد.',
        statusCode: 504,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await _cloudflareAuth.clearLocalSession();
        _clearCloudflareRuntimeState();
      }
      rethrow;
    }
    onProgress?.call('Cloudflare استقرار را پذیرفت؛ دریافت نشانی انتشار...');
    var deployment = _cloudflareResult(deploymentResponse);
    String? stageStatus() {
      final stage = deployment['latest_stage'];
      return stage is Map<String, dynamic> ? stage['status'] as String? : null;
    }

    final deploymentId = deployment['id'];
    if (deploymentId is String && deploymentId.isNotEmpty) {
      for (var attempt = 0; attempt < 5; attempt++) {
        if (const {'success', 'failure', 'canceled'}.contains(stageStatus())) {
          break;
        }
        await Future<void>.delayed(const Duration(seconds: 2));
        deployment = _cloudflareResult(await _cloudflareRequest(
          'GET',
          '$projectPath/deployments/${Uri.encodeComponent(deploymentId)}',
        ));
      }
    }
    final rawUrl = deployment['url'] as String?;
    final subdomain = _cloudflareProjects
        .where((project) => project.name == projectName)
        .firstOrNull
        ?.subdomain;
    final pagesHost = RegExp(r'^[a-z0-9-]+\.pages\.dev$');
    final productionAlias = (deployment['aliases'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .map(Uri.tryParse)
        .whereType<Uri>()
        .where((alias) => alias.scheme == 'https' && pagesHost.hasMatch(alias.host))
        .firstOrNull;
    final url = environment == 'production'
        ? (subdomain != null && pagesHost.hasMatch(subdomain)
              ? 'https://$subdomain'
              : productionAlias?.toString() ?? 'https://$projectName.pages.dev')
        : (rawUrl ?? 'https://studio-preview.$projectName.pages.dev');
    final status = stageStatus();
    if (status == 'failure' || status == 'canceled') {
      throw const ApiException('Cloudflare استقرار سایت را تکمیل نکرد.');
    }
    final uploadedFileCount = manifest.values.where(missingHashes.contains).length;
    final unchangedFileCount = manifest.length - uploadedFileCount;
    var verified = false;
    if (status == 'success') {
      onProgress?.call('در حال بررسی دسترسی به نشانی عمومی سایت...');
      try {
        final response = await _http.head(Uri.parse(url))
            .timeout(const Duration(seconds: 10));
        verified = response.statusCode >= 200 && response.statusCode < 300;
      } on http.ClientException {
        // The browser may be unable to reach the public origin.
      } on TimeoutException {
        // Cloudflare can finish deployment before the site responds.
      }
    }
    return CloudflarePublishResult(
      url: url,
      verified: verified,
      providerId: 'cloudflare-pages',
      totalFiles: _cloudflareBuildFiles.length,
      uploadedFiles: uploadedFileCount,
      unchangedFiles: unchangedFileCount,
      message: verified
          ? (uploadedFileCount == 0
                ? 'نسخهٔ جدید روی Cloudflare Pages منتشر شد (تمام $unchangedFileCount فایل از کش ابری استفاده شد).'
                : 'سایت با موفقیت در Cloudflare Pages منتشر شد ($uploadedFileCount فایل تغییریافته آپلود و $unchangedFileCount فایل از قبل استفاده شد).')
          : status == 'success'
                ? 'استقرار Cloudflare موفق بود، اما دسترسی به نشانی عمومی تأیید نشد.'
                : 'استقرار سایت در Cloudflare Pages ثبت شد و در حال فعال‌سازی است.',
      environment: environment,
      projectName: projectName,
      publishedAt: deployment['created_on'] as String?,
    );
  }
}

class CloudflarePublishResult {
  final String url;
  final bool verified;
  final String? message;
  final String? environment;
  final String? projectName;
  final String? publishedAt;
  final String? providerId;
  final int? totalFiles;
  final int? uploadedFiles;
  final int? modifiedFiles;
  final int? unchangedFiles;
  final int? deletedFiles;

  const CloudflarePublishResult({
    required this.url,
    required this.verified,
    this.message,
    this.environment,
    this.projectName,
    this.publishedAt,
    this.providerId,
    this.totalFiles,
    this.uploadedFiles,
    this.modifiedFiles,
    this.unchangedFiles,
    this.deletedFiles,
  });
}
