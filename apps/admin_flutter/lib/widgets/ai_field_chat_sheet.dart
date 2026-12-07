import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../models/content_v2.dart';
import '../state/studio_controller.dart';
import '../services/ai_assistant_service.dart';

/// Compact AI button placed right next to editable CMS fields.
class AiFieldButton extends StatelessWidget {
  final StudioController controller;
  final String fieldLabel;
  final String fieldKind; // 'text' | 'richText' | 'image' | 'gallery'
  final String? initialValue;
  final ValueChanged<String>? onApplyText;
  final ValueChanged<MediaRef>? onInsertImage;

  const AiFieldButton({
    super.key,
    required this.controller,
    required this.fieldLabel,
    this.fieldKind = 'text',
    this.initialValue,
    this.onApplyText,
    this.onInsertImage,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: l10n.t('ai.fieldButtonTooltip'),
      child: IconButton(
        key: ValueKey('ai_field_btn_${fieldLabel.hashCode}'),
        onPressed: () => showAiFieldChatDialog(
          context: context,
          controller: controller,
          fieldLabel: fieldLabel,
          fieldKind: fieldKind,
          initialValue: initialValue,
          onApplyText: onApplyText,
          onInsertImage: onInsertImage,
        ),
        icon: Icon(Icons.auto_awesome_rounded, color: scheme.primary, size: 20),
        style: IconButton.styleFrom(
          backgroundColor: scheme.primaryContainer.withValues(alpha: 0.45),
          minimumSize: const Size(38, 38),
          padding: const EdgeInsets.all(8),
        ),
      ),
    );
  }
}

Future<void> showAiFieldChatDialog({
  required BuildContext context,
  required StudioController controller,
  required String fieldLabel,
  String fieldKind = 'text',
  String? initialValue,
  ValueChanged<String>? onApplyText,
  ValueChanged<MediaRef>? onInsertImage,
}) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => _AiFieldChatDialog(
      controller: controller,
      fieldLabel: fieldLabel,
      fieldKind: fieldKind,
      initialValue: initialValue,
      onApplyText: onApplyText,
      onInsertImage: onInsertImage,
    ),
  );
}

class _ChatBubble {
  final String role;
  final String text;
  final String? suggestedText;
  final String? imagePrompt;

  const _ChatBubble({
    required this.role,
    required this.text,
    this.suggestedText,
    this.imagePrompt,
  });
}

class _AiFieldChatDialog extends StatefulWidget {
  final StudioController controller;
  final String fieldLabel;
  final String fieldKind;
  final String? initialValue;
  final ValueChanged<String>? onApplyText;
  final ValueChanged<MediaRef>? onInsertImage;

  const _AiFieldChatDialog({
    required this.controller,
    required this.fieldLabel,
    required this.fieldKind,
    this.initialValue,
    this.onApplyText,
    this.onInsertImage,
  });

  @override
  State<_AiFieldChatDialog> createState() => _AiFieldChatDialogState();
}

class _AiFieldChatDialogState extends State<_AiFieldChatDialog> {
  final _inputController = TextEditingController();
  final _imagePromptController = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatBubble> _messages = [];

  late int _tabIndex; // 0 = Chat & Write Text, 1 = Generate Image
  bool _loading = false;
  String? _error;
  AiGeneratedImageResult? _generatedImage;
  String _imageStyle = 'editorial illustration';

  @override
  void initState() {
    super.initState();
    _tabIndex = (widget.fieldKind == 'image' || widget.fieldKind == 'gallery') &&
            widget.onApplyText == null
        ? 1
        : 0;
  }

  @override
  void dispose() {
    _inputController.dispose();
    _imagePromptController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendChat() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _loading) return;
    _inputController.clear();
    setState(() {
      _messages.add(_ChatBubble(role: 'user', text: text));
      _loading = true;
      _error = null;
    });

