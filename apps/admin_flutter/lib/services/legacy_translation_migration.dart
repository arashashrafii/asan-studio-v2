// Issue #26 P5 — legacy suffixed-translation migration (pure service).
//
// Sites imported before phase A merged EN+FA samples as unrelated records:
// non-primary copies carry `-<lang>` suffixes on ids and slugs
// (`page-about-fa` / `about-fa`, `col-projects-fa`), no language tags and no
// translation groups. Since phase A they load as default-language
// own-group records, so their paths (`/about-fa/`) are preserved but they
// are not linked translations.
//
// This file contains the whole migration as pure functions over
// [ContentV2] (no persistence, no BuildContext, no auto-apply on load):
//
// * [detectLegacyTranslationPairs] scans for legacy suffix pairs and
//   returns a deterministic proposal list for user review.
// * [applyLegacyTranslationPairs] applies a confirmed subset atomically:
//   it builds the transformed content, validates it, and returns either
//   the new content or the validation issues (nothing is written by the
//   caller on failure).
//
// Detection heuristics (see Appendix C of
// docs/ISSUE_MULTILINGUAL_CONTENT_MANAGEMENT.md):
//
// * A *secondary candidate* is an untagged record (resolved language ==
//   site default and resolved group == own id) whose id and/or slug ends
//   with `-<tag>`, where `<tag>` is a known language suffix: a registry
//   code ([StudioLocaleRegistry] codes), an enabled content language, or
//   the primary subtag of an enabled tag. Exactly one trailing suffix
//   segment group is considered (longest candidate first, so `en-US`
//   beats `en` on `about-en-us`).
// * Its *base counterpart* is the record whose id equals the id base, or
//   whose slug (collections: slug or routeBase) equals the slug base.
//   Both records must be legacy-untagged. Without a counterpart there is
//   no proposal — a bare language-like suffix is never proposed alone.
// * Items are only proposed inside a paired collection group: the
//   secondary item must sit in the secondary collection of a collection
//   proposal and its counterpart in that proposal's primary collection.
// * A proposal is *ambiguous* (starts unchecked in the review dialog)
//   when: multiple primary candidates exist, id and slug bases point at
//   different/nonexistent records, the suffix tags on id/slug/routeBase
//   disagree, the detected language equals the site default, several
//   enabled tags share the suffix's primary subtag, the primary is itself
//   a legacy secondary (chain), or two secondaries claim the same primary
//   in the same language. Ambiguous pairs are never auto-selected;
//   confirming one still goes through full validation at apply time.
//
// Apply semantics (per confirmed pair): the secondary gets
// `language = detected tag`, `translationGroupId = primary's resolved
// group` (following chains to the root primary), and its slug/routeBase
// loses exactly the one detected suffix. The primary gets its resolved
// (default) language and `translationGroupId = its own id` made explicit.
// Record ids never change, so backups and references stay stable. Items
// of confirmed pairs are rewired to the collection variant matching the
// item's language inside the paired collection group (a confirmed item
// without a same-language collection variant fails the whole apply).
// Pages of confirmed pairs have their collectionView blocks rewired so
// `collectionId`/`itemId` resolve to the variant matching the page's
// language. `enabledLanguages` gains every detected tag. Titles, content
// and blocks are otherwise untouched, and records in unselected pairs
// keep their exact stored form.

import '../core/i18n/studio_localizations.dart';
import '../models/content_v2.dart';

/// Kind of record a legacy pair links.
enum LegacyRecordKind { page, collection, item }

/// Reason codes recorded on ambiguous proposals (see file header). They
/// are stable identifiers for tests/tooling; the review UI shows one
/// generic localized warning instead of translating each code.
const legacyAmbiguityConflictingSuffixTags = 'conflictingSuffixTags';
const legacyAmbiguityDetectedIsDefault = 'detectedLanguageIsDefault';
const legacyAmbiguityMultipleCandidates = 'multiplePrimaryCandidates';
const legacyAmbiguityIdBaseMismatch = 'idBaseMismatch';
const legacyAmbiguitySlugBaseMismatch = 'slugBaseMismatch';
const legacyAmbiguityRouteBaseMismatch = 'routeBaseBaseMismatch';
const legacyAmbiguityMultipleEnabledForPrimary =
    'multipleEnabledTagsForPrimary';
