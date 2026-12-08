import 'package:flutter/material.dart';
import '../core/help/asan_studio_guide.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../services/ai_assistant_service.dart';
import '../state/studio_controller.dart';
import 'account_signin_dialog.dart';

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
    bool showFullGuideByDefault = false,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _HelpDialog(
        title: title,
        description: description,
        controller: controller,
        routeContext: routeContext,
        showFullGuideByDefault: showFullGuideByDefault,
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

/// AppBar button offering the complete Asan Studio guide + AI Q&A anywhere.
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
          showFullGuideByDefault: true,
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
  final bool showFullGuideByDefault;

  const _HelpDialog({
    required this.title,
    required this.description,
    this.controller,
    this.routeContext,
    this.showFullGuideByDefault = false,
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

    final signedIn = await ensureAiGoogleSignIn(context, ctrl);
    if (!signedIn || !mounted) return;

    final l10n = context.l10n;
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
          'guideContext': AsanStudioGuide.promptContext(l10n.code),
        },
      );
      if (!mounted) return;
      final stepsText = result.steps.isNotEmpty
          ? '\n\n${result.steps.asMap().entries.map((e) => '${e.key + 1}. ${e.value}').join('\n')}'
          : '';
      setState(() {
        _history.add(
          AiChatMessage(role: 'assistant', content: '${result.reply}$stepsText'),
        );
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
    final guideSections = AsanStudioGuide.sectionsFor(l10n.code);

    return AlertDialog(
      icon: Icon(
        Icons.help_outline_rounded,
        color: theme.colorScheme.primary,
        size: StudioIconSize.xl,
      ),
      title: Text(widget.title),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: hasAi ? 580 : 460,
          maxHeight: 560,
        ),
        child: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.description),
                const SizedBox(height: StudioSpacing.md),
                Container(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerLow,
                    borderRadius: StudioRadius.medium,
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                  child: ExpansionTile(
                    key: const ValueKey('complete_studio_guide_tile'),
                    initiallyExpanded: widget.showFullGuideByDefault,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    leading: Icon(
                      Icons.menu_book_outlined,
                      size: StudioIconSize.md,
                      color: theme.colorScheme.primary,
                    ),
                    title: Text(
                      l10n.t('help.completeGuideTitle'),
                      style: theme.textTheme.titleSmall,
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(
                      StudioSpacing.md,
                      0,
                      StudioSpacing.md,
                      StudioSpacing.md,
                    ),
                    children: [
                      for (final sec in guideSections) ...[
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            sec.title,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: StudioSpacing.xxs),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SelectableText(
                            sec.body,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(height: StudioSpacing.sm),
                      ],
                    ],
                  ),
                ),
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
