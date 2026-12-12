import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../models/content_v2.dart';
import '../models/theme_config.dart';
import '../services/ai_assistant_service.dart';
import '../state/studio_controller.dart';
import 'account_signin_dialog.dart';
import 'github_sync_panel.dart';
import 'studio_ui.dart';

class _ChatBubble {
  final String role;
  final String text;
  final String? suggestedPrompt;
  final bool readyToBuild;

  const _ChatBubble({
    required this.role,
    required this.text,
    this.suggestedPrompt,
    this.readyToBuild = false,
  });
}

/// Feature 1: Role-Specialized Conversational AI Theme Architect Dialog (Theme Contract v1)
Future<InstalledTheme?> showAiThemeGeneratorDialog(
  BuildContext context,
  StudioController controller, {
  bool applyImmediately = true,
}) async {
  if (!await ensureAiGoogleSignIn(context, controller)) return null;
  if (!context.mounted) return null;

  return showDialog<InstalledTheme?>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _AiThemeWorkflowDialog(
      controller: controller,
      applyImmediately: applyImmediately,
    ),
  );
}

class _AiThemeWorkflowDialog extends StatefulWidget {
  final StudioController controller;
  final bool applyImmediately;

  const _AiThemeWorkflowDialog({
    required this.controller,
    required this.applyImmediately,
  });

  @override
  State<_AiThemeWorkflowDialog> createState() => _AiThemeWorkflowDialogState();
}

