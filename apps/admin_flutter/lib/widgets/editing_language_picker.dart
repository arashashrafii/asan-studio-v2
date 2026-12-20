import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../state/studio_controller.dart';
import 'studio_ui.dart';

/// Human label for a content-language tag: the registry native name for
/// the tag's language (v1 registry-based choices), falling back to the
/// raw tag for custom tags. Region/script tags keep their full tag so
/// e.g. `en-US` stays distinguishable from `en`.
String contentLanguageLabel(String tag) {
  final primary = tag.split('-').first.toLowerCase();
  for (final def in StudioLocaleRegistry.supported) {
    if (def.code == primary) {
      return primary == tag ? def.nativeName : '${def.nativeName} · $tag';
    }
  }
  return tag;
}

/// Editing-language picker for the pages/collections/items lists
/// (issue #26 P3, Option C). Selecting a language overrides the
/// session editing language without changing dashboard chrome; the
/// initial value follows the UI locale when enabled, else the site
/// default (see `StudioController.editingLanguage`). Hidden for
/// single-language sites, where there is nothing to choose.
class EditingLanguagePicker extends StatelessWidget {
  final StudioController controller;

  const EditingLanguagePicker({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();
    final enabled = data.enabledLanguages;
    if (enabled.length < 2) return const SizedBox.shrink();
    final value = controller.editingLanguage;
    return DropdownButtonFormField<String>(
      key: const ValueKey('editing_language_picker'),
      value: enabled.contains(value) ? value : enabled.first,
      decoration: InputDecoration(
        labelText: l10n.t('contentLang.editingLabel'),
        prefixIcon: const Icon(Icons.language_rounded),
      ),
      items: [
        for (final tag in enabled)
          DropdownMenuItem(value: tag, child: Text(contentLanguageLabel(tag))),
      ],
      onChanged: (tag) {
        if (tag != null) controller.setEditingLanguage(tag);
      },
    );
  }
}

/// Badge shown on a translation-group row whose group has no variant in
/// the editing language.
class MissingTranslationBadge extends StatelessWidget {
  final String languageTag;

  const MissingTranslationBadge({super.key, required this.languageTag});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return StudioStatusBadge(
      label: l10n.tf('contentLang.missingBadge', {'language': languageTag}),
      tone: StudioTone.warning,
      dense: true,
    );
  }
}