const legacyAmbiguityPrimaryIsSecondary = 'primaryIsLegacySecondary';
const legacyAmbiguityDuplicateSecondary = 'duplicateSecondaryForPrimary';

/// One proposed (or confirmed) legacy translation pairing.
class LegacyTranslationPair {
  final LegacyRecordKind kind;
  final String primaryId;
  final String secondaryId;

  /// Normalized language detected from the legacy suffix.
  final String detectedLanguage;
  final bool isAmbiguous;
  final List<String> ambiguityReasons;

  /// Every primary candidate considered, primary first choice included,
  /// sorted by id. Longer than one only for ambiguous proposals.
  final List<String> candidatePrimaryIds;

  /// Display labels captured at detection time (title/name, slug fallback).
  final String primaryLabel;
  final String secondaryLabel;
  final String primarySlug;
  final String secondarySlug;

  /// Slug the secondary will carry after apply (suffix stripped once).
  final String newSlug;

  /// Collections only: routeBase after apply (suffix stripped once).
  final String? newRouteBase;

  /// Human-readable old/new addresses for the review dialog, e.g.
  /// `/about-fa/` → `/fa/about/`.
  final String oldPath;
  final String newPath;

  const LegacyTranslationPair({
    required this.kind,
    required this.primaryId,
    required this.secondaryId,
    required this.detectedLanguage,
    required this.isAmbiguous,
    required this.ambiguityReasons,
    required this.candidatePrimaryIds,
    required this.primaryLabel,
    required this.secondaryLabel,
    required this.primarySlug,
    required this.secondarySlug,
    required this.newSlug,
    this.newRouteBase,
    required this.oldPath,
    required this.newPath,
  });

  /// Stable selection key used by the review dialog and apply.
  String get key => '${kind.name}:$secondaryId';

  LegacyTranslationPair withAdditionalReasons(List<String> reasons) {
    if (reasons.isEmpty) return this;
    final merged = <String>[...ambiguityReasons];
    for (final reason in reasons) {
      if (!merged.contains(reason)) merged.add(reason);
    }
    return LegacyTranslationPair(
      kind: kind,
      primaryId: primaryId,
      secondaryId: secondaryId,
      detectedLanguage: detectedLanguage,
      isAmbiguous: true,
      ambiguityReasons: merged,
      candidatePrimaryIds: candidatePrimaryIds,
      primaryLabel: primaryLabel,
      secondaryLabel: secondaryLabel,
      primarySlug: primarySlug,
      secondarySlug: secondarySlug,
      newSlug: newSlug,
      newRouteBase: newRouteBase,
      oldPath: oldPath,
      newPath: newPath,
    );
  }
}

/// Deterministic detection result: pages, then collections, then items,
/// each sorted by secondary id.
class LegacyMigrationDetection {
  final List<LegacyTranslationPair> pairs;

  const LegacyMigrationDetection(this.pairs);

  bool get hasProposals => pairs.isNotEmpty;
  List<LegacyTranslationPair> get pagePairs => pairs
      .where((pair) => pair.kind == LegacyRecordKind.page)
      .toList(growable: false);
  List<LegacyTranslationPair> get collectionPairs => pairs
      .where((pair) => pair.kind == LegacyRecordKind.collection)
      .toList(growable: false);
  List<LegacyTranslationPair> get itemPairs => pairs
      .where((pair) => pair.kind == LegacyRecordKind.item)
      .toList(growable: false);
}

/// Outcome of [applyLegacyTranslationPairs]. On failure [content] is null
/// and [issues] carries the localized validation messages; the caller
/// must write nothing.
class LegacyMigrationApplyResult {
  final bool ok;
  final ContentV2? content;
  final List<ContentValidationIssue> issues;
  final List<LegacyTranslationPair> appliedPairs;
  final List<String> addedLanguages;

  const LegacyMigrationApplyResult({
    required this.ok,
    this.content,
    this.issues = const [],
    this.appliedPairs = const [],
    this.addedLanguages = const [],
  });
}

class _SuffixMatch {
  final String tag;
  final String base;
  final bool primaryAmbiguous;

