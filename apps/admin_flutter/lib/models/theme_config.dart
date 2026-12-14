import 'dart:convert';
import 'dart:typed_data';

class InstalledTheme {
  final String id;
  final String name;
  final String version;
  final String description;
  final List<String> categories;
  final String contractVersion;
  final String bundleUrl;
  final bool compatible;
  final String status;
  final String? error;
  final String? previewUrl;
  final String? bundleSha256;
  final String? sampleUrl;
  final String? repository;
  final String sourceSubdirectory;
  final Map<String, String> tokens;
  final Uint8List? previewBytes;

  String get category => categories.isNotEmpty ? categories.first : 'general';

  const InstalledTheme({
    required this.id,
    required this.name,
    required this.version,
    this.description = '',
    this.categories = const ['general'],
    this.contractVersion = '1',
    this.bundleUrl = '',
    this.compatible = true,
    this.status = 'installed',
    this.error,
    this.previewUrl,
    this.bundleSha256,
    this.sampleUrl,
    this.repository,
    this.sourceSubdirectory = '',
    this.tokens = const {
      'background': '#f5f2eb',
      'foreground': '#272b27',
      'accent': '#9b4937',
    },
    this.previewBytes,
  });

  static List<String> parseCategories(
    dynamic rawCategories,
    dynamic rawCategory,
  ) {
    final result = <String>[];
    void addValue(String? value) {
      if (value == null) return;
      final trimmed = value.trim();
      if (trimmed.isNotEmpty && !result.contains(trimmed)) {
        result.add(trimmed);
      }
    }

    if (rawCategories is List) {
      for (final item in rawCategories) {
        if (item is String) addValue(item);
      }
    } else if (rawCategories is String) {
      for (final part in rawCategories.split(',')) {
        addValue(part);
      }
    }
    if (rawCategory is String) {
      addValue(rawCategory);
    }
    return result.isEmpty ? const ['general'] : List.unmodifiable(result);
  }

