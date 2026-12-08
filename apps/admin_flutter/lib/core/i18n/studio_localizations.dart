import 'package:flutter/material.dart';
import 'locales/en.dart';
import 'locales/fa.dart';
import 'locales/world_locales.dart';

/// Definition of a supported UI language.
class StudioLocaleDefinition {
  final String code;
  final String languageCode;
  final String? countryCode;
  final String nativeName;
  final String englishName;
  final TextDirection textDirection;
  final Map<String, String> strings;

  const StudioLocaleDefinition({
    required this.code,
    required this.languageCode,
    this.countryCode,
    required this.nativeName,
    required this.englishName,
    required this.textDirection,
    required this.strings,
  });

  Locale get flutterLocale => (countryCode == null || countryCode!.isEmpty)
      ? Locale(languageCode)
      : Locale(languageCode, countryCode);
}

/// Central registry of all supported languages.
/// English (`en`) is the default language.
class StudioLocaleRegistry {
  StudioLocaleRegistry._();

  static const String defaultLocaleCode = 'en';

  static const StudioLocaleDefinition english = StudioLocaleDefinition(
    code: 'en',
    languageCode: 'en',
    countryCode: 'US',
    nativeName: 'English',
    englishName: 'English',
    textDirection: TextDirection.ltr,
    strings: enStrings,
  );

  static const StudioLocaleDefinition persian = StudioLocaleDefinition(
    code: 'fa',
    languageCode: 'fa',
    countryCode: 'IR',
    nativeName: 'فارسی',
    englishName: 'Persian',
    textDirection: TextDirection.rtl,
    strings: faStrings,
  );

  static StudioLocaleDefinition _world(
    String code,
    String nativeName,
    String englishName, {
    String? countryCode,
    TextDirection textDirection = TextDirection.ltr,
  }) =>
      StudioLocaleDefinition(
        code: code,
        languageCode: code,
        countryCode: countryCode,
        nativeName: nativeName,
        englishName: englishName,
        textDirection: textDirection,
        strings: worldLocaleStrings[code] ?? const {},
      );

  /// Major world languages supported across Material + FlutterQuill + Studio UI.
  static final List<StudioLocaleDefinition> supported = [
    english,
    persian,
    _world('ar', 'العربية', 'Arabic', textDirection: TextDirection.rtl),
    _world('es', 'Español', 'Spanish'),
    _world('fr', 'Français', 'French'),
    _world('de', 'Deutsch', 'German'),
    _world('pt', 'Português', 'Portuguese'),
    _world('it', 'Italiano', 'Italian'),
    _world('ru', 'Русский', 'Russian'),
    _world('tr', 'Türkçe', 'Turkish'),
    _world('zh', '中文', 'Chinese', countryCode: 'CN'),
    _world('ja', '日本語', 'Japanese'),
    _world('ko', '한국어', 'Korean'),
    _world('hi', 'हिन्दी', 'Hindi'),
    _world('ur', 'اردو', 'Urdu', textDirection: TextDirection.rtl),
    _world('id', 'Bahasa Indonesia', 'Indonesian'),
    _world('nl', 'Nederlands', 'Dutch'),
    _world('pl', 'Polski', 'Polish'),
    _world('uk', 'Українська', 'Ukrainian'),
    _world('vi', 'Tiếng Việt', 'Vietnamese'),
    _world('th', 'ไทย', 'Thai'),
    _world('sv', 'Svenska', 'Swedish'),
    _world('bn', 'বাংলা', 'Bengali'),
    _world('he', 'עברית', 'Hebrew', textDirection: TextDirection.rtl),
  ];

  static StudioLocaleDefinition resolve(String? code) {
    final normalized = (code ?? '').trim().toLowerCase();
    for (final def in supported) {
      if (def.code == normalized) return def;
    }
    return english;
  }

  static List<Locale> get supportedFlutterLocales =>
      supported.map((d) => d.flutterLocale).toList(growable: false);
}

class StudioLocalizations {
  final StudioLocaleDefinition definition;

  const StudioLocalizations(this.definition);

  String get code => definition.code;
  TextDirection get textDirection => definition.textDirection;
  bool get isRtl => definition.textDirection == TextDirection.rtl;
  Locale get flutterLocale => definition.flutterLocale;

  static StudioLocalizations _active =
      const StudioLocalizations(StudioLocaleRegistry.english);

  static StudioLocalizations get current => _active;

  static StudioLocalizations of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<StudioLocalizationScope>();
    return scope?.localizations ?? _active;
  }

  static StudioLocalizations setActive(String? code) {
    final resolved = StudioLocaleRegistry.resolve(code);
    _active = StudioLocalizations(resolved);
    return _active;
  }

  String weekdayShort(int isoWeekday) {
    final labels = worldWeekdays[code] ?? worldWeekdays['en']!;
    return labels[(isoWeekday - 1) % 7];
  }

  String t(String key) {
    return definition.strings[key] ??
        StudioLocaleRegistry.english.strings[key] ??
        key;
  }

  String tf(String key, Map<String, Object?> params) {
    var result = t(key);
    params.forEach((paramKey, value) {
      result = result.replaceAll('{$paramKey}', '${value ?? ''}');
    });
    return result;
  }
}

class StudioLocalizationScope extends InheritedWidget {
  final StudioLocalizations localizations;

  const StudioLocalizationScope({
    super.key,
    required this.localizations,
    required super.child,
  });

  @override
  bool updateShouldNotify(StudioLocalizationScope oldWidget) =>
      oldWidget.localizations.code != localizations.code;
}

extension StudioLocalizationBuildContext on BuildContext {
  StudioLocalizations get l10n => StudioLocalizations.of(this);
}
