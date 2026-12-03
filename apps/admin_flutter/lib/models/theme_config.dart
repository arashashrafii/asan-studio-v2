class InstalledTheme {
  final String id;
  final String name;
  final String version;

  const InstalledTheme({
    required this.id,
    required this.name,
    required this.version,
  });

  factory InstalledTheme.fromJson(Map<String, dynamic> json) => InstalledTheme(
        id: json['id'] as String? ?? 'atelier',
        name: json['name'] as String? ?? 'Atelier',
        version: json['version'] as String? ?? '1.0.0',
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'version': version};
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
);