  factory InstalledTheme.fromJson(Map<String, dynamic> json) {
    final rawTokens = json['tokens'];
    final tokens = <String, String>{};
    if (rawTokens is Map) {
      rawTokens.forEach((key, value) {
        if (key is String && value is String && value.trim().isNotEmpty) {
          tokens[key] = value.trim();
        }
      });
    }
    Uint8List? previewBytes;
    final b64 = json['previewBase64'];
    if (b64 is String && b64.isNotEmpty) {
      try {
        previewBytes = base64Decode(b64);
      } catch (_) {}
    }
    final id = (json['id'] as String? ?? 'asan-starter').trim();
    final rawPreviewUrl = json['previewUrl'] as String?;
    final rawPreview = json['preview'] as String?;
    String? previewUrl = rawPreviewUrl?.trim();
    if ((previewUrl == null || previewUrl.isEmpty) &&
        rawPreview != null &&
        rawPreview.trim().startsWith('https://')) {
      previewUrl = rawPreview.trim();
    }
    if (previewUrl != null && previewUrl.isEmpty) {
      previewUrl = null;
    }

    return InstalledTheme(
      id: id.isEmpty ? 'asan-starter' : id,
      name: (json['name'] as String? ?? 'AsanStarter').trim(),
      version: (json['version'] as String? ?? '1.0.0').trim(),
      description: (json['description'] as String? ?? '').trim(),
      categories: parseCategories(json['categories'], json['category']),
      contractVersion: (json['studioContractVersion'] as String? ?? '1').trim(),
      bundleUrl: (json['bundle'] as String? ?? '').trim(),
      compatible: json['compatible'] as bool? ?? true,
      status: (json['status'] as String? ?? 'installed').trim(),
      error: json['error'] as String?,
      previewUrl: previewUrl,
      bundleSha256: (json['bundleSha256'] as String?)?.trim(),
      sampleUrl: (json['sample'] as String?)?.trim(),
      repository: (json['repository'] as String?)?.trim(),
      sourceSubdirectory: ((json['sourceSubdirectory'] as String?) ?? '')
          .trim()
          .replaceAll('\\', '/')
          .replaceAll(RegExp(r'^/+|/+$'), ''),
      tokens: tokens.isEmpty ? bundledAsanStarterTheme.tokens : tokens,
      previewBytes: previewBytes,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'version': version,
    if (description.isNotEmpty) 'description': description,
    'category': category,
    'categories': categories,
    'studioContractVersion': contractVersion,
    'compatible': compatible,
    'status': status,
    if (error != null && error!.isNotEmpty) 'error': error,
    if (bundleUrl.isNotEmpty) 'bundle': bundleUrl,
    if (bundleSha256 != null && bundleSha256!.isNotEmpty)
      'bundleSha256': bundleSha256,
    if (previewUrl != null && previewUrl!.isNotEmpty) 'previewUrl': previewUrl,
    if (sampleUrl != null && sampleUrl!.isNotEmpty) 'sample': sampleUrl,
    if (repository != null && repository!.isNotEmpty) 'repository': repository,
    if (sourceSubdirectory.isNotEmpty)
      'sourceSubdirectory': sourceSubdirectory,
    if (tokens.isNotEmpty) 'tokens': tokens,
  };

  InstalledTheme copyWith({
    String? status,
    bool? compatible,
    String? error,
    String? bundleSha256,
    bool clearError = false,
  }) => InstalledTheme(
    id: id,
    name: name,
    version: version,
    description: description,
    categories: categories,
    contractVersion: contractVersion,
    bundleUrl: bundleUrl,
    compatible: compatible ?? this.compatible,
    status: status ?? this.status,
    error: clearError ? null : (error ?? this.error),
    previewUrl: previewUrl,
    bundleSha256: bundleSha256 ?? this.bundleSha256,
    sampleUrl: sampleUrl,
    repository: repository,
    sourceSubdirectory: sourceSubdirectory,
    tokens: tokens,
    previewBytes: previewBytes,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InstalledTheme && other.id == id && other.version == version);

  @override
  int get hashCode => Object.hash(id, version);
}

class ThemeWarning {
  final String severity; // 'warning' | 'error'
  final String message;

  const ThemeWarning({required this.severity, required this.message});

  factory ThemeWarning.fromJson(Map<String, dynamic> json) => ThemeWarning(
    severity: json['severity'] as String? ?? 'warning',
    message: json['message'] as String? ?? '',
  );
}

class ThemeStateInfo {
  final InstalledTheme selectedTheme;
  final List<InstalledTheme> installedThemes;
  final List<ThemeWarning> warnings;
  final bool configAvailable;

  const ThemeStateInfo({
    required this.selectedTheme,
    required this.installedThemes,
    this.warnings = const [],
    this.configAvailable = true,
  });

  factory ThemeStateInfo.fromJson(Map<String, dynamic> json) => ThemeStateInfo(
    selectedTheme: InstalledTheme.fromJson(
      (json['selectedTheme'] as Map<String, dynamic>?) ?? const {},
    ),
    installedThemes: (json['installedThemes'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(InstalledTheme.fromJson)
        .toList(),
    warnings: (json['warnings'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ThemeWarning.fromJson)
        .toList(),
    configAvailable: json['configAvailable'] as bool? ?? true,
  );
}

const bundledAsanStarterTheme = InstalledTheme(
  id: 'asan-starter',
  name: 'AsanStarter',
  version: '1.0.0',
  categories: ['starter', 'portfolio'],
  description:
      'Official bilingual (English/Persian) Starter & default Hugo theme for Asan Studio with light/dark modes and offline assets',
  repository: 'https://github.com/arashashrafii/asan-starter-theme',
  tokens: {
    'background': '#f5f2eb',
    'foreground': '#272b27',
    'accent': '#9b4937',
  },
);
