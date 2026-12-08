import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../state/studio_controller.dart';

/// Compact language selector available in AppBars across all screens.
class LanguageSelectorButton extends StatelessWidget {
  final StudioController controller;

  const LanguageSelectorButton({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final active = StudioLocaleRegistry.resolve(controller.localeCode);
    final scheme = Theme.of(context).colorScheme;

    return Tooltip(
      message: l10n.t('lang.tooltip'),
      child: PopupMenuButton<String>(
        key: const ValueKey('language_selector_button'),
        position: PopupMenuPosition.under,
        constraints: const BoxConstraints(maxHeight: 440, minWidth: 220),
        onSelected: (code) async {
          await controller.setLocale(code);
        },
        itemBuilder: (context) => [
          for (final lang in StudioLocaleRegistry.supported)
            PopupMenuItem<String>(
              key: ValueKey('lang_option_${lang.code}'),
              value: lang.code,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    child: lang.code == active.code
                        ? Icon(Icons.check_rounded, size: 18, color: scheme.primary)
                        : null,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      lang.englishName == lang.nativeName
                          ? lang.nativeName
                          : '${lang.nativeName} (${lang.englishName})',
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: lang.code == active.code
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: scheme.outlineVariant),
            color: scheme.surfaceContainerLowest,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.translate_rounded, size: 17, color: scheme.primary),
              const SizedBox(width: 6),
              Text(
                active.code.toUpperCase(),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.arrow_drop_down_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-width card used inside SettingsScreen to choose UI language.
class LanguageSettingsCard extends StatefulWidget {
  final StudioController controller;

  const LanguageSettingsCard({
    super.key,
    required this.controller,
  });

  @override
  State<LanguageSettingsCard> createState() => _LanguageSettingsCardState();
}

class _LanguageSettingsCardState extends State<LanguageSettingsCard> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final activeCode = widget.controller.localeCode;
    final scheme = Theme.of(context).colorScheme;
    final q = _query.trim().toLowerCase();
    final filtered = StudioLocaleRegistry.supported.where((lang) {
      if (q.isEmpty) return true;
      return lang.code.toLowerCase().contains(q) ||
          lang.englishName.toLowerCase().contains(q) ||
          lang.nativeName.toLowerCase().contains(q);
    }).toList(growable: false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(StudioSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.translate_rounded, color: scheme.primary),
                const SizedBox(width: StudioSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.t('lang.settingsTitle'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: StudioSpacing.xs),
            Text(
              l10n.t('lang.settingsSubtitle'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: StudioSpacing.md),
            TextField(
              key: const ValueKey('settings_lang_search'),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                hintText: l10n.t('lang.selectLabel'),
                isDense: true,
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: StudioSpacing.md),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: StudioSpacing.sm,
                  runSpacing: StudioSpacing.sm,
                  children: [
                    for (final lang in filtered)
                      ChoiceChip(
                        key: ValueKey('settings_lang_${lang.code}'),
                        selected: lang.code == activeCode,
                        label: Text(
                          lang.englishName == lang.nativeName
                              ? lang.nativeName
                              : '${lang.nativeName} (${lang.englishName})',
                        ),
                        onSelected: (_) => widget.controller.setLocale(lang.code),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
