import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import '../core/interfaces/studio_interfaces.dart';
import '../models/theme_config.dart';
import 'pure_dart_zip.dart';
import 'cloudflare_oauth.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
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

  const CloudflareProject({required this.name, required this.productionBranch});

  factory CloudflareProject.fromJson(Map<String, dynamic> json) =>
      CloudflareProject(
        name: json['name'] as String? ?? '',
        productionBranch: json['productionBranch'] as String? ?? '',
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
  static const _maxCloudflareUploadBatchBytes = 30 * 1024 * 1024;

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
      final streamed = await _http
          .send(request)
          .timeout(const Duration(minutes: 2));
      final response = await http.Response.fromStream(
        streamed,
      ).timeout(const Duration(minutes: 2));
      return _parseCloudflareResponse(response);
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

  Map<String, dynamic> _parseCloudflareResponse(http.Response response) {
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException(
        'Cloudflare پاسخ JSON معتبر برنگرداند (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        'قالب پاسخ Cloudflare معتبر نیست (HTTP ${response.statusCode}).',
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
      throw ApiException(
        messages.isNotEmpty
            ? messages.join('\n')
            : 'درخواست Cloudflare ناموفق بود (HTTP ${response.statusCode}).',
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
    return const ThemeStateInfo(
      selectedTheme: bundledAtelierTheme,
      installedThemes: [bundledAtelierTheme],
      warnings: [],
      configAvailable: true,
    );
  }

  @override
  Future<ThemeStateInfo> selectTheme(String themeId) async {
    if (themeId.trim() != bundledAtelierTheme.id) {
      throw const ApiException('فقط قالب پیش‌فرض atelier نصب و قابل انتخاب است.');
    }
    return getThemeState();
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
        .map(
          (item) => CloudflareProject(
            name: item['name'] as String? ?? '',
            productionBranch: item['production_branch'] as String? ?? 'main',
          ),
        )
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
      final project = CloudflareProject(
        name: name,
        productionBranch: item['production_branch'] as String? ?? 'main',
      );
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

    final hashes = <String, ({Uint8List bytes, String contentType})>{
      for (final entry in _cloudflareBuildFiles.entries)
        sha256.convert(entry.value).toString(): (
          bytes: entry.value,
          contentType: _contentTypeFor(entry.key),
        ),
    };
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
    Future<void> uploadBatch() async {
      if (batch.isEmpty) return;
      await _cloudflareRequest(
        'POST',
        '/pages/assets/upload',
        token: uploadToken,
        body: batch,
      );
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
          batchSize + entry.value.bytes.length >
              _maxCloudflareUploadBatchBytes) {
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

    final manifest = <String, String>{
      for (final entry in _cloudflareBuildFiles.entries)
        '/${entry.key}': sha256.convert(entry.value).toString(),
    };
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
    final streamed = await _http
        .send(request)
        .timeout(const Duration(minutes: 5));
    final response = await http.Response.fromStream(
      streamed,
    ).timeout(const Duration(minutes: 5));
    late final Map<String, dynamic> deploymentResponse;
    try {
      deploymentResponse = _parseCloudflareResponse(response);
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await _cloudflareAuth.clearLocalSession();
        _clearCloudflareRuntimeState();
      }
      rethrow;
    }
    onProgress?.call('Cloudflare استقرار را پذیرفت؛ دریافت نشانی انتشار...');
    final deployment = _cloudflareResult(deploymentResponse);
    final rawUrl = deployment['url'] as String?;
    final aliases = (deployment['aliases'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .where((alias) => alias.startsWith('https://'))
        .toList();
    final url = (environment == 'production' && aliases.isNotEmpty)
        ? aliases.first
        : (rawUrl ?? 'https://$projectName.pages.dev/');
    final latestStage = deployment['latest_stage'];
    final stageStatus = latestStage is Map<String, dynamic>
        ? latestStage['status'] as String?
        : null;
    final uploadedFileCount = _cloudflareBuildFiles.values
        .where(
          (bytes) => missingHashes.contains(sha256.convert(bytes).toString()),
        )
        .length;
    final unchangedFileCount =
        _cloudflareBuildFiles.length - uploadedFileCount;
    final verified =
        stageStatus == 'success' ||
        (rawUrl != null && rawUrl.startsWith('https://'));
    return CloudflarePublishResult(
      url: url,
      verified: verified,
      providerId: 'cloudflare-pages',
      totalFiles: _cloudflareBuildFiles.length,
      uploadedFiles: uploadedFileCount,
      unchangedFiles: unchangedFileCount,
      message: stageStatus == 'success'
          ? (uploadedFileCount == 0
                ? 'نسخهٔ جدید روی Cloudflare Pages منتشر شد (تمام $unchangedFileCount فایل از کش ابری استفاده شد).'
                : 'سایت با موفقیت در Cloudflare Pages منتشر شد ($uploadedFileCount فایل تغییریافته آپلود و $unchangedFileCount فایل از قبل استفاده شد).')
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
