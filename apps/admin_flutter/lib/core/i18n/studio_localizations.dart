import 'package:flutter/material.dart';
import 'locales/en.dart';
import 'locales/fa.dart';

/// Definition of a supported UI language.
///
/// To add a new language to Asan Studio:
/// 1. Create a single translation resource file under `lib/core/i18n/locales/<lang>.dart`.
/// 2. Register a [StudioLocaleDefinition] entry in [StudioLocaleRegistry.supported].
class StudioLocaleDefinition {
  final String code;
  final String languageCode;
  final String countryCode;
  final String nativeName;
  final String englishName;
  final TextDirection textDirection;
  final Map<String, String> strings;

  const StudioLocaleDefinition({
    required this.code,
    required this.languageCode,
    required this.countryCode,
    required this.nativeName,
    required this.englishName,
    required this.textDirection,
    required this.strings,
  });

  Locale get flutterLocale => Locale(languageCode, countryCode);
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

  /// Add new language definitions here; the language selector and localizer
  /// discover them automatically from this single list.
  static const List<StudioLocaleDefinition> supported = [
    english,
    persian,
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
