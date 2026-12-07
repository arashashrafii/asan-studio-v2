import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../models/theme_config.dart';
import '../state/studio_controller.dart';
import '../widgets/account_signin_dialog.dart';
import '../widgets/ai_workflow_dialogs.dart';
import '../widgets/asan_studio_logo.dart';
import '../widgets/help_dialog.dart';
import '../widgets/language_selector_button.dart';
import '../widgets/studio_ui.dart';

class SetupScreen extends StatefulWidget {
  final StudioController controller;

  const SetupScreen({super.key, required this.controller});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  InstalledTheme? _selectedTheme;
  final _nameController = TextEditingController(text: 'My Studio');
  final ScrollController _themeScroll = ScrollController();
  final ScrollController _mainScroll = ScrollController();
  String _query = '';
  int _shown = 10;

  @override
  void dispose() {
    _nameController.dispose();
    _themeScroll.dispose();
    _mainScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final controller = widget.controller;
    final busy = controller.busy;
    final themes = controller.installedThemes
        .where((t) => t.status == 'installed')
        .toList();
    final filteredThemes = themes
        .where((t) {
          final q = _query.trim().toLowerCase();
          if (q.isEmpty) return true;
          return '${t.name} ${t.id} ${t.description} ${t.categories.join(' ')}'
              .toLowerCase()
              .contains(q);
        })
        .toList();
    final shownThemes = filteredThemes.take(_shown).toList();
    final selectedId = _selectedTheme?.id;
    final canStart = !busy && _selectedTheme != null;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        shape: const Border(),
        actions: [
          LanguageSelectorButton(controller: controller),
          const SizedBox(width: StudioSpacing.xs),
          AccountBadgeButton(controller: controller),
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
          padding: const EdgeInsets.all(StudioSpacing.xxl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(StudioSpacing.xxxl - 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Center(
                      child: AsanStudioLogo(height: 52, iconOnly: true),
                    ),
                    const SizedBox(height: StudioSpacing.xl),
                    Text(
                      l10n.t('setup.title'),
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: StudioSpacing.sm),
                    Text(
                      l10n.t('setup.heroSubtitle'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (controller.message != null) ...[
                      const SizedBox(height: StudioSpacing.lg),
                      StudioAlertBanner(
                        tone: controller.messageIsError
                            ? StudioTone.danger
                            : StudioTone.info,
                        message: controller.message!,
                        onDismiss: controller.clearMessage,
                      ),
                    ],
                    const SizedBox(height: StudioSpacing.xxl),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: StudioSpacing.sm,
                      runSpacing: StudioSpacing.sm,
                      children: [
                        Text(
                          l10n.t('setup.themeSectionTitle'),
                          style: theme.textTheme.titleSmall,
                        ),
                        FilledButton.tonalIcon(
                          key: const ValueKey('setup_ai_theme_btn'),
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
                                    setState(() => _selectedTheme = created);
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
                    const SizedBox(height: StudioSpacing.xs),
                    Text(
                      l10n.t('setup.themeSectionSubtitle'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: StudioSpacing.sm),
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
                                      () => _shown = (_shown + 10)
                                          .clamp(0, filteredThemes.length),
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
                        hintText: l10n.t('setup.siteNameHint'),
                      ),
                    ),
                    const SizedBox(height: StudioSpacing.lg),
                    FilledButton.icon(
                      onPressed: !canStart
                          ? null
                          : () => controller.initializeSite(
                              'sample',
                              themeId: _selectedTheme!.id,
                            ),
                      icon: const Icon(Icons.play_lesson_outlined),
                      label: Text(l10n.t('setup.createSample')),
                    ),
                    const SizedBox(height: StudioSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: !canStart
                          ? null
                          : () => controller.initializeSite(
                              'new-site',
                              siteName: _nameController.text,
                              themeId: _selectedTheme!.id,
                            ),
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      label: Text(l10n.t('setup.createEmpty')),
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