    try {
      final history = _messages
          .map((m) => AiChatMessage(role: m.role, content: m.text))
          .toList();
      final res = await widget.controller.chatWithAi(
        messages: history,
        fieldContext: {
          'fieldLabel': widget.fieldLabel,
          'fieldKind': widget.fieldKind,
          if (widget.initialValue != null && widget.initialValue!.isNotEmpty)
            'currentValue': widget.initialValue,
        },
      );
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatBubble(
            role: 'assistant',
            text: res.reply,
            suggestedText: res.suggestedText,
            imagePrompt: res.imagePrompt,
          ),
        );
        if (res.imagePrompt != null &&
            res.imagePrompt!.isNotEmpty &&
            _imagePromptController.text.trim().isEmpty) {
          _imagePromptController.text = res.imagePrompt!;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _generateImage([String? promptOverride]) async {
    final prompt = (promptOverride ?? _imagePromptController.text).trim();
    if (prompt.isEmpty || _loading) return;
    _imagePromptController.text = prompt;
    setState(() {
      _tabIndex = 1;
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.controller.generateAiImage(
        prompt: prompt,
        style: _imageStyle,
      );
      if (!mounted) return;
      setState(() => _generatedImage = result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _commitGeneratedImage() async {
    final img = _generatedImage;
    if (img == null || widget.onInsertImage == null) return;
    final bytes = img.pngBytes;
    if (bytes == null || bytes.isEmpty) {
      setState(() {
        _error = 'Could not rasterize image artwork to PNG in this browser.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final mediaRef = await widget.controller.uploadImage(bytes, alt: img.alt);
      if (!mounted) return;
      widget.onInsertImage!(mediaRef);
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final email = widget.controller.accountEmail;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(StudioSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.auto_awesome_rounded, color: scheme.primary),
                  ),
                  const SizedBox(width: StudioSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.t('ai.chatTitle'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          l10n.tf('ai.chatSubtitle', {'field': widget.fieldLabel}),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: StudioSpacing.sm),
              Text(
                email != null && email.isNotEmpty
                    ? l10n.tf('account.signedInBanner', {'email': email})
                    : l10n.t('account.anonymousBanner'),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: StudioSpacing.md),
              if (widget.onInsertImage != null && widget.onApplyText != null)
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment<int>(
                      value: 0,
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                      label: Text(l10n.t('ai.modeText')),
                    ),
                    ButtonSegment<int>(
                      value: 1,
                      icon: const Icon(Icons.image_outlined, size: 17),
                      label: Text(l10n.t('ai.modeImage')),
                    ),
                  ],
                  selected: {_tabIndex},
                  onSelectionChanged: (sel) => setState(() => _tabIndex = sel.first),
                ),
              if (_error != null) ...[
                const SizedBox(height: StudioSpacing.md),
                Container(
                  padding: const EdgeInsets.all(StudioSpacing.md),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _error!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onErrorContainer,
                        ),
                  ),
                ),
              ],
              const SizedBox(height: StudioSpacing.md),
              Expanded(
                child: _tabIndex == 0
                    ? _buildChatPanel(context, l10n, scheme)
                    : _buildImagePanel(context, l10n, scheme),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatPanel(
    BuildContext context,
    StudioLocalizations l10n,
    ColorScheme scheme,
  ) {
    return Column(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(StudioSpacing.md),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: _messages.isEmpty
                ? Center(
                    child: Text(
                      l10n.t('ai.emptyChatHint'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  )
                : ListView.separated(
                    controller: _scrollController,
                    itemCount: _messages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: StudioSpacing.md),
                    itemBuilder: (context, index) {
                      final m = _messages[index];
                      final isUser = m.role == 'user';
                      return Align(
                        alignment: isUser
                            ? AlignmentDirectional.centerEnd
                            : AlignmentDirectional.centerStart,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 460),
                          padding: const EdgeInsets.all(StudioSpacing.md),
                          decoration: BoxDecoration(
                            color: isUser
                                ? scheme.primaryContainer
                                : scheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SelectableText(
                                m.text,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              if (m.suggestedText != null &&
                                  m.suggestedText!.isNotEmpty) ...[
                                const SizedBox(height: StudioSpacing.sm),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(StudioSpacing.sm),
                                  decoration: BoxDecoration(
                                    color: scheme.surface,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: scheme.outlineVariant),
                                  ),
                                  child: SelectableText(
                                    m.suggestedText!,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                                if (widget.onApplyText != null) ...[
                                  const SizedBox(height: StudioSpacing.sm),
                                  FilledButton.icon(
                                    onPressed: () {
                                      widget.onApplyText!(m.suggestedText!);
                                      Navigator.of(context).pop();
                                    },
                                    icon: const Icon(Icons.check_rounded, size: 16),
                                    label: Text(l10n.t('ai.applyText')),
                                  ),
                                ],
                              ],
                              if (m.imagePrompt != null &&
                                  m.imagePrompt!.isNotEmpty &&
                                  widget.onInsertImage != null) ...[
                                const SizedBox(height: StudioSpacing.sm),
                                OutlinedButton.icon(
                                  onPressed: _loading
                                      ? null
                                      : () => _generateImage(m.imagePrompt),
                                  icon: const Icon(Icons.image_outlined, size: 16),
                                  label: Text(l10n.t('ai.generateImageBtn')),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
        const SizedBox(height: StudioSpacing.md),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('ai_field_chat_input'),
                controller: _inputController,
                enabled: !_loading,
                decoration: InputDecoration(
                  hintText: l10n.t('ai.promptHint'),
                ),
                onSubmitted: (_) => _sendChat(),
              ),
            ),
            const SizedBox(width: StudioSpacing.sm),
            FilledButton.icon(
              key: const ValueKey('ai_field_chat_send'),
              onPressed: _loading ? null : _sendChat,
              icon: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded, size: 17),
              label: Text(_loading ? l10n.t('ai.thinking') : l10n.t('ai.send')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildImagePanel(
    BuildContext context,
    StudioLocalizations l10n,
    ColorScheme scheme,
  ) {
    final img = _generatedImage;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('ai_image_prompt_input'),
            controller: _imagePromptController,
            enabled: !_loading,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: l10n.t('ai.imagePromptLabel'),
              hintText: l10n.t('ai.imagePromptHint'),
            ),
          ),
          const SizedBox(height: StudioSpacing.md),
          DropdownButtonFormField<String>(
            initialValue: _imageStyle,
            decoration: InputDecoration(labelText: l10n.t('ai.imageStyleLabel')),
            items: const [
              DropdownMenuItem(
                value: 'editorial illustration',
                child: Text('Editorial Illustration'),
              ),
              DropdownMenuItem(
                value: 'minimalist architectural',
                child: Text('Minimalist Architectural'),
              ),
              DropdownMenuItem(
                value: 'warm fine-art botanical',
                child: Text('Fine-Art Botanical'),
              ),
              DropdownMenuItem(
                value: 'modern geometric poster',
                child: Text('Modern Geometric'),
              ),
            ],
            onChanged: _loading
                ? null
                : (val) {
                    if (val != null) setState(() => _imageStyle = val);
                  },
          ),
          const SizedBox(height: StudioSpacing.md),
          FilledButton.icon(
            key: const ValueKey('ai_image_generate_btn'),
            onPressed: _loading ? null : () => _generateImage(),
            icon: _loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome_rounded, size: 18),
            label: Text(
              _loading
                  ? l10n.t('ai.generatingImage')
                  : l10n.t('ai.generateImageBtn'),
            ),
          ),
          if (img != null) ...[
            const SizedBox(height: StudioSpacing.lg),
            if (img.pngBytes != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  img.pngBytes!,
                  height: 220,
                  fit: BoxFit.contain,
                ),
              ),
            const SizedBox(height: StudioSpacing.sm),
            Text(
              img.title,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              l10n.t('ai.imagePreviewReady'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: StudioSpacing.md),
            if (widget.onInsertImage != null)
              FilledButton.icon(
                key: const ValueKey('ai_image_insert_btn'),
                onPressed: _loading ? null : _commitGeneratedImage,
                icon: const Icon(Icons.add_photo_alternate_rounded, size: 18),
                label: Text(l10n.t('ai.insertImage')),
              ),
          ],
        ],
      ),
    );
  }
}
