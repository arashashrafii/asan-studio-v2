import 'dart:convert';
import 'dart:typed_data';

class InstalledTheme {
  final String id;
  final String name;
  final String version;
  final String description;
  final String category;
  final String contractVersion;
  final String bundleUrl;
  final bool compatible;
  final String status;
  final String? error;
  final String? previewUrl;
  final String? bundleSha256;
  final String? sampleUrl;
  final Map<String, String> tokens;
  final Uint8List? previewBytes;

  const InstalledTheme({
    required this.id,
    required this.name,
    required this.version,
    this.description = '',
    this.category = 'عمومی',
    this.contractVersion = '1',
    this.bundleUrl = '',
    this.compatible = true,
    this.status = 'installed',
    this.error,
    this.previewUrl,
    this.bundleSha256,
    this.sampleUrl,
    this.tokens = const {
      'background': '#f5f2eb',
      'foreground': '#272b27',
      'accent': '#9b4937',
    },
    this.previewBytes,
  });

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
    final id = (json['id'] as String? ?? 'atelier').trim();
    return InstalledTheme(
      id: id.isEmpty ? 'atelier' : id,
      name: (json['name'] as String? ?? 'Atelier').trim(),
      version: (json['version'] as String? ?? '1.0.0').trim(),
      description: (json['description'] as String? ?? '').trim(),
      category: (json['category'] as String? ?? 'عمومی').trim(),
      contractVersion: (json['studioContractVersion'] as String? ?? '1').trim(),
      bundleUrl: (json['bundle'] as String? ?? '').trim(),
      compatible: json['compatible'] as bool? ?? true,
      status: (json['status'] as String? ?? 'installed').trim(),
      error: json['error'] as String?,
      previewUrl: json['previewUrl'] as String?,
      bundleSha256: json['bundleSha256'] as String?,
      sampleUrl: json['sample'] as String?,
      tokens: tokens.isEmpty ? bundledAtelierTheme.tokens : tokens,
      previewBytes: previewBytes,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'version': version,
    if (description.isNotEmpty) 'description': description,
    'category': category,
    'studioContractVersion': contractVersion,
    if (bundleUrl.isNotEmpty) 'bundle': bundleUrl,
    if (tokens.isNotEmpty) 'tokens': tokens,
  };

  InstalledTheme copyWith({String? status}) => InstalledTheme(
    id: id, name: name, version: version, description: description,
    category: category, contractVersion: contractVersion, bundleUrl: bundleUrl,
    compatible: compatible, status: status ?? this.status, error: error,
    previewUrl: previewUrl, bundleSha256: bundleSha256, sampleUrl: sampleUrl,
    tokens: tokens, previewBytes: previewBytes,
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

const bundledAtelierTheme = InstalledTheme(
  id: 'atelier',
  name: 'Atelier',
  version: '1.0.0',
  description: 'گالری و پورتفولیوی هنری با تایپوگرافی کلاسیک و فضای کاغذی آرام',
  tokens: {
    'background': '#f5f2eb',
    'foreground': '#272b27',
    'accent': '#9b4937',
  },
);
