import 'dart:async';

import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../models/theme_config.dart';
import '../state/studio_controller.dart';
import '../widgets/ai_workflow_dialogs.dart';
import '../widgets/asan_studio_logo.dart';
import '../widgets/help_dialog.dart';
import '../widgets/github_source_selector.dart';
import '../widgets/language_selector_button.dart';
import '../widgets/studio_ui.dart';
import '../widgets/theme_import_dialog.dart';

class SetupScreen extends StatefulWidget {
  final StudioController controller;

  const SetupScreen({super.key, required this.controller});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  InstalledTheme? _selectedTheme;
  final _nameController = TextEditingController();
  final ScrollController _themeScroll = ScrollController();
  final ScrollController _mainScroll = ScrollController();
  String _query = '';
  int _shown = 10;
  bool _importingFromGitHub = false;
  String _githubSourceRepo = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(widget.controller.loadThemes(refreshRemote: true));
        if (!widget.controller.isGitHubConnected &&
            widget.controller.gitHubOAuthStatus == null) {
          unawaited(widget.controller.loadGitHubState());
        }
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _themeScroll.dispose();
    _mainScroll.dispose();
    super.dispose();
  }

  /// Imports the theme of the repository picked in the on-page GitHub source
  /// selector: empty branch/subdirectory defaults (the dialog stays available
  /// for advanced branch/subdir/ZIP imports).
  Future<void> _importThemeFromGitHubSource(String repoFullName) async {
    if (repoFullName.trim().isEmpty || _importingFromGitHub) return;
    setState(() => _importingFromGitHub = true);
    try {
      final imported = await widget.controller.importThemeFromGitHub(
        repoFullName: repoFullName,
        applyImmediately: false,
      );
      if (mounted) setState(() => _selectedTheme = imported);
    } catch (_) {
      // importThemeFromGitHub already surfaces a localized error through the
      // controller message banner at the top of this screen.
    } finally {
      if (mounted) setState(() => _importingFromGitHub = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final controller = widget.controller;
    final busy = controller.busy;
    final themes =
        controller.installedThemes.where((t) => t.compatible).toList()
          ..sort((a, b) {
            final aInstalled = a.status == 'installed' ? 0 : 1;
            final bInstalled = b.status == 'installed' ? 0 : 1;
            return aInstalled.compareTo(bInstalled);
          });
    final filteredThemes = themes.where((t) {
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return '${t.name} ${t.id} ${t.description} ${t.categories.join(' ')}'
          .toLowerCase()
          .contains(q);
    }).toList();
    final shownThemes = filteredThemes.take(_shown).toList();
    final selectedId = _selectedTheme?.id;
    final canStart = !busy && _selectedTheme != null;
    final isDark = theme.brightness == Brightness.dark;

    final compactViewport = MediaQuery.sizeOf(context).width < 520;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        shape: const Border(),
        automaticallyImplyLeading: false,
        leading: controller.content != null
            ? IconButton(
                key: const ValueKey('setup_back_btn'),
                tooltip: l10n.t('app.back'),
                icon: const Icon(Icons.arrow_back),
                onPressed: busy ? null : controller.closeSetupScreen,
              )
            : null,
        actions: [
          LanguageSelectorButton(controller: controller),
          const SizedBox(width: StudioSpacing.xs),
          AiHelpAppBarButton(controller: controller),
          IconButton(
            tooltip: isDark
                ? l10n.t('app.lightModeTooltip')
                : l10n.t('app.darkModeTooltip'),
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            onPressed: () => controller.toggleThemeMode(theme.brightness),
          ),
          const SizedBox(width: StudioSpacing.sm),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          controller: _mainScroll,
          padding: EdgeInsets.symmetric(
            horizontal: compactViewport
                ? StudioSpacing.sm + 4
                : StudioSpacing.xxl,
            vertical: compactViewport ? StudioSpacing.xs : StudioSpacing.xxl,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Card(
              margin: compactViewport ? EdgeInsets.zero : null,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compactViewport
                      ? StudioSpacing.md
                      : StudioSpacing.xxxl - 4,
                  vertical: compactViewport
                      ? StudioSpacing.sm + 2
                      : StudioSpacing.xxxl - 4,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: AsanStudioLogo(
                        height: compactViewport ? 24 : 52,
                        iconOnly: true,
                      ),
                    ),
                    SizedBox(
                      height: compactViewport
                          ? StudioSpacing.xs
                          : StudioSpacing.md,
                    ),
                    Text(
                      l10n.t('setup.title'),
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: StudioSpacing.xs),
                    Text(
                      l10n.t('setup.heroSubtitle'),
                      maxLines: compactViewport ? 1 : null,
                      overflow: compactViewport ? TextOverflow.ellipsis : null,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (controller.message != null) ...[
                      const SizedBox(height: StudioSpacing.sm),
                      StudioAlertBanner(
                        tone: controller.messageIsError
                            ? StudioTone.danger
                            : StudioTone.info,
                        message: controller.message!,
                        onDismiss: controller.clearMessage,
                      ),
                    ],
                    SizedBox(
                      height: compactViewport
                          ? StudioSpacing.sm
                          : StudioSpacing.lg,
                    ),
                    if (controller.isGitHubConnected) ...[
                      Container(
                        key: const ValueKey('setup_github_source_box'),
                        padding: const EdgeInsets.all(StudioSpacing.md),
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
                            Text(
                              l10n.t('setup.githubSourceTitle'),
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: StudioSpacing.sm),
                            GitHubSourceSelector(
                              controller: controller,
                              selectedRepo: _githubSourceRepo,
                              // Same "pick or create" configuration as
                              // Settings → GitHub backup (issue #33), so the
                              // two forms cannot drift again.
                              config: GitHubSourceSelectorConfig.themeSource,
                              defaultNewRepoName:
                                  controller.derivedCloudflareProjectName,
                              dropdownKey: const ValueKey(
                                'setup_github_repo_dropdown',
                              ),
                              refreshKey: const ValueKey(
                                'setup_github_refresh_btn',
                              ),
                              nameFieldKey: const ValueKey(
                                'setup_github_new_repo_input',
                              ),
                              createButtonKey: const ValueKey(
                                'setup_github_create_repo_btn',
                              ),
                              privateToggleKey: const ValueKey(
                                'setup_github_private_toggle',
                              ),
                              onRepoChanged: (repo) =>
                                  setState(() => _githubSourceRepo = repo),
                            ),
                            const SizedBox(height: StudioSpacing.sm),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: FilledButton.tonalIcon(
                                key: const ValueKey(
                                  'setup_github_import_theme_btn',
                                ),
                                onPressed:
                                    (_importingFromGitHub ||
                                        busy ||
                                        _githubSourceRepo.trim().isEmpty)
                                    ? null
                                    : () => _importThemeFromGitHubSource(
                                        _githubSourceRepo,
                                      ),
                                icon: _importingFromGitHub
                                    ? const SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.download_rounded,
                                        size: StudioIconSize.sm,
                                      ),
                                label: Text(
                                  l10n.t('setup.githubImportSelectedBtn'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: StudioSpacing.lg),
                    ],
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: StudioSpacing.xs,
                      runSpacing: StudioSpacing.xs,
                      children: [
                        Text(
                          l10n.t('setup.themeSectionTitle'),
                          style: theme.textTheme.titleSmall,
                        ),
                        Wrap(
                          spacing: StudioSpacing.xs,
                          runSpacing: StudioSpacing.xs,
                          children: [
                            OutlinedButton.icon(
                              key: const ValueKey('setup_import_theme_btn'),
                              style: compactViewport
                                  ? OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: StudioSpacing.sm,
                                        vertical: StudioSpacing.xs,
                                      ),
                                    )
                                  : null,
                              onPressed: busy
                                  ? null
                                  : () async {
                                      final imported =
                                          await showCustomThemeImportDialog(
                                            context,
                                            controller,
                                            applyImmediately: false,
                                          );
                                      if (imported != null && mounted) {
                                        setState(
                                          () => _selectedTheme = imported,
                                        );
                                      }
                                    },
                              icon: const Icon(
                                Icons.folder_zip_outlined,
                                size: StudioIconSize.sm,
                              ),
                              label: Text(l10n.t('themePanel.importCustom')),
                            ),
                            FilledButton.tonalIcon(
                              key: const ValueKey('setup_ai_theme_btn'),
                              style: compactViewport
                                  ? FilledButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: StudioSpacing.sm,
                                        vertical: StudioSpacing.xs,
                                      ),
                                    )
                                  : null,
                              onPressed: busy
                                  ? null
                                  : () async {
                                      final created =
                                          await showAiThemeGeneratorDialog(
                                            context,
                                            controller,
                                            applyImmediately: false,
                                          );
                                      if (created != null && mounted) {
                                        setState(
                                          () => _selectedTheme = created,
                                        );
                                      }
                                    },
                              icon: const Icon(
                                Icons.auto_awesome_rounded,
                                size: StudioIconSize.sm,
                              ),
                              label: Text(l10n.t('themePanel.createWithAi')),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SizedBox(height: compactViewport ? 2 : StudioSpacing.xs),
                    Text(
                      l10n.t('setup.themeSectionSubtitle'),
                      maxLines: compactViewport ? 1 : null,
                      overflow: compactViewport ? TextOverflow.ellipsis : null,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(
                      height: compactViewport
                          ? StudioSpacing.xs + 2
                          : StudioSpacing.sm,
                    ),
                    if (controller.loadingRemoteThemes)
                      const Padding(
                        padding: EdgeInsets.only(bottom: StudioSpacing.sm),
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    if (themes.isEmpty && !controller.themesLoaded)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: StudioSpacing.xl,
                        ),
                        child: Column(
                          children: [
                            const LinearProgressIndicator(),
                            const SizedBox(height: StudioSpacing.sm),
                            Text(l10n.t('setup.loadingThemes')),
                          ],
                        ),
                      )
                    else
                      Column(
                        children: [
                          if (themes.length > 2) ...[
                            TextField(
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search),
                                labelText: l10n.t('setup.searchTheme'),
                              ),
                              onChanged: (v) => setState(() {
                                _query = v;
                                _shown = 10;
                              }),
                            ),
                            const SizedBox(height: StudioSpacing.sm),
                          ],
                          if (filteredThemes.length <= 2)
                            StudioResponsiveGrid(
                              minColumnWidth: 260,
                              maxColumns: 2,
                              spacing: StudioSpacing.md,
                              children: [
                                for (final item in shownThemes)
                                  _ThemeChoiceCard(
                                    item: item,
                                    selected: selectedId == item.id,
                                    enabled: !busy,
                                    onTap: () =>
                                        setState(() => _selectedTheme = item),
                                  ),
                              ],
                            )
                          else
                            SizedBox(
                              height: 360,
                              child: NotificationListener<ScrollNotification>(
                                onNotification: (n) {
                                  if (n.metrics.axisDirection ==
                                          AxisDirection.down &&
                                      n.metrics.extentAfter < 180 &&
                                      _shown < filteredThemes.length) {
                                    setState(
                                      () => _shown = (_shown + 10).clamp(
                                        0,
                                        filteredThemes.length,
                                      ),
                                    );
                                  }
                                  return false;
                                },
                                child: Scrollbar(
                                  controller: _themeScroll,
                                  thumbVisibility: true,
                                  child: ListView(
                                    controller: _themeScroll,
                                    children: [
                                      StudioResponsiveGrid(
                                        minColumnWidth: 260,
                                        maxColumns: 2,
                                        spacing: StudioSpacing.md,
                                        children: [
                                          for (final item in shownThemes)
                                            _ThemeChoiceCard(
                                              item: item,
                                              selected: selectedId == item.id,
                                              enabled: !busy,
                                              onTap: () => setState(
                                                () => _selectedTheme = item,
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (_shown < filteredThemes.length)
                                        const Padding(
                                          padding: EdgeInsets.all(
                                            StudioSpacing.sm,
                                          ),
                                          child: LinearProgressIndicator(),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: StudioSpacing.md),
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: l10n.t('setup.siteNameLabel'),
                        hintText:
                            _selectedTheme?.name ??
                            l10n.t('setup.siteNameHint'),
                      ),
                    ),
                    const SizedBox(height: StudioSpacing.lg),
                    FilledButton.icon(
                      onPressed: !canStart
                          ? null
                          : () => controller.initializeSite(
                              'sample',
                              siteName: _nameController.text.trim().isEmpty
                                  ? null
                                  : _nameController.text.trim(),
                              themeId: _selectedTheme!.id,
                            ),
                      icon: const Icon(Icons.rocket_launch_outlined),
                      label: Text(l10n.t('setup.startWithTheme')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeChoiceCard extends StatelessWidget {
  final InstalledTheme item;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _ThemeChoiceCard({
    required this.item,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  static Color? _parseHexColor(String? hex) {
    if (hex == null) return null;
    final clean = hex.trim().replaceFirst('#', '');
    if (clean.length != 6) return null;
    final val = int.tryParse(clean, radix: 16);
    if (val == null) return null;
    return Color(0xFF000000 | val);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final previewBytes = item.previewBytes;
    final bgColor =
        _parseHexColor(item.tokens['background']) ??
        theme.colorScheme.surfaceContainerLow;
    final accentColor =
        _parseHexColor(item.tokens['accent']) ?? theme.colorScheme.primary;
    final semanticLabel = l10n.tf('setup.themePreviewSemantic', {
      'name': item.name,
    });

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: selected
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: StudioRadius.medium,
        side: BorderSide(
          width: selected ? 2 : 1,
          color: selected
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 720 / 520,
              child: previewBytes != null && previewBytes.isNotEmpty
                  ? Image.memory(
                      previewBytes,
                      fit: BoxFit.contain,
                      semanticLabel: semanticLabel,
                    )
                  : (item.previewUrl != null && item.previewUrl!.isNotEmpty
                        ? Image.network(
                            item.previewUrl!,
                            fit: BoxFit.contain,
                            semanticLabel: semanticLabel,
                            errorBuilder: (_, _, _) => Container(
                              color: bgColor,
                              alignment: Alignment.center,
                              child: Semantics(
                                label: semanticLabel,
                                child: Icon(
                                  Icons.web_asset_rounded,
                                  size: 56,
                                  color: accentColor,
                                ),
                              ),
                            ),
                          )
                        : Container(
                            color: bgColor,
                            alignment: Alignment.center,
                            child: Semantics(
                              label: semanticLabel,
                              child: Icon(
                                Icons.web_asset_rounded,
                                size: 56,
                                color: accentColor,
                              ),
                            ),
                          )),
            ),
            ListTile(
              title: Text(item.name),
              subtitle: item.description.isNotEmpty
                  ? Text(
                      item.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    )
                  : null,
              selected: selected,
              trailing: Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
              ),
              enabled: enabled,
            ),
          ],
        ),
      ),
    );
  }
}
