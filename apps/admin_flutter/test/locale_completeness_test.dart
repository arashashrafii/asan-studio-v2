// Regression guard for dashboard localization completeness
// (docs/ISSUE_FULL_UI_TRANSLATION.md, acceptance #5).
//
// Every supported locale must provide a non-empty translation for every
// key in `enStrings`, with `{placeholder}` multisets matching English
// exactly. A value identical to English is allowed only for keys in the
// explicit allow-list below; this test also fails if an allow-listed key
// stops being identical anywhere, so the list stays minimal and current.
// Adding a key to `en.dart` without translating it everywhere fails here.

import 'package:asan_studio/core/i18n/locales/en.dart';
import 'package:asan_studio/core/i18n/studio_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keys whose value may legitimately be identical to English.
///
/// A: proper nouns / branding / provider names (identical in (almost)
/// every locale by design).
/// B: format / example strings that are not prose.
/// C: language-name label kept invariant so the Persian import option is
///    recognizable in every UI language.
/// D: single-word (or fixed-term) loanwords/cognates whose correct
///    spelling equals the English spelling in the locales that keep them
///    unchanged (e.g. French "Pages", German "Tags", Dutch "Items").
///    Multi-word English phrases must be translated; the few two-word
///    fixed terms in D (`Rich Text`, `Meta Description`, `Edit Item`,
///    `Destination: …`) are standard UI terminology in those locales.
const Set<String> kIdenticalToEnglishAllowed = {
  // A: proper nouns / branding / provider names
  'app.title',
  'ai.badge',
  'publish.providerCloudflare',
  'publish.providerGitHub',
  'publish.providerArvan',
  // B: format / example strings
  'account.emailHint',
  'settings.geminiKeyHint',
  // C: language-name invariant
  'settings.importLangFa',
  // D: cognates / loanwords / fixed terms
  'app.defaultCategory',
  'app.defaultTag',
  'app.edit',
  'app.menuTooltip',
  'app.no',
  'app.themeModeAuto',
  'collections.fieldLink',
  'collections.fieldTextRich',
  'collections.itemsCount',
  'collections.itemsTitle',
  'collections.layoutGrid',
  'collections.layoutMasonry',
  'collections.tagsTitle',
  'collections.textFormatRich',
  'collections.title',
  'github.repositoriesLabel',
  'itemEditor.title',
  'mediaGallery.placementInline',
  'nav.breadcrumbCollection',
  'nav.breadcrumbEditItem',
  'nav.breadcrumbHome',
  'nav.collections',
  'nav.pages',
  'overview.kpiCollections',
  'overview.kpiItems',
  'overview.kpiPages',
  'pageEditor.alignStart',
  'pageEditor.metaDescHelpTitle',
  'pageEditor.sizeMedium',
  'pageEditor.sortManual',
  'pageEditor.viewStyle',
  'pages.title',
  'publish.arvanRegion',
  'publish.ftpPass',
  'publish.ftpPort',
  'publish.ghPublicBadge',
  'publish.githubBranchLabel',
  'publish.resultDestination',
  'richEditor.normal',
  'search.typeCollection',
  'search.typeItem',
  'search.typePage',
  'themePanel.title',
};

List<String> _placeholders(String value) {
  final found =
      RegExp(r'\{[^}]+\}').allMatches(value).map((m) => m.group(0)!).toList()
        ..sort();
  return found;
}

void main() {
  group('locale completeness', () {
    test('registry covers en + fa + 22 world locales', () {
      expect(StudioLocaleRegistry.supported.length, 24);
    });

    test('every locale has exactly the en key set', () {
      final enKeys = enStrings.keys.toSet();
      final problems = <String>[];
      for (final def in StudioLocaleRegistry.supported) {
        final keys = def.strings.keys.toSet();
        final missing = enKeys.difference(keys).toList()..sort();
        final extra = keys.difference(enKeys).toList()..sort();
        if (missing.isNotEmpty) {
          problems.add('${def.code}: missing $missing');
        }
        if (extra.isNotEmpty) {
          problems.add('${def.code}: extra $extra');
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    test('no empty values in any locale', () {
      final problems = <String>[];
      for (final def in StudioLocaleRegistry.supported) {
        for (final entry in def.strings.entries) {
          if (entry.value.trim().isEmpty) {
            problems.add('${def.code}: ${entry.key}');
          }
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    test('placeholder multisets match en for every key', () {
      final problems = <String>[];
      for (final def in StudioLocaleRegistry.supported) {
        if (def.code == 'en') continue;
        for (final entry in enStrings.entries) {
          final value = def.strings[entry.key];
          if (value == null) continue; // reported by key-set test
          final want = _placeholders(entry.value);
          final got = _placeholders(value);
          if (want.join('|') != got.join('|')) {
            problems.add(
              '${def.code}: ${entry.key}: en $want != $got',
            );
          }
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    test('identical-to-English only for allow-listed keys', () {
      final problems = <String>[];
      for (final def in StudioLocaleRegistry.supported) {
        if (def.code == 'en') continue;
        for (final entry in enStrings.entries) {
          final value = def.strings[entry.key];
          if (value != null &&
              value == entry.value &&
              !kIdenticalToEnglishAllowed.contains(entry.key)) {
            problems.add(
              '${def.code}: ${entry.key} is identical to English: '
              '${entry.value}',
            );
          }
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    test('allow-list is minimal, current, and backed by en keys', () {
      // Every allow-listed key must exist in en…
      for (final key in kIdenticalToEnglishAllowed) {
        expect(
          enStrings.containsKey(key),
          isTrue,
          reason: 'allow-listed key missing from en: $key',
        );
      }
      // …and must actually be identical in at least one non-en locale,
      // otherwise it is stale and should be removed from the list.
      final stale = <String>[];
      for (final key in kIdenticalToEnglishAllowed) {
        final usedSomewhere = StudioLocaleRegistry.supported.any(
          (def) =>
              def.code != 'en' && def.strings[key] == enStrings[key],
        );
        if (!usedSomewhere) stale.add(key);
      }
      expect(stale, isEmpty, reason: 'stale allow-list entries: $stale');
    });
  });
}