class _AiThemeWorkflowDialogState extends State<_AiThemeWorkflowDialog> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_ChatBubble> _messages = [];
  bool _loading = false;
  String? _error;
  String? _pendingPrompt;
  bool _readyToBuild = false;
  InstalledTheme? _createdTheme;
  bool _showGitHubForm = false;
  bool _backupBusy = false;
  String? _backupError;
  String? _backupSuccess;

  @override
  void initState() {
    super.initState();
    final l10n = StudioLocalizations.of(context);
    _messages.add(
      _ChatBubble(
        role: 'assistant',
        text: l10n.t('ai.themeWorkflowIntro'),
      ),
    );
    if (widget.controller.isGitHubConnected) {
      _showGitHubForm = true;
    }
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendUserMessage([String? textOverride]) async {
    final txt = (textOverride ?? _inputCtrl.text).trim();
    if (txt.isEmpty || _loading) return;
    if (textOverride == null) _inputCtrl.clear();

    setState(() {
      _messages.add(_ChatBubble(role: 'user', text: txt));
      _loading = true;
      _error = null;
    });

    try {
      final history = _messages
          .map((m) => AiChatMessage(role: m.role, content: m.text))
          .toList();
      final res = await widget.controller.chatWithAi(
        messages: history,
        workflowContext: {
          'skill': 'themeBuilder',
        },
      );
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatBubble(
            role: 'assistant',
            text: res.reply,
            suggestedPrompt: res.suggestedPrompt,
            readyToBuild: res.readyToBuild == true || res.suggestedPrompt != null,
          ),
        );
        if (res.suggestedPrompt != null && res.suggestedPrompt!.isNotEmpty) {
          _pendingPrompt = res.suggestedPrompt!;
          _readyToBuild = true;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _buildAndApplyTheme([String? promptOverride]) async {
    final typedPrompt = _inputCtrl.text.trim();
    final prompt = (promptOverride ??
            (typedPrompt.isNotEmpty ? typedPrompt : null) ??
            _pendingPrompt ??
            _messages.last.text)
        .trim();
    if (prompt.isEmpty || _loading) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final history = _messages
          .map((m) => AiChatMessage(role: m.role, content: m.text))
          .toList();
      final created = await widget.controller.generateAiTheme(
        prompt,
        applyImmediately: widget.applyImmediately,
        chatHistory: history,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _createdTheme = created;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _downloadZipBackup() async {
    if (_backupBusy) return;
    setState(() {
      _backupBusy = true;
      _backupError = null;
      _backupSuccess = null;
    });
    try {
      await widget.controller.downloadBackup();
      if (!mounted) return;
      setState(() {
        _backupBusy = false;
        _backupSuccess = context.l10n.t('msg.backupDownloadLog');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _backupBusy = false;
        _backupError = e.toString();
      });
    }
  }

  Widget _buildBackupGuideDialog(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final ctrl = widget.controller;
    final created = _createdTheme!;
    final ghConnected = ctrl.isGitHubConnected;

    return AlertDialog(
      key: const ValueKey('ai_theme_backup_guide_dialog'),
      title: Row(
        children: [
          Icon(Icons.check_circle_outline_rounded, color: scheme.primary),
          const SizedBox(width: StudioSpacing.sm),
          Expanded(
            child: Text(
              l10n.t('ai.themeBackupTitle'),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.tf('ai.themeBackupDesc', {'name': created.name}),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: StudioSpacing.md),
              Wrap(
                spacing: StudioSpacing.sm,
                runSpacing: StudioSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('ai_theme_download_zip_btn'),
                    onPressed: _backupBusy ? null : _downloadZipBackup,
                    icon: const Icon(Icons.folder_zip_outlined, size: 18),
                    label: Text(l10n.t('ai.themeDownloadSourceZip')),
                  ),
                  FilledButton.tonalIcon(
                    key: const ValueKey('ai_theme_connect_github_btn'),
                    onPressed: _backupBusy
                        ? null
                        : () => setState(() => _showGitHubForm = true),
                    icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                    label: Text(
                      ghConnected
                          ? l10n.t('ai.themeBackupToGitHub')
                          : l10n.t('ai.themeConnectAndBackup'),
                    ),
                  ),
                ],
              ),
              if (_showGitHubForm) ...[
                const SizedBox(height: StudioSpacing.md),
                GitHubSyncPanel(
                  controller: ctrl,
                  themeOverride: _createdTheme,
                  showPagesPublishButton: false,
                  backupDestinationMode: true,
                ),
              ],
              if (_backupBusy) ...[
                const SizedBox(height: StudioSpacing.sm),
                const LinearProgressIndicator(),
              ],
              if (_backupSuccess != null) ...[
                const SizedBox(height: StudioSpacing.sm),
                StudioAlertBanner(
                  tone: StudioTone.success,
                  message: _backupSuccess!,
                ),
              ],
              if (_backupError != null) ...[
                const SizedBox(height: StudioSpacing.sm),
                StudioAlertBanner(
                  tone: StudioTone.danger,
                  message: _backupError!,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          key: const ValueKey('ai_theme_done_btn'),
          onPressed: _backupBusy
              ? null
              : () => Navigator.of(context).pop(_createdTheme),
          child: Text(l10n.t('ai.themeBackupDone')),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_createdTheme != null) {
      return _buildBackupGuideDialog(context);
    }
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final canBuildDirectly =
        _readyToBuild || _inputCtrl.text.trim().isNotEmpty;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.palette_outlined, color: scheme.primary),
          const SizedBox(width: StudioSpacing.sm),
          Expanded(child: Text(l10n.t('ai.themeDialogTitle'))),
        ],
      ),
      content: SizedBox(
        width: 560,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.t('ai.themeDialogSubtitle'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: StudioSpacing.md),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(StudioSpacing.md),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: ListView.separated(
                  controller: _scrollCtrl,
                  itemCount: _messages.length,
                  separatorBuilder: (_, __) => const SizedBox(height: StudioSpacing.md),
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
                            if (!isUser && (m.readyToBuild || m.suggestedPrompt != null)) ...[
                              const SizedBox(height: StudioSpacing.sm),
                              FilledButton.icon(
                                key: const ValueKey('ai_theme_build_from_chat'),
                                onPressed: _loading
                                    ? null
                                    : () => _buildAndApplyTheme(m.suggestedPrompt),
                                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                                label: Text(l10n.t('ai.buildThemeAction')),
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
            if (_error != null) ...[
              const SizedBox(height: StudioSpacing.sm),
              Text(
                _error!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
              ),
            ],
            const SizedBox(height: StudioSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('ai_theme_chat_input'),
                    controller: _inputCtrl,
                    enabled: !_loading,
                    decoration: InputDecoration(
                      hintText: l10n.t('ai.themePromptHint'),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _sendUserMessage(),
                  ),
                ),
                const SizedBox(width: StudioSpacing.sm),
                FilledButton.icon(
                  key: const ValueKey('ai_theme_chat_send'),
                  onPressed: _loading ? null : () => _sendUserMessage(),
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
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.t('app.cancel')),
        ),
        if (canBuildDirectly)
          FilledButton.icon(
            key: const ValueKey('ai_theme_submit_btn'),
            onPressed: _loading ? null : () => _buildAndApplyTheme(),
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: Text(l10n.t('app.create')),
          ),
      ],
    );
  }
}

/// Feature 4: Role-Specialized Conversational AI Page Architect Dialog (PageV2)
Future<PageV2?> showAiPageDialog(
  BuildContext context,
  StudioController controller,
) async {
  if (!await ensureAiGoogleSignIn(context, controller)) return null;
  if (!context.mounted) return null;

  return showDialog<PageV2?>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _AiPageWorkflowDialog(controller: controller),
  );
}

class _AiPageWorkflowDialog extends StatefulWidget {
  final StudioController controller;

  const _AiPageWorkflowDialog({required this.controller});

  @override
  State<_AiPageWorkflowDialog> createState() => _AiPageWorkflowDialogState();
}

class _AiPageWorkflowDialogState extends State<_AiPageWorkflowDialog> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_ChatBubble> _messages = [];
  bool _generateImages = true;
  bool _loading = false;
  String? _error;
  String? _pendingPrompt;
  bool _readyToBuild = false;

  @override
  void initState() {
    super.initState();
    final l10n = StudioLocalizations.of(context);
    _messages.add(
      _ChatBubble(
        role: 'assistant',
        text: l10n.t('ai.pageWorkflowIntro'),
      ),
    );
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendUserMessage([String? textOverride]) async {
    final txt = (textOverride ?? _inputCtrl.text).trim();
    if (txt.isEmpty || _loading) return;
    if (textOverride == null) _inputCtrl.clear();

    setState(() {
      _messages.add(_ChatBubble(role: 'user', text: txt));
      _loading = true;
      _error = null;
    });

    try {
      final history = _messages
          .map((m) => AiChatMessage(role: m.role, content: m.text))
          .toList();
      final res = await widget.controller.chatWithAi(
        messages: history,
        workflowContext: {'skill': 'pageBuilder'},
      );
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatBubble(
            role: 'assistant',
            text: res.reply,
            suggestedPrompt: res.suggestedPrompt,
            readyToBuild: res.readyToBuild == true || res.suggestedPrompt != null,
          ),
        );
        if (res.suggestedPrompt != null && res.suggestedPrompt!.isNotEmpty) {
          _pendingPrompt = res.suggestedPrompt!;
          _readyToBuild = true;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _buildAndCreatePage([String? promptOverride]) async {
    final prompt = (promptOverride ?? _pendingPrompt ?? _messages.last.text).trim();
    if (prompt.isEmpty || _loading) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final history = _messages
          .map((m) => AiChatMessage(role: m.role, content: m.text))
          .toList();
      final page = await widget.controller.createPageWithAi(
        prompt: prompt,
        generateImages: _generateImages,
        chatHistory: history,
      );
      if (!mounted) return;
      Navigator.of(context).pop(page);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: scheme.primary),
          const SizedBox(width: StudioSpacing.sm),
          Expanded(child: Text(l10n.t('ai.pageDialogTitle'))),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 540),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.t('ai.pageDialogSubtitle'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: StudioSpacing.md),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(StudioSpacing.md),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: ListView.separated(
                  controller: _scrollCtrl,
                  itemCount: _messages.length,
                  separatorBuilder: (_, __) => const SizedBox(height: StudioSpacing.md),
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
                            if (!isUser && (m.readyToBuild || m.suggestedPrompt != null)) ...[
                              const SizedBox(height: StudioSpacing.sm),
                              FilledButton.icon(
                                key: const ValueKey('ai_page_build_from_chat'),
                                onPressed: _loading
                                    ? null
                                    : () => _buildAndCreatePage(m.suggestedPrompt),
                                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                                label: Text(l10n.t('ai.buildPageAction')),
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
            const SizedBox(height: StudioSpacing.sm),
            CheckboxListTile(
              value: _generateImages,
              onChanged: _loading
                  ? null
                  : (v) => setState(() => _generateImages = v ?? false),
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.t('ai.pageGenerateImages'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            if (_error != null) ...[
              Text(
                _error!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
              ),
              const SizedBox(height: StudioSpacing.xs),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('ai_page_chat_input'),
                    controller: _inputCtrl,
                    enabled: !_loading,
                    decoration: InputDecoration(
                      hintText: l10n.t('ai.pagePromptHint'),
                    ),
                    onSubmitted: (_) => _sendUserMessage(),
                  ),
                ),
                const SizedBox(width: StudioSpacing.sm),
                FilledButton.icon(
                  key: const ValueKey('ai_page_chat_send'),
                  onPressed: _loading ? null : () => _sendUserMessage(),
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
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.t('app.cancel')),
        ),
        if (_readyToBuild)
          FilledButton.icon(
            key: const ValueKey('ai_page_submit_btn'),
            onPressed: _loading ? null : () => _buildAndCreatePage(),
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: Text(l10n.t('app.create')),
          ),
      ],
    );
  }
}

/// Feature 3: Role-Specialized Conversational AI Collection Architect Dialog (CollectionV2)
Future<List<CollectionV2>?> showAiCollectionDialog(
  BuildContext context,
  StudioController controller, {
  String initialMode = 'create',
}) async {
  if (!await ensureAiGoogleSignIn(context, controller)) return null;
  if (!context.mounted) return null;

  return showDialog<List<CollectionV2>?>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _AiCollectionWorkflowDialog(
      controller: controller,
      initialMode: initialMode,
    ),
  );
}

class _AiCollectionWorkflowDialog extends StatefulWidget {
  final StudioController controller;
  final String initialMode;

  const _AiCollectionWorkflowDialog({
    required this.controller,
    required this.initialMode,
  });

  @override
  State<_AiCollectionWorkflowDialog> createState() =>
      _AiCollectionWorkflowDialogState();
}

class _AiCollectionWorkflowDialogState
    extends State<_AiCollectionWorkflowDialog> {
  final _inputCtrl = TextEditingController();
  final _rawCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_ChatBubble> _messages = [];

  late String _mode;
  bool _generateImages = false;
  bool _loading = false;
  String? _error;
  String? _pendingPrompt;
  bool _readyToBuild = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    final l10n = StudioLocalizations.of(context);
    _messages.add(
      _ChatBubble(
        role: 'assistant',
        text: l10n.t('ai.collectionWorkflowIntro'),
      ),
    );
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _rawCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendUserMessage([String? textOverride]) async {
    final txt = (textOverride ?? _inputCtrl.text).trim();
    if (txt.isEmpty && _rawCtrl.text.trim().isEmpty) return;
    if (textOverride == null) _inputCtrl.clear();

    final query = [txt, _rawCtrl.text.trim()].where((s) => s.isNotEmpty).join('\n\nRaw Data:\n');
    setState(() {
      _messages.add(_ChatBubble(role: 'user', text: query));
      _loading = true;
      _error = null;
    });

    try {
      final history = _messages
          .map((m) => AiChatMessage(role: m.role, content: m.text))
          .toList();
      final res = await widget.controller.chatWithAi(
        messages: history,
        workflowContext: {'skill': 'collectionBuilder'},
      );
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatBubble(
            role: 'assistant',
            text: res.reply,
            suggestedPrompt: res.suggestedPrompt,
            readyToBuild: res.readyToBuild == true || res.suggestedPrompt != null,
          ),
        );
        if (res.suggestedPrompt != null && res.suggestedPrompt!.isNotEmpty) {
          _pendingPrompt = res.suggestedPrompt!;
          _readyToBuild = true;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _buildAndCreateCollections([String? promptOverride]) async {
    final prompt = (promptOverride ?? _pendingPrompt ?? _messages.last.text).trim();
    final rawInput = _rawCtrl.text.trim();
    if (prompt.isEmpty && rawInput.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final history = _messages
          .map((m) => AiChatMessage(role: m.role, content: m.text))
          .toList();
      final created = await widget.controller.createOrImportCollectionsWithAi(
        mode: _mode,
        prompt: prompt,
        rawInput: rawInput,
        generateImages: _generateImages,
        chatHistory: history,
      );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: scheme.primary),
          const SizedBox(width: StudioSpacing.sm),
          Expanded(child: Text(l10n.t('ai.collectionDialogTitle'))),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 580),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<String>(
              segments: [
                ButtonSegment<String>(
                  value: 'create',
                  label: Text(l10n.t('ai.collectionModeCreate')),
                ),
                ButtonSegment<String>(
                  value: 'import',
                  label: Text(l10n.t('ai.collectionModeImport')),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: _loading
                  ? null
                  : (sel) => setState(() => _mode = sel.first),
            ),
            const SizedBox(height: StudioSpacing.md),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(StudioSpacing.md),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: ListView.separated(
                  controller: _scrollCtrl,
                  itemCount: _messages.length,
                  separatorBuilder: (_, __) => const SizedBox(height: StudioSpacing.md),
                  itemBuilder: (context, index) {
                    final m = _messages[index];
                    final isUser = m.role == 'user';
                    return Align(
                      alignment: isUser
                          ? AlignmentDirectional.centerEnd
                          : AlignmentDirectional.centerStart,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 480),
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
                            if (!isUser && (m.readyToBuild || m.suggestedPrompt != null)) ...[
                              const SizedBox(height: StudioSpacing.sm),
                              FilledButton.icon(
                                key: const ValueKey('ai_collection_build_from_chat'),
                                onPressed: _loading
                                    ? null
                                    : () => _buildAndCreateCollections(m.suggestedPrompt),
                                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                                label: Text(l10n.t('ai.buildCollectionAction')),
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
            const SizedBox(height: StudioSpacing.sm),
            if (_mode == 'import') ...[
              TextField(
                key: const ValueKey('ai_collection_raw_input'),
                controller: _rawCtrl,
                enabled: !_loading,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: l10n.t('ai.collectionImportHint'),
                ),
              ),
              const SizedBox(height: StudioSpacing.sm),
            ],
            CheckboxListTile(
              value: _generateImages,
              onChanged: _loading
                  ? null
                  : (v) => setState(() => _generateImages = v ?? false),
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.t('ai.collectionGenerateImages'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            if (_error != null) ...[
              Text(
                _error!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
              ),
              const SizedBox(height: StudioSpacing.xs),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('ai_collection_prompt_input'),
                    controller: _inputCtrl,
                    enabled: !_loading,
                    decoration: InputDecoration(
                      hintText: l10n.t('ai.collectionPromptHint'),
                    ),
                    onSubmitted: (_) => _sendUserMessage(),
                  ),
                ),
                const SizedBox(width: StudioSpacing.sm),
                FilledButton.icon(
                  key: const ValueKey('ai_collection_chat_send'),
                  onPressed: _loading ? null : () => _sendUserMessage(),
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
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.t('app.cancel')),
        ),
        if (_readyToBuild)
          FilledButton.icon(
            key: const ValueKey('ai_collection_submit_btn'),
            onPressed: _loading ? null : () => _buildAndCreateCollections(),
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: Text(l10n.t('app.create')),
          ),
      ],
    );
  }
}