  const _SuffixMatch({
    required this.tag,
    required this.base,
    required this.primaryAmbiguous,
  });
}

/// Candidate suffix strings (lower-cased) mapped to their canonical tag.
/// Registry primaries resolve to the unique enabled tag sharing the
/// primary when there is exactly one (`-en` on an `en-US` site → `en-US`);
/// several enabled tags sharing a primary mark the match ambiguous.
Map<String, ({String tag, bool primaryAmbiguous})> _suffixCandidates(
  List<String> enabledLanguages,
) {
  final enabledByPrimary = <String, List<String>>{};
  for (final tag in enabledLanguages) {
    final primary = tag.split('-').first.toLowerCase();
    (enabledByPrimary[primary] ??= []).add(tag);
  }
  ({String tag, bool primaryAmbiguous}) forPrimary(String primary) {
    final matches = enabledByPrimary[primary] ?? const <String>[];
    if (matches.contains(primary))
      return (tag: primary, primaryAmbiguous: false);
    if (matches.length == 1)
      return (tag: matches.single, primaryAmbiguous: false);
    if (matches.length > 1) return (tag: primary, primaryAmbiguous: true);
    return (tag: primary, primaryAmbiguous: false);
  }

  final candidates = <String, ({String tag, bool primaryAmbiguous})>{};
  for (final def in StudioLocaleRegistry.supported) {
    candidates[def.code] = forPrimary(def.code);
  }
  for (final entry in enabledByPrimary.entries) {
    candidates.putIfAbsent(entry.key, () => forPrimary(entry.key));
  }
  // Full enabled tags (e.g. `en-us`) win over primary entries.
  for (final tag in enabledLanguages) {
    candidates[tag.toLowerCase()] = (tag: tag, primaryAmbiguous: false);
  }
  return candidates;
}

_SuffixMatch? _matchSuffix(
  String value,
  Map<String, ({String tag, bool primaryAmbiguous})> candidates,
  List<String> sortedCandidates,
) {
  final lower = value.toLowerCase();
  for (final candidate in sortedCandidates) {
    final suffix = '-$candidate';
    if (lower.endsWith(suffix)) {
      final base = value.substring(0, value.length - suffix.length);
      if (base.isEmpty) return null;
      final resolved = candidates[candidate]!;
      return _SuffixMatch(
        tag: resolved.tag,
        base: base,
        primaryAmbiguous: resolved.primaryAmbiguous,
      );
    }
  }
  return null;
}

bool _isLegacyUntagged(
  String language,
  String groupId,
  String id,
  String def,
) =>
    resolveLanguageTag(language, def) == def &&
    resolveTranslationGroup(groupId, id) == id;

String _primaryLabel(String label, String slug) =>
    label.trim().isNotEmpty ? label : slug;

String _languagePrefix(String tag, String def) =>
    normalizeLanguageTag(tag) == def ? '' : '/${tag.toLowerCase()}';

class _DetectedSecondary {
  final String detectedLanguage;
  final bool primaryAmbiguous;
  final bool conflictingTags;
  final String? idBase;
  final String? slugBase;
  final String? routeBaseBase;

  const _DetectedSecondary({
    required this.detectedLanguage,
    required this.primaryAmbiguous,
    required this.conflictingTags,
    this.idBase,
    this.slugBase,
    this.routeBaseBase,
  });
}

_DetectedSecondary? _detectSecondary({
  required String id,
  required String slug,
  String? routeBase,
  required Map<String, ({String tag, bool primaryAmbiguous})> candidates,
  required List<String> sortedCandidates,
}) {
  final idMatch = _matchSuffix(id, candidates, sortedCandidates);
  final slugMatch = _matchSuffix(slug, candidates, sortedCandidates);
  final routeMatch = routeBase == null
      ? null
      : _matchSuffix(routeBase, candidates, sortedCandidates);
  if (idMatch == null && slugMatch == null && routeMatch == null) {
    return null;
  }
  final tags = <String>{
    if (idMatch != null) idMatch.tag,
    if (slugMatch != null) slugMatch.tag,
    if (routeMatch != null) routeMatch.tag,
  };
  // Slug identity wins for the (ambiguous) conflicting-tags case; the
  // proposal is flagged either way.
  final detected = slugMatch?.tag ?? routeMatch?.tag ?? idMatch?.tag ?? '';
  return _DetectedSecondary(
    detectedLanguage: detected,
    primaryAmbiguous:
        (idMatch?.primaryAmbiguous ?? false) ||
        (slugMatch?.primaryAmbiguous ?? false) ||
        (routeMatch?.primaryAmbiguous ?? false),
    conflictingTags: tags.length > 1,
    idBase: idMatch?.base,
    slugBase: slugMatch?.base,
    routeBaseBase: routeMatch?.base,
  );
}

