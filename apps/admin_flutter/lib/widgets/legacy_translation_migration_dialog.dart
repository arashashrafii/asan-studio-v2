import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../services/legacy_translation_migration.dart';
import '../state/studio_controller.dart';
import 'editing_language_picker.dart';
import 'studio_ui.dart';

/// Review dialog for legacy suffixed translations (issue #26 P5).
///
/// Lists the deterministic pairing proposals from
/// [detectLegacyTranslationPairs], grouped by record kind. Unambiguous
/// pairs start checked; ambiguous pairs start unchecked and are marked
/// "Needs review" — nothing is ever auto-linked. Applying runs the pure
/// [applyLegacyTranslationPairs] transform through the controller: the
/// result is validated before anything is written, and on failure the
/// localized error stays visible in the dialog with content untouched.
///
/// Returns true when pairs were applied, null/false otherwise.
Future<bool?> showLegacyTranslationMigrationDialog(
  BuildContext context,
  StudioController controller,
) async {
  final detection = controller.legacyMigrationDetection;
  if (detection == null || !detection.hasProposals) return null;
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _LegacyTranslationMigrationDialog(
      controller: controller,
      detection: detection,
    ),
  );
}

class _LegacyTranslationMigrationDialog extends StatefulWidget {
  final StudioController controller;
  final LegacyMigrationDetection detection;

  const _LegacyTranslationMigrationDialog({
    required this.controller,
    required this.detection,
  });

  @override
  State<_LegacyTranslationMigrationDialog> createState() =>
      _LegacyTranslationMigrationDialogState();
}

class _LegacyTranslationMigrationDialogState
    extends State<_LegacyTranslationMigrationDialog> {
  late final Set<String> _selected;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Safe default: unambiguous pairs start checked, ambiguous pairs
    // start unchecked and must be confirmed deliberately.
    _selected = {
      for (final pair in widget.detection.pairs)
        if (!pair.isAmbiguous) pair.key,
    };
  }

  void _apply() {
    final l10n = context.l10n;
    final error = widget.controller.applyLegacyMigration(Set.of(_selected));
    if (error != null) {
      setState(() {
        _error = l10n.tf('migration.applyFailed', {'error': error});
      });
      return;
    }
    widget.controller.showMessage(
      l10n.tf('migration.appliedSuccess', {'count': _selected.length}),
    );
    Navigator.of(context).pop(true);
  }

  Widget _section(
    BuildContext context,
    String title,
    List<LegacyTranslationPair> pairs,
  ) {
    if (pairs.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: StudioSpacing.md),
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        for (final pair in pairs)
          CheckboxListTile(
            key: ValueKey('migration_pair_${pair.key}'),
            value: _selected.contains(pair.key),
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (checked) {
              setState(() {
                if (checked == true) {
                  _selected.add(pair.key);
                } else {
                  _selected.remove(pair.key);
                }
              });
            },
            title: Text(pair.primaryLabel),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(pair.secondaryLabel),
                Text(
                  '${pair.oldPath} → ${pair.newPath}',
                  textDirection: TextDirection.ltr,
                ),
                Text(contentLanguageLabel(pair.detectedLanguage)),
                if (pair.isAmbiguous) ...[
                  const SizedBox(height: StudioSpacing.xs),
                  StudioStatusBadge(
                    label: l10n.t('migration.ambiguousBadge'),
                    tone: StudioTone.warning,
                    dense: true,
                  ),
                  const SizedBox(height: StudioSpacing.xs),
                  Text(
                    l10n.t('migration.ambiguousHint'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detection = widget.detection;
    return AlertDialog(
      icon: Icon(
        Icons.link_rounded,
        color: Theme.of(context).colorScheme.primary,
        size: StudioIconSize.xl,
      ),
      title: Text(l10n.t('migration.dialogTitle')),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.t('migration.dialogDesc'),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _section(
                      context,
                      l10n.t('pages.title'),
                      detection.pagePairs,
                    ),
                    _section(
                      context,
                      l10n.t('collections.title'),
                      detection.collectionPairs,
                    ),
                    _section(
                      context,
                      l10n.t('collections.itemsTitle'),
                      detection.itemPairs,
                    ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: StudioSpacing.sm),
              Text(
                _error!,
                key: const ValueKey('migration_apply_error'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.t('app.cancel')),
        ),
        FilledButton.icon(
          key: const ValueKey('migration_apply_btn'),
          onPressed: _selected.isEmpty ? null : _apply,
          icon: const Icon(Icons.check_rounded, size: StudioIconSize.md),
          label: Text(
            l10n.tf('migration.applyButton', {'count': _selected.length}),
          ),
        ),
      ],
    );
  }
}
