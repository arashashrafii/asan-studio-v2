import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../state/studio_controller.dart';

/// Personal Gemini API key form, shared by Settings and every AI login dialog.
///
/// This is the single implementation behind the "save your own key" path:
/// an obscured key field, the Google AI Studio guide/link, and save/remove
/// actions. Saving or removing a key always tells the user what happened,
/// both inline in this form (`settings.geminiKeySavedMsg` /
/// `settings.geminiKeyClearedMsg`) and through [StudioController.showMessage]
/// so the underlying screen shows the same confirmation.
///
/// The key itself is only passed to [StudioController.saveGeminiApiKey],
/// which stores it in the local secret store (see AiAssistantService).
class GeminiApiKeyField extends StatefulWidget {
  final StudioController controller;

  /// Prefix for widget keys, so the same form can be identified
  /// independently in Settings (`settings_gemini_key_*`, the default) and
  /// in the AI login dialog (`ai_gemini_key_*`).
  final String keyPrefix;

  /// Called after a non-empty key was saved successfully.
  final VoidCallback? onSaved;

  /// Called after the saved key was removed.
  final VoidCallback? onCleared;

  const GeminiApiKeyField({
    super.key,
    required this.controller,
    this.keyPrefix = 'settings_gemini_key',
    this.onSaved,
    this.onCleared,
  });

  @override
  State<GeminiApiKeyField> createState() => _GeminiApiKeyFieldState();
}

class _GeminiApiKeyFieldState extends State<GeminiApiKeyField> {
  final _keyCtrl = TextEditingController();
  bool _saving = false;
  String? _feedback;
  bool _feedbackIsError = false;

  StudioController get controller => widget.controller;

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveKey() async {
    final key = _keyCtrl.text.trim();
    if (key.isEmpty || _saving || controller.busy) return;
    final savedMsg = context.l10n.t('settings.geminiKeySavedMsg');
    setState(() {
      _saving = true;
      _feedback = null;
      _feedbackIsError = false;
    });
    await controller.saveGeminiApiKey(key);
    if (!mounted) return;
    _keyCtrl.clear();
    // Tell the user the key was saved: banner on the underlying screen
    // plus inline feedback in this form (visible even inside a dialog).
    controller.showMessage(savedMsg);
    setState(() {
      _saving = false;
      _feedback = savedMsg;
      _feedbackIsError = false;
    });
    widget.onSaved?.call();
  }

  Future<void> _clearKey() async {
    if (_saving || controller.busy) return;
    final clearedMsg = context.l10n.t('settings.geminiKeyClearedMsg');
    setState(() {
      _saving = true;
      _feedback = null;
      _feedbackIsError = false;
    });
    await controller.clearGeminiApiKey();
    if (!mounted) return;
    _keyCtrl.clear();
    controller.showMessage(clearedMsg);
    setState(() {
      _saving = false;
      _feedback = clearedMsg;
      _feedbackIsError = false;
    });
    widget.onCleared?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final hasKey = controller.hasGeminiApiKey;
    final canSave =
        !_saving && !controller.busy && _keyCtrl.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasKey) ...[
          Text(
            l10n.t('settings.geminiKeySaved'),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.primary),
          ),
          const SizedBox(height: StudioSpacing.sm),
        ],
        TextField(
          key: ValueKey('${widget.keyPrefix}_input'),
          controller: _keyCtrl,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            labelText: l10n.t('settings.geminiKeyLabel'),
            hintText: l10n.t('settings.geminiKeyHint'),
          ),
          onChanged: (_) {
            if (_feedback != null) {
              setState(() => _feedback = null);
            } else {
              setState(() {});
            }
          },
        ),
        const SizedBox(height: StudioSpacing.sm),
        Text(
          l10n.t('settings.geminiKeyGuide'),
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: ValueKey('${widget.keyPrefix}_guide_btn'),
            onPressed: () => launchUrl(
              Uri.parse('https://aistudio.google.com/apikey'),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: Text(l10n.t('settings.geminiKeyCreateBtn')),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.start,
          spacing: StudioSpacing.sm,
          runSpacing: StudioSpacing.sm,
          children: [
            FilledButton.icon(
              key: ValueKey('${widget.keyPrefix}_save_btn'),
              onPressed: canSave ? _saveKey : null,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(l10n.t('settings.geminiKeySaveBtn')),
            ),
            if (hasKey)
              OutlinedButton.icon(
                key: ValueKey('${widget.keyPrefix}_clear_btn'),
                onPressed: (_saving || controller.busy) ? null : _clearKey,
                icon: const Icon(Icons.delete_outline),
                label: Text(l10n.t('settings.geminiKeyClearBtn')),
              ),
          ],
        ),
        if (_feedback != null) ...[
          const SizedBox(height: StudioSpacing.sm),
          Container(
            key: ValueKey('${widget.keyPrefix}_feedback'),
            padding: const EdgeInsets.all(StudioSpacing.sm),
            decoration: BoxDecoration(
              color: _feedbackIsError
                  ? scheme.errorContainer
                  : scheme.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              children: [
                Icon(
                  _feedbackIsError
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 18,
                  color: _feedbackIsError
                      ? scheme.onErrorContainer
                      : scheme.primary,
                ),
                const SizedBox(width: StudioSpacing.sm),
                Expanded(
                  child: Text(
                    _feedback!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _feedbackIsError
                          ? scheme.onErrorContainer
                          : scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