/// Scans [content] for legacy suffix pairs. Pure and deterministic; see
/// the file header for the heuristics and ambiguity rules.
LegacyMigrationDetection detectLegacyTranslationPairs(ContentV2 content) {
  final def = content.defaultLanguage;
  final enabled = content.enabledLanguages;
  final candidates = _suffixCandidates(enabled);
  final sortedCandidates = candidates.keys.toList()
    ..sort((a, b) {
      final byLength = b.length.compareTo(a.length);
      return byLength != 0 ? byLength : a.compareTo(b);
    });

  List<String> baseReasons(_DetectedSecondary secondary) => [
    if (secondary.conflictingTags) legacyAmbiguityConflictingSuffixTags,
    if (secondary.detectedLanguage == def) legacyAmbiguityDetectedIsDefault,
    if (secondary.primaryAmbiguous) legacyAmbiguityMultipleEnabledForPrimary,
  ];

  // ---- Collections first: item detection needs the collection pairing.
  final collectionPairs = <LegacyTranslationPair>[];
  final collectionsById = {for (final c in content.collections) c.id: c};
  for (final record in content.collections) {
    if (!_isLegacyUntagged(
      record.language,
      record.translationGroupId,
      record.id,
      def,
    )) {
      continue;
    }
    final secondary = _detectSecondary(
      id: record.id,
      slug: record.slug,
      routeBase: record.routeBase,
      candidates: candidates,
      sortedCandidates: sortedCandidates,
    );
    if (secondary == null) continue;
    final matches = content.collections.where((other) {
      if (other.id == record.id) return false;
      if (!_isLegacyUntagged(
        other.language,
        other.translationGroupId,
        other.id,
        def,
      )) {
        return false;
      }
      return (secondary.idBase != null && other.id == secondary.idBase) ||
          (secondary.slugBase != null &&
              (other.slug == secondary.slugBase ||
                  other.routeBase == secondary.slugBase)) ||
          (secondary.routeBaseBase != null &&
              (other.routeBase == secondary.routeBaseBase ||
                  other.slug == secondary.routeBaseBase));
    }).toList();
    if (matches.isEmpty) continue;
    CollectionV2? idMatch;
    if (secondary.idBase != null) {
      for (final match in matches) {
        if (match.id == secondary.idBase) idMatch = match;
      }
    }
    matches.sort((a, b) => a.id.compareTo(b.id));
    final primary = idMatch ?? matches.first;
    final reasons = <String>[
      ...baseReasons(secondary),
      if (matches.length > 1) legacyAmbiguityMultipleCandidates,
      if (secondary.idBase != null && primary.id != secondary.idBase)
        legacyAmbiguityIdBaseMismatch,
      if (secondary.slugBase != null &&
          primary.slug != secondary.slugBase &&
          primary.routeBase != secondary.slugBase)
        legacyAmbiguitySlugBaseMismatch,
      if (secondary.routeBaseBase != null &&
          primary.routeBase != secondary.routeBaseBase &&
          primary.slug != secondary.routeBaseBase)
        legacyAmbiguityRouteBaseMismatch,
    ];
    final newSlug = secondary.slugBase ?? record.slug;
    final newRouteBase = secondary.routeBaseBase ?? record.routeBase;
    final reasonsDeduped = reasons.toSet().toList();
    collectionPairs.add(
      LegacyTranslationPair(
        kind: LegacyRecordKind.collection,
        primaryId: primary.id,
        secondaryId: record.id,
        detectedLanguage: secondary.detectedLanguage,
        isAmbiguous: reasonsDeduped.isNotEmpty,
        ambiguityReasons: reasonsDeduped,
        candidatePrimaryIds: matches.map((m) => m.id).toList(growable: false),
        primaryLabel: _primaryLabel(primary.name, primary.slug),
        secondaryLabel: _primaryLabel(record.name, record.slug),
        primarySlug: primary.slug,
        secondarySlug: record.slug,
        newSlug: newSlug,
        newRouteBase: newRouteBase,
        oldPath: '/${record.routeBase}/',
        newPath:
            '${_languagePrefix(secondary.detectedLanguage, def)}/$newRouteBase/',
      ),
    );
  }

  // ---- Pages.
  final pagePairs = <LegacyTranslationPair>[];
  for (final record in content.pages) {
    if (!_isLegacyUntagged(
      record.language,
      record.translationGroupId,
      record.id,
      def,
    )) {
      continue;
    }
    final secondary = _detectSecondary(
      id: record.id,
      slug: record.slug,
      candidates: candidates,
      sortedCandidates: sortedCandidates,
    );
    if (secondary == null) continue;
    final matches = content.pages.where((other) {
      if (other.id == record.id) return false;
      if (!_isLegacyUntagged(
        other.language,
        other.translationGroupId,
        other.id,
        def,
      )) {
        return false;
      }
      return (secondary.idBase != null && other.id == secondary.idBase) ||
          (secondary.slugBase != null && other.slug == secondary.slugBase);
    }).toList();
    if (matches.isEmpty) continue;
    PageV2? idMatch;
    if (secondary.idBase != null) {
      for (final match in matches) {
        if (match.id == secondary.idBase) idMatch = match;
      }
    }
    matches.sort((a, b) => a.id.compareTo(b.id));
    final primary = idMatch ?? matches.first;
    final reasons = <String>{
      ...baseReasons(secondary),
      if (matches.length > 1) legacyAmbiguityMultipleCandidates,
      if (secondary.idBase != null && primary.id != secondary.idBase)
        legacyAmbiguityIdBaseMismatch,
      if (secondary.slugBase != null && primary.slug != secondary.slugBase)
        legacyAmbiguitySlugBaseMismatch,
    }.toList();
    final newSlug = secondary.slugBase ?? record.slug;
    pagePairs.add(
      LegacyTranslationPair(
        kind: LegacyRecordKind.page,
        primaryId: primary.id,
        secondaryId: record.id,
        detectedLanguage: secondary.detectedLanguage,
        isAmbiguous: reasons.isNotEmpty,
        ambiguityReasons: reasons,
        candidatePrimaryIds: matches.map((m) => m.id).toList(growable: false),
        primaryLabel: _primaryLabel(primary.title, primary.slug),
        secondaryLabel: _primaryLabel(record.title, record.slug),
        primarySlug: primary.slug,
        secondarySlug: record.slug,
        newSlug: newSlug,
        oldPath: '/${record.slug}/',
        newPath:
            '${_languagePrefix(secondary.detectedLanguage, def)}/$newSlug/',
      ),
    );
  }

  // ---- Items, scoped to paired collections.
  final collectionPairBySecondary = <String, LegacyTranslationPair>{
    for (final pair in collectionPairs) pair.secondaryId: pair,
  };
  final itemPairs = <LegacyTranslationPair>[];
  for (final record in content.items) {
    if (!_isLegacyUntagged(
      record.language,
      record.translationGroupId,
      record.id,
      def,
    )) {
      continue;
    }
    final collectionPair = collectionPairBySecondary[record.collectionId];
    if (collectionPair == null) continue;
    final secondary = _detectSecondary(
      id: record.id,
      slug: record.slug,
      candidates: candidates,
      sortedCandidates: sortedCandidates,
    );
    if (secondary == null) continue;
    final matches = content.items.where((other) {
      if (other.id == record.id) return false;
      if (other.collectionId != collectionPair.primaryId) return false;
      if (!_isLegacyUntagged(
        other.language,
        other.translationGroupId,
        other.id,
        def,
      )) {
        return false;
      }
      return (secondary.idBase != null && other.id == secondary.idBase) ||
          (secondary.slugBase != null && other.slug == secondary.slugBase);
    }).toList();
    if (matches.isEmpty) continue;
    CollectionItemV2? idMatch;
    if (secondary.idBase != null) {
      for (final match in matches) {
        if (match.id == secondary.idBase) idMatch = match;
      }
    }
    matches.sort((a, b) => a.id.compareTo(b.id));
    final primary = idMatch ?? matches.first;
    final reasons = <String>{
      ...baseReasons(secondary),
      if (matches.length > 1) legacyAmbiguityMultipleCandidates,
      if (secondary.idBase != null && primary.id != secondary.idBase)
        legacyAmbiguityIdBaseMismatch,
      if (secondary.slugBase != null && primary.slug != secondary.slugBase)
        legacyAmbiguitySlugBaseMismatch,
    }.toList();
    final newSlug = secondary.slugBase ?? record.slug;
    final secondaryCollection = collectionsById[record.collectionId];
    final newRouteBase =
        collectionPair.newRouteBase ??
        collectionsById[collectionPair.primaryId]?.routeBase ??
        '';
    itemPairs.add(
      LegacyTranslationPair(
        kind: LegacyRecordKind.item,
        primaryId: primary.id,
        secondaryId: record.id,
        detectedLanguage: secondary.detectedLanguage,
        isAmbiguous: reasons.isNotEmpty,
        ambiguityReasons: reasons,
        candidatePrimaryIds: matches.map((m) => m.id).toList(growable: false),
        primaryLabel: _primaryLabel(primary.title ?? '', primary.slug),
        secondaryLabel: _primaryLabel(record.title ?? '', record.slug),
        primarySlug: primary.slug,
        secondarySlug: record.slug,
        newSlug: newSlug,
        oldPath:
            '/${secondaryCollection?.routeBase ?? record.collectionId}/${record.slug}/',
        newPath:
            '${_languagePrefix(secondary.detectedLanguage, def)}/$newRouteBase/$newSlug/',
      ),
    );
  }

  // ---- Post passes: chains and duplicate claims.
  final all = <LegacyTranslationPair>[
    ...pagePairs,
    ...collectionPairs,
    ...itemPairs,
  ];
  final secondaryIdsByKind = <LegacyRecordKind, Set<String>>{
    for (final kind in LegacyRecordKind.values)
      kind: all
          .where((pair) => pair.kind == kind)
          .map((pair) => pair.secondaryId)
          .toSet(),
  };
  final claimCounts = <String, int>{};
  for (final pair in all) {
    final claim =
        '${pair.kind.name}:${pair.primaryId}:${pair.detectedLanguage}';
    claimCounts[claim] = (claimCounts[claim] ?? 0) + 1;
  }
  final finalized = <LegacyTranslationPair>[];
  for (final pair in all) {
    final extra = <String>[
      if (secondaryIdsByKind[pair.kind]!.contains(pair.primaryId))
        legacyAmbiguityPrimaryIsSecondary,
      if ((claimCounts['${pair.kind.name}:${pair.primaryId}:${pair.detectedLanguage}'] ??
              0) >
          1)
        legacyAmbiguityDuplicateSecondary,
    ];
    finalized.add(pair.withAdditionalReasons(extra));
  }
  finalized.sort((a, b) {
    final byKind = a.kind.index.compareTo(b.kind.index);
    return byKind != 0 ? byKind : a.secondaryId.compareTo(b.secondaryId);
  });
  return LegacyMigrationDetection(finalized);
}

