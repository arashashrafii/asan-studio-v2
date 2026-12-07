import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../services/ai_assistant_service.dart';
import '../state/studio_controller.dart';

class HelpButton extends StatelessWidget {
  final String title;
  final String description;
  final double? iconSize;
  final StudioController? controller;
  final String? routeContext;

  const HelpButton({
    super.key,
    required this.title,
    required this.description,
    this.iconSize,
    this.controller,
    this.routeContext,
  });

  static Future<void> showHelpPopup(
    BuildContext context, {
    required String title,
    required String description,
    StudioController? controller,
    String? routeContext,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _HelpDialog(
        title: title,
        description: description,
        controller: controller,
        routeContext: routeContext,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return IconButton(
      tooltip: l10n.t('ai.helpGlobalTooltip'),
      visualDensity: VisualDensity.compact,
      icon: Icon(
        Icons.help_outline_rounded,
        size: iconSize ?? (StudioIconSize.lg - 2),
        color: theme.colorScheme.onSurfaceVariant,
      ),
      onPressed: () => showHelpPopup(
        context,
        title: title,
        description: description,
        controller: controller,
        routeContext: routeContext,
      ),
    );
  }
}

/// AppBar button offering instant contextual help + interactive Gemini Q&A anywhere.
class AiHelpAppBarButton extends StatelessWidget {
  final StudioController controller;
  final String? topicTitle;
  final String? topicDescription;

  const AiHelpAppBarButton({
    super.key,
    required this.controller,
    this.topicTitle,
    this.topicDescription,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = topicTitle ?? l10n.t('ai.helpGlobalTitle');
    final description = topicDescription ?? l10n.t('ai.helpGlobalDescription');
    return Tooltip(
      message: l10n.t('ai.helpGlobalTooltip'),
      child: IconButton(
        key: const ValueKey('global_ai_help_button'),
        onPressed: () => HelpButton.showHelpPopup(
          context,
          title: title,
          description: description,
          controller: controller,
          routeContext: controller.currentRoute,
        ),
        icon: const Icon(Icons.help_outline_rounded),
      ),
    );
  }
}

class _HelpDialog extends StatefulWidget {
  final String title;
  final String description;
  final StudioController? controller;
  final String? routeContext;

  const _HelpDialog({
    required this.title,
    required this.description,
    this.controller,
    this.routeContext,
  });

  @override
  State<_HelpDialog> createState() => _HelpDialogState();
}

class _HelpDialogState extends State<_HelpDialog> {
  final _questionCtrl = TextEditingController();
  final List<AiChatMessage> _history = [];
  bool _asking = false;
  String? _error;

  @override
  void dispose() {
    _questionCtrl.dispose();
    super.dispose();
  }

  Future<void> _askAi() async {
    final ctrl = widget.controller;
    final question = _questionCtrl.text.trim();
    if (ctrl == null || question.isEmpty || _asking) return;
    _questionCtrl.clear();
    setState(() {
      _history.add(AiChatMessage(role: 'user', content: question));
      _asking = true;
      _error = null;
    });
    try {
      final result = await ctrl.chatWithAi(
        messages: _history,
        helpContext: {
          'topic': widget.title,
          'description': widget.description,
          'route': widget.routeContext ?? ctrl.currentRoute,
        },
      );
      if (!mounted) return;
      setState(() {
        _history.add(AiChatMessage(role: 'assistant', content: result.reply));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final hasAi = widget.controller != null;

    return AlertDialog(
      icon: Icon(
        Icons.help_outline_rounded,
        color: theme.colorScheme.primary,
        size: StudioIconSize.xl,
      ),
      title: Text(widget.title),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: hasAi ? 520 : 420,
          maxHeight: 520,
        ),
        child: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.description),
                if (hasAi) ...[
                  const SizedBox(height: StudioSpacing.lg),
                  const Divider(height: 1),
                  const SizedBox(height: StudioSpacing.md),
                  Row(
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: StudioIconSize.sm,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: StudioSpacing.xs),
                      Text(
                        l10n.t('ai.helpAskTitle'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  if (_history.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(StudioSpacing.sm),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerLow,
                        borderRadius: StudioRadius.medium,
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final msg in _history) ...[
                            Align(
                              alignment: msg.role == 'user'
                                  ? AlignmentDirectional.centerEnd
                                  : AlignmentDirectional.centerStart,
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  vertical: StudioSpacing.xs,
                                ),
                                padding: const EdgeInsets.all(StudioSpacing.sm),
                                decoration: BoxDecoration(
                                  color: msg.role == 'user'
                                      ? theme.colorScheme.primaryContainer
                                      : theme.colorScheme.surface,
                                  borderRadius: StudioRadius.small,
                                ),
                                child: SelectableText(
                                  msg.content,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: StudioSpacing.sm),
                  ],
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: StudioSpacing.xs),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('ai_help_question_input'),
                          controller: _questionCtrl,
                          enabled: !_asking,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: l10n.t('ai.helpAskHint'),
                          ),
                          onSubmitted: (_) => _askAi(),
                        ),
                      ),
                      const SizedBox(width: StudioSpacing.sm),
                      FilledButton.tonalIcon(
                        key: const ValueKey('ai_help_send_btn'),
                        onPressed: _asking ? null : _askAi,
                        icon: _asking
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 16),
                        label: Text(
                          _asking ? l10n.t('ai.thinking') : l10n.t('ai.send'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        FilledButton.tonalIcon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.check_rounded, size: StudioIconSize.md),
          label: Text(l10n.t('app.close')),
        ),
      ],
    );
  }
}
