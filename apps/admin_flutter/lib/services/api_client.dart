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

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

const defaultThemeRepository = String.fromEnvironment('ASAN_THEME_REPOSITORY', defaultValue: '');
const defaultThemeVersion = String.fromEnvironment('ASAN_THEME_VERSION', defaultValue: '1.0.0');

Future<List<InstalledTheme>> discoverThemeCatalog({String? repository}) async {
  final store = OfflineStore();
  final repo = repository ?? defaultThemeRepository;
  try {
    if (repo.isEmpty) throw StateError('Theme repository is not configured');
    final forks = <dynamic>[];
    for (var page = 1; ; page++) {
      final response = await http.get(Uri.parse('https://api.github.com/repos/$repo/forks?per_page=100&sort=newest&page=$page'), headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) throw StateError('GitHub returned ${response.statusCode}');
      final batch = jsonDecode(response.body) as List<dynamic>;
      forks.addAll(batch);
      if (batch.length < 100) break;
    }
    final catalog = <InstalledTheme>[];
    for (final fork in forks.whereType<Map<String, dynamic>>()) {
      final fullName = fork['full_name'] as String?;
      if (fullName == null) continue;
      final branch = (fork['default_branch'] as String?) ?? 'main';
      final raw = await http.get(Uri.https('raw.githubusercontent.com', '/$fullName/$branch/theme.json')).timeout(const Duration(seconds: 5));
      if (raw.statusCode == 200) {
        try {
          final manifest = Map<String, dynamic>.from(jsonDecode(raw.body) as Map);
          manifest['bundle'] ??= 'https://github.com/$fullName/releases/download/v${manifest['version']}/theme.zip';
          manifest['repository'] = fullName;
          manifest['status'] = 'available';
          final compatible = manifest['studioContractVersion'] == '1' && (manifest['bundleSha256'] is String) && (manifest['bundle'] is String);
          manifest['compatible'] = compatible;
          catalog.add(InstalledTheme.fromJson(manifest));
        } catch (_) {
          catalog.add(InstalledTheme(id: fullName.split('/').last.toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]'), '-'), name: fullName, version: '—', compatible: false, status: 'invalid-manifest', error: 'theme.json معتبر نیست'));
        }
      }
    }
    await store.writeThemeCatalog(jsonEncode(catalog.map((t) => t.toJson()).toList()));
    return catalog;
  } catch (_) {
    final cached = await store.readThemeCatalog();
    if (cached == null) return const [];
    try { return (jsonDecode(cached) as List).whereType<Map<String, dynamic>>().map(InstalledTheme.fromJson).toList(); } catch (_) { return const []; }
  }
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
  }) : _http = httpClient ?? http.Client(),
       _cloudflareAuth = cloudflareAuth ?? CloudflareOAuthSession();

  @override
  bool get cloudflareOAuthConfigured => _cloudflareAuth.configured;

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

  @override
  Future<ThemeStateInfo> getThemeState() async {
    final discovered = await listLocalHugoThemes();
    final themes = discovered.isNotEmpty
        ? discovered
        : const [bundledAtelierTheme];
    final store = OfflineStore();
    final bundled = await loadBundledTheme(defaultThemeVersion);
    registerLocalThemeBundle('atelier', bundled);
    final cachedThemes = <InstalledTheme>[];
    for (final saved in themes.where((theme) => theme.id != 'atelier')) {
      final bytes = await store.readInstalledThemeBundle(saved.id);
      if (bytes != null) {
        registerLocalThemeBundle(saved.id, base64Decode(bytes));
        cachedThemes.add(saved.copyWith(status: 'installed'));
      }
    }
    final catalog = await discoverThemeCatalog();
    final catalogInstalled = <InstalledTheme>[];
    for (final item in catalog) {
      final saved = await store.readInstalledThemeBundle(item.id);
      if (saved != null) {
        registerLocalThemeBundle(item.id, base64Decode(saved));
        catalogInstalled.add(item.copyWith(status: 'installed'));
      }
    }
    return ThemeStateInfo(
      selectedTheme: themes.first,
      installedThemes: [...themes, ...cachedThemes.where((candidate) => !themes.any((installed) => installed.id == candidate.id)), ...catalogInstalled.where((candidate) => !themes.any((installed) => installed.id == candidate.id) && !cachedThemes.any((installed) => installed.id == candidate.id)), ...catalog.where((candidate) => !themes.any((installed) => installed.id == candidate.id) && !cachedThemes.any((installed) => installed.id == candidate.id) && !catalogInstalled.any((installed) => installed.id == candidate.id))],
      warnings: const [],
      configAvailable: true,
    );
  }

  @override
  Future<ThemeStateInfo> selectTheme(String themeId) async {
    final discovered = await listLocalHugoThemes();
    final themes = discovered.isNotEmpty
        ? discovered
        : const [bundledAtelierTheme];
    final normalized = themeId.trim();
    final catalog = await OfflineStore().readInstalledThemeBundle(normalized);
    if (catalog != null) {
      registerLocalThemeBundle(normalized, base64Decode(catalog));
    }
    final match = themes.where((t) => t.id == normalized).firstOrNull ??
        (catalog != null
            ? InstalledTheme(id: normalized, name: normalized, version: '1.0.0', status: 'installed')
            : null);
    if (match == null) {
      throw ApiException('قالب «$normalized» در فهرست قالب‌های Hugo نصب نیست.');
    }
    return ThemeStateInfo(
      selectedTheme: match,
      installedThemes: themes,
      warnings: const [],
      configAvailable: true,
    );
  }

  Future<InstalledTheme> installTheme(InstalledTheme theme) async {
    if (!theme.compatible || theme.bundleUrl.isEmpty) throw ApiException('این قالب مانیفست یا بستهٔ سازگار ندارد.');
    final response = await http.get(Uri.parse(theme.bundleUrl)).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) throw ApiException('دریافت بستهٔ قالب ناموفق بود (${response.statusCode}).');
    final bytes = response.bodyBytes;
    if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4b) throw ApiException('بستهٔ دریافتی ZIP معتبر نیست.');
    if (theme.bundleSha256 == null || theme.bundleSha256!.isEmpty || sha256.convert(bytes).toString() != theme.bundleSha256) {
      throw ApiException('هش بسته با مانیفست تطبیق ندارد.');
    }
    final old = await OfflineStore().readInstalledThemeBundle(theme.id);
    registerLocalThemeBundle(theme.id, bytes);
    final validation = await buildWithLocalHugo(jsonEncode(ContentV2.empty().toJson()), const {}, themeId: theme.id);
    if (validation == null || !validation.containsKey('index.html')) {
      if (old != null) registerLocalThemeBundle(theme.id, base64Decode(old));
      throw ApiException('قالب با موتور Hugo این برنامه ساخته نشد؛ قالب فعال تغییر نکرد.');
    }
    final store = OfflineStore();
    try { await store.writeInstalledThemeBundle(theme.id, base64Encode(bytes)); }
    catch (e) {
      if (old != null) registerLocalThemeBundle(theme.id, base64Decode(old));
      throw ApiException('ذخیرهٔ آفلاین بستهٔ قالب ناموفق بود: $e');
    }
    return theme.copyWith(status: 'installed');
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