/// Applies the pairs whose [LegacyTranslationPair.key] is in
/// [confirmedKeys]. Pure: on any failure the result carries no content
/// and the input is untouched (records are immutable value objects).
LegacyMigrationApplyResult applyLegacyTranslationPairs(
  ContentV2 content,
  List<LegacyTranslationPair> pairs,
  Set<String> confirmedKeys,
) {
  final confirmed = pairs
      .where((pair) => confirmedKeys.contains(pair.key))
      .toList(growable: false);
  if (confirmed.isEmpty) {
    return LegacyMigrationApplyResult(ok: true, content: content);
  }
  final def = content.defaultLanguage;

  LegacyTranslationPair? confirmedSecondary(
    LegacyRecordKind kind,
    String secondaryId,
  ) {
    for (final pair in confirmed) {
      if (pair.kind == kind && pair.secondaryId == secondaryId) return pair;
    }
    return null;
  }

  bool isConfirmedPrimary(LegacyRecordKind kind, String recordId) =>
      confirmed.any((pair) => pair.kind == kind && pair.primaryId == recordId);

  String rootGroupId(LegacyRecordKind kind, String primaryId) {
    var current = primaryId;
    final seen = <String>{};
    while (true) {
      final step = confirmedSecondary(kind, current);
      if (step == null || !seen.add(current)) break;
      current = step.primaryId;
    }
    final root = switch (kind) {
      LegacyRecordKind.page =>
        content.pages.where((p) => p.id == current).firstOrNull,
      LegacyRecordKind.collection =>
        content.collections.where((c) => c.id == current).firstOrNull,
      LegacyRecordKind.item =>
        content.items.where((i) => i.id == current).firstOrNull,
    };
    return switch (root) {
      PageV2 page => page.resolvedTranslationGroupId,
      CollectionV2 collection => collection.resolvedTranslationGroupId,
      CollectionItemV2 item => item.resolvedTranslationGroupId,
      _ => current,
    };
  }

  // Collections: tag/group/slug transforms.
  final newCollections = <CollectionV2>[
    for (final collection in content.collections)
      if (confirmedSecondary(LegacyRecordKind.collection, collection.id)
          case final pair?)
        collection.copyWith(
          language: pair.detectedLanguage,
          translationGroupId: rootGroupId(
            LegacyRecordKind.collection,
            pair.primaryId,
          ),
          slug: pair.newSlug,
          routeBase: pair.newRouteBase ?? collection.routeBase,
        )
      else if (isConfirmedPrimary(LegacyRecordKind.collection, collection.id))
        collection.copyWith(
          language: resolveLanguageTag(collection.language, def),
          translationGroupId: collection.id,
        )
      else
        collection,
  ];

  // Items: tag/group/slug first; collectionId rewiring below.
  final taggedItems = <CollectionItemV2>[
    for (final item in content.items)
      if (confirmedSecondary(LegacyRecordKind.item, item.id) case final pair?)
        item.copyWith(
          language: pair.detectedLanguage,
          translationGroupId: rootGroupId(
            LegacyRecordKind.item,
            pair.primaryId,
          ),
          slug: pair.newSlug,
        )
      else if (isConfirmedPrimary(LegacyRecordKind.item, item.id))
        item.copyWith(
          language: resolveLanguageTag(item.language, def),
          translationGroupId: item.id,
        )
      else
        item,
  ];

  // Pages: tag/group/slug first; block rewiring below.
  final taggedPages = <PageV2>[
    for (final page in content.pages)
      if (confirmedSecondary(LegacyRecordKind.page, page.id) case final pair?)
        page.copyWith(
          language: pair.detectedLanguage,
          translationGroupId: rootGroupId(
            LegacyRecordKind.page,
            pair.primaryId,
          ),
          slug: pair.newSlug,
        )
      else if (isConfirmedPrimary(LegacyRecordKind.page, page.id))
        page.copyWith(
          language: resolveLanguageTag(page.language, def),
          translationGroupId: page.id,
        )
      else
        page,
  ];

  // Variant indexes over the transformed (pre-rewire) records.
  String variantKey(String group, String language) => '$group|$language';
  String langOf(String tag) => resolveLanguageTag(tag, def);
  final collectionVariant = <String, CollectionV2>{};
  for (final collection in newCollections) {
    collectionVariant.putIfAbsent(
      variantKey(
        collection.resolvedTranslationGroupId,
        langOf(collection.language),
      ),
      () => collection,
    );
  }
  final itemVariant = <String, CollectionItemV2>{};
  for (final item in taggedItems) {
    itemVariant.putIfAbsent(
      variantKey(item.resolvedTranslationGroupId, langOf(item.language)),
      () => item,
    );
  }
  final collectionsByIdNew = {for (final c in newCollections) c.id: c};
  final itemsByIdNew = {for (final i in taggedItems) i.id: i};

  // Item rewiring: confirmed-pair items must land in the collection
  // variant matching their language. Anything else would silently drop
  // the item from generated output, so it fails the whole apply.
  final pairItemIds = <String>{
    for (final pair in confirmed)
      if (pair.kind == LegacyRecordKind.item) ...[
        pair.primaryId,
        pair.secondaryId,
      ],
  };
  final l10n = StudioLocalizations.current;
  final newItems = <CollectionItemV2>[];
  for (final item in taggedItems) {
    if (!pairItemIds.contains(item.id)) {
      newItems.add(item);
      continue;
    }
    final itemLang = langOf(item.language);
    final currentCollection = collectionsByIdNew[item.collectionId];
    final target = currentCollection == null
        ? null
        : collectionVariant[variantKey(
            currentCollection.resolvedTranslationGroupId,
            itemLang,
          )];
    if (target == null) {
      return LegacyMigrationApplyResult(
        ok: false,
        issues: [
          ContentValidationIssue(
            'items.collectionId',
            l10n.t('migration.collectionLangMismatch'),
          ),
        ],
      );
    }
    newItems.add(item.copyWith(collectionId: target.id));
  }

  // Page block rewiring for pages in confirmed pairs: collectionView
  // collectionId/itemId resolve to the variant in the page's language.
  final pairPageIds = <String>{
    for (final pair in confirmed)
      if (pair.kind == LegacyRecordKind.page) ...[
        pair.primaryId,
        pair.secondaryId,
      ],
  };
  final newPages = <PageV2>[
    for (final page in taggedPages)
      if (!pairPageIds.contains(page.id))
        page
      else
        page.copyWith(
          blocks: [
            for (final block in page.blocks)
              if (block is CollectionViewPageBlock)
                _rewireCollectionViewBlock(
                  block,
                  langOf(page.language),
                  collectionsByIdNew,
                  itemsByIdNew,
                  collectionVariant,
                  itemVariant,
                  variantKey,
                )
              else
                block,
          ],
        ),
  ];

  // Enabled languages gain every confirmed detected tag.
  final enabled = [...content.enabledLanguages];
  final added = <String>[];
  final sortedConfirmed = [...confirmed]
    ..sort((a, b) {
      final byTag = a.detectedLanguage.compareTo(b.detectedLanguage);
      return byTag != 0 ? byTag : a.key.compareTo(b.key);
    });
  for (final pair in sortedConfirmed) {
    final tag = normalizeLanguageTag(pair.detectedLanguage);
    if (tag.isNotEmpty && !enabled.contains(tag)) {
      enabled.add(tag);
      added.add(tag);
    }
  }

  final transformed = content.copyWith(
    site: content.site.copyWith(enabledLanguages: enabled),
    pages: newPages,
    collections: newCollections,
    items: newItems,
  );
  final issues = validateContentV2(transformed);
  if (issues.isNotEmpty) {
    return LegacyMigrationApplyResult(ok: false, issues: issues);
  }
  return LegacyMigrationApplyResult(
    ok: true,
    content: transformed,
    appliedPairs: confirmed,
    addedLanguages: added,
  );
}

CollectionViewPageBlock _rewireCollectionViewBlock(
  CollectionViewPageBlock block,
  String pageLang,
  Map<String, CollectionV2> collectionsById,
  Map<String, CollectionItemV2> itemsById,
  Map<String, CollectionV2> collectionVariant,
  Map<String, CollectionItemV2> itemVariant,
  String Function(String, String) variantKey,
) {
  var collectionId = block.collectionId;
  final referencedCollection = collectionsById[block.collectionId];
  if (referencedCollection != null) {
    final target =
        collectionVariant[variantKey(
          referencedCollection.resolvedTranslationGroupId,
          pageLang,
        )];
    if (target != null) collectionId = target.id;
  }
  String? itemId = block.itemId;
  final referencedItem = block.itemId == null ? null : itemsById[block.itemId];
  if (referencedItem != null) {
    final target =
        itemVariant[variantKey(
          referencedItem.resolvedTranslationGroupId,
          pageLang,
        )];
    if (target != null) itemId = target.id;
  }
  if (collectionId == block.collectionId && itemId == block.itemId) {
    return block;
  }
  return block.copyWith(collectionId: collectionId, itemId: itemId);
}
