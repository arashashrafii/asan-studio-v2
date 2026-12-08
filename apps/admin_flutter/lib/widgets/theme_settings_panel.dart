import 'dart:async';

import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/interfaces/studio_interfaces.dart';
import '../core/theme/studio_theme.dart';
import '../models/theme_config.dart';
import '../state/studio_controller.dart';
import 'ai_workflow_dialogs.dart';
import 'studio_ui.dart';
import 'theme_import_dialog.dart';

class ThemeSettingsPanel extends StatefulWidget {
  final ThemeGateway themeGateway;
  final ThemeSelectionStorage themeStorage;
  final bool serverAvailable;
  final String? activeThemeId;
  final Future<ThemeStateInfo> Function(String themeId)? onApplyTheme;
  final Future<List<InstalledTheme>> Function()? onRefreshThemes;
  final bool usingPureDartFallback;
  final StudioController? controller;
  final VoidCallback? onCreateWithAi;

  const ThemeSettingsPanel({
    super.key,
    required this.themeGateway,
    required this.themeStorage,
    required this.serverAvailable,
    this.activeThemeId,
    this.onApplyTheme,
    this.onRefreshThemes,
    this.usingPureDartFallback = false,
    this.controller,
    this.onCreateWithAi,
  });

  @override
  State<ThemeSettingsPanel> createState() => _ThemeSettingsPanelState();
}

class _ThemeSettingsPanelState extends State<ThemeSettingsPanel> {
  static const int _pageSize = 10;
  static const String _allCategoryKey = '__all__';

  ThemeStateInfo? _info;
  String _choice = '';
  bool _loading = true;
  bool _applying = false;
  String _message = '';
  String _error = '';
  String _catalogMessage = '';
  String _query = '';
  String _category = _allCategoryKey;
  int _shown = _pageSize;
  double _lastLoadedMaxExtent = -1;
  final ScrollController _themeScroll = ScrollController();
  final Set<String> _installing = {};

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_syncFromController);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_syncFromController);
    _themeScroll.dispose();
    super.dispose();
  }

  void _syncFromController() {
    final ctrl = widget.controller;
    if (!mounted || ctrl == null) return;
    final themes = ctrl.installedThemes;
    if (themes.isEmpty) return;
    final activeId = widget.activeThemeId ?? ctrl.selectedTheme.id;
    final active = themes
            .where((t) => t.id == activeId && t.status == 'installed')
            .firstOrNull ??
        ctrl.selectedTheme;
    setState(() {
      _info = ThemeStateInfo(
        selectedTheme: active,
        installedThemes: themes,
        warnings: _info?.warnings ?? const [],
        configAvailable: _info?.configAvailable ?? true,
      );
      if (_choice.isEmpty || !themes.any((t) => t.id == _choice)) {
        _choice = active.id;
      }
    });
  }

  Future<void> _load({bool announceCatalog = false}) async {
    final ctrl = widget.controller;
    if (ctrl != null && !announceCatalog) {
      if (ctrl.installedThemes.isEmpty) {
        await ctrl.loadThemes(refreshRemote: false);
      }
      _syncFromController();
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '';
        });
      }
      unawaited(ctrl.refreshRemoteThemes());
      return;
    }

    setState(() {
      _loading = _info == null;
      _error = '';
    });
    try {
      final result = await widget.themeGateway.getThemeState();
      final refreshed = await widget.onRefreshThemes?.call();
      final saved = await widget.themeStorage.readOfflineTheme();
      final baseThemes = result.installedThemes.isNotEmpty
          ? result.installedThemes
          : (refreshed != null && refreshed.isNotEmpty ? refreshed : [saved]);
      final seenIds = <String>{};
      final themes = <InstalledTheme>[];
      for (final theme in baseThemes) {
        if (seenIds.add(theme.id)) themes.add(theme);
      }
      if (refreshed != null) {
        for (final theme in refreshed) {
          if (seenIds.add(theme.id)) themes.add(theme);
        }
      }
      final activeId = widget.activeThemeId ?? saved.id;
      final active = themes
              .where((t) => t.id == activeId && t.status == 'installed')
              .firstOrNull ??
          result.selectedTheme;
      await widget.themeStorage.writeOfflineTheme(active);
      if (!mounted) return;
      setState(() {
        _info = ThemeStateInfo(
          selectedTheme: active,
          installedThemes: themes,
          warnings: result.warnings,
          configAvailable: result.configAvailable,
        );
        _choice = active.id;
        _shown = _pageSize;
        _lastLoadedMaxExtent = -1;
        if (announceCatalog) {
          final names = themes.map((t) => t.name).join(', ');
          _catalogMessage = context.l10n.tf('themePanel.catalogDetected', {
            'count': '${themes.length}',
            'names': names,
          });
        }
      });
    } catch (_) {
      final saved = await widget.themeStorage.readOfflineTheme();
      if (!mounted) return;
      setState(() {
        _info = ThemeStateInfo(
          selectedTheme: saved,
          installedThemes: [saved],
          warnings: const [],
          configAvailable: true,
        );
        _choice = saved.id;
        _shown = _pageSize;
        _lastLoadedMaxExtent = -1;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _presentDiagnostic(String msg) {
    if (msg.contains('not valid JSON')) {
      return context.l10n.t('themePanel.invalidConfigWarning');
    }
    return msg;
  }

  Future<void> _apply() async {
    if (_choice.isEmpty || _applying) return;
    final info = _info;
    final selectedCandidate =
        info?.installedThemes.where((t) => t.id == _choice).firstOrNull;
    if (selectedCandidate != null && selectedCandidate.status != 'installed') {
      setState(() {
        _error = context.l10n.t('themePanel.installFirstError');
      });
      return;
    }
    setState(() {
      _applying = true;
      _message = '';
      _error = '';
    });
    try {
      final result = widget.onApplyTheme != null
          ? await widget.onApplyTheme!(_choice)
          : await widget.themeGateway.selectTheme(_choice);
      await widget.themeStorage.writeOfflineTheme(result.selectedTheme);
      if (!mounted) return;
      setState(() {
        _info = result;
        _choice = result.selectedTheme.id;
        _message = context.l10n.tf('themePanel.appliedSuccess', {
          'name': result.selectedTheme.name,
        });
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Future<void> _installTheme(InstalledTheme candidate) async {
    if (!candidate.compatible || _installing.contains(candidate.id)) return;
    setState(() {
      _installing.add(candidate.id);
      _error = '';
      _message = '';
    });
    try {
      final updated = await widget.themeGateway.installTheme(candidate);
      if (!mounted) return;
      setState(() {
        final current = _info!;
        final updatedThemes = current.installedThemes
            .map((x) => x.id == candidate.id ? updated : x)
            .toList();
        _info = ThemeStateInfo(
          selectedTheme: current.selectedTheme,
          installedThemes: updatedThemes,
          warnings: current.warnings,
          configAvailable: current.configAvailable,
        );
        _choice = updated.id;
        _message = context.l10n.tf('themePanel.installedReady', {
          'name': updated.name,
        });
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) setState(() => _installing.remove(candidate.id));
    }
  }

  Future<void> _handleCreateWithAi() async {
    if (widget.onCreateWithAi != null) {
      widget.onCreateWithAi!();
      return;
    }
    final ctrl = widget.controller;
    if (ctrl == null) return;
    final created = await showAiThemeGeneratorDialog(context, ctrl);
    if (created != null && mounted) {
      await _load();
      if (!mounted) return;
      setState(() {
        _choice = created.id;
        _message = context.l10n.tf('ai.themeSuccess', {'name': created.name});
      });
    }
  }

  Future<void> _handleImportCustomTheme() async {
    final ctrl = widget.controller;
    if (ctrl == null) return;
    final imported = await showCustomThemeImportDialog(
      context,
      ctrl,
      applyImmediately: true,
    );
    if (imported != null && mounted) {
      await _load();
      if (!mounted) return;
      setState(() {
        _choice = imported.id;
        _message = context.l10n.tf('themeImport.importedMessage', {
          'name': imported.name,
        });
      });
    }
  }

  Widget _buildPreviewThumbnail(BuildContext context, InstalledTheme t) {
    final colorScheme = Theme.of(context).colorScheme;
    final fallback = Container(
      width: 56,
      height: 40,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: StudioRadius.small,
      ),
      child: Icon(
        Icons.web_asset_rounded,
        size: 20,
        color: colorScheme.onSurfaceVariant,
      ),
    );
    if (t.previewBytes != null && t.previewBytes!.isNotEmpty) {
      return ClipRRect(
        borderRadius: StudioRadius.small,
        child: Image.memory(
          t.previewBytes!,
          width: 56,
          height: 40,
          fit: BoxFit.cover,
        ),
      );
    }
    final url = t.previewUrl;
    if (url != null && url.isNotEmpty) {
      return ClipRRect(
        borderRadius: StudioRadius.small,
        child: Image.network(
          url,
          width: 56,
          height: 40,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        ),
      );
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final info = _info;
    final allThemes = info?.installedThemes ?? const <InstalledTheme>[];
    final categorySet = allThemes.expand((e) => e.categories).toSet().toList()
      ..sort();
    final categories = [_allCategoryKey, ...categorySet];
    final activeCategory =
        categories.contains(_category) ? _category : _allCategoryKey;
    final queryLower = _query.trim().toLowerCase();
    final filteredThemes = allThemes.where((t) {
      final matchesCategory = activeCategory == _allCategoryKey ||
          t.categories.contains(activeCategory);
      if (!matchesCategory) return false;
      if (queryLower.isEmpty) return true;
      final searchable =
          '${t.name} ${t.id} ${t.version} ${t.description} ${t.categories.join(' ')}'
              .toLowerCase();
      return searchable.contains(queryLower);
    }).toList();
    final visibleThemes = filteredThemes.take(_shown).toList();
    final hasMore = _shown < filteredThemes.length;
    final selectedThemeObj =
        allThemes.where((t) => t.id == _choice).firstOrNull;
    final canApply = !_applying &&
        _choice.isNotEmpty &&
        (selectedThemeObj == null || selectedThemeObj.status == 'installed') &&
        info != null &&
        (_choice != info.selectedTheme.id || !info.configAvailable);
    final showAiButton =
        widget.controller != null || widget.onCreateWithAi != null;

    final isStreaming =
        _loading || (widget.controller?.loadingRemoteThemes ?? false);
    return StudioSectionCard(
      title: l10n.t('themePanel.title'),
      subtitle: l10n.t('themePanel.subtitle'),
      icon: Icons.palette_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isStreaming)
            const Padding(
              padding: EdgeInsets.only(bottom: StudioSpacing.sm),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (info != null) ...[
            if (widget.usingPureDartFallback)
              Padding(
                padding: const EdgeInsets.only(bottom: StudioSpacing.sm),
                child: StudioAlertBanner(
                  tone: StudioTone.warning,
                  message: l10n.t('preview.usingFallback'),
                ),
              ),
            TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                labelText: l10n.t('search.placeholder'),
              ),
              onChanged: (v) => setState(() {
                _query = v;
                _shown = _pageSize;
                _lastLoadedMaxExtent = -1;
              }),
            ),
            const SizedBox(height: StudioSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: activeCategory,
              decoration: InputDecoration(
                labelText: l10n.t('app.defaultCategory'),
              ),
              items: categories
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(c == _allCategoryKey ? l10n.t('app.all') : c),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _category = v ?? _allCategoryKey;
                _shown = _pageSize;
                _lastLoadedMaxExtent = -1;
              }),
            ),
            const SizedBox(height: StudioSpacing.sm),
            if (_error.isNotEmpty) ...[
              StudioAlertBanner(tone: StudioTone.danger, message: _error),
              const SizedBox(height: StudioSpacing.md),
            ],
            SizedBox(
              height: 360,
              child: filteredThemes.isEmpty
                  ? Center(
                      child: Text(
                        l10n.t('search.noResults'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : NotificationListener<ScrollNotification>(
                      onNotification: (n) {
                        if (n.metrics.axisDirection == AxisDirection.down &&
                            n.metrics.extentAfter < 160 &&
                            n.metrics.maxScrollExtent != _lastLoadedMaxExtent &&
                            _shown < filteredThemes.length) {
                          _lastLoadedMaxExtent = n.metrics.maxScrollExtent;
                          setState(() {
                            _shown = (_shown + _pageSize)
                                .clamp(0, filteredThemes.length);
                          });
                        }
                        return false;
                      },
                      child: Scrollbar(
                        controller: _themeScroll,
                        thumbVisibility: true,
                        child: ListView.builder(
                          controller: _themeScroll,
                          itemCount: visibleThemes.length + (hasMore ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index >= visibleThemes.length) {
                              return Padding(
                                padding:
                                    const EdgeInsets.all(StudioSpacing.sm),
                                child: Center(
                                  child: TextButton.icon(
                                    onPressed: () => setState(() {
                                      _shown = (_shown + _pageSize)
                                          .clamp(0, filteredThemes.length);
                                    }),
                                    icon: const Icon(Icons.expand_more_rounded),
                                    label: Text(
                                      '${l10n.t('collections.loadingShowMore')} (${filteredThemes.length - _shown})',
                                    ),
                                  ),
                                ),
                              );
                            }
                            final t = visibleThemes[index];
                            final isInstalled = t.status == 'installed';
                            final isActive = t.id == info.selectedTheme.id;
                            final isInstalling = _installing.contains(t.id);
                            final categoriesLabel = t.categories.join(', ');
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                RadioListTile<String>(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: StudioSpacing.sm,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: StudioRadius.medium,
                                  ),
                                  value: t.id,
                                  groupValue: _choice,
                                  onChanged: (_applying || !isInstalled)
                                      ? null
                                      : (v) => setState(
                                          () => _choice = v ?? t.id),
                                  title: Row(
                                    children: [
                                      _buildPreviewThumbnail(context, t),
                                      const SizedBox(width: StudioSpacing.sm),
                                      Expanded(child: Text(t.name)),
                                    ],
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.description.isNotEmpty
                                            ? 'v${t.version} · ${t.description}'
                                            : 'v${t.version} · Hugo Theme Contract v1',
                                      ),
                                      Text(
                                        categoriesLabel,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                  secondary: isActive
                                      ? StudioStatusBadge(
                                          label: l10n.t('themePanel.activeBadge'),
                                          tone: StudioTone.success,
                                          icon: Icons.check_rounded,
                                          dense: true,
                                        )
                                      : null,
                                ),
                                if (!isInstalled)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: StudioSpacing.md,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            t.compatible
                                                ? '${l10n.t('themePanel.availableBadge')} · $categoriesLabel'
                                                : (t.error ??
                                                    'Incompatible theme manifest'),
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ),
                                        TextButton.icon(
                                          onPressed: (!t.compatible ||
                                                  isInstalling ||
                                                  _applying)
                                              ? null
                                              : () => _installTheme(t),
                                          icon: isInstalling
                                              ? const SizedBox(
                                                  width: 14,
                                                  height: 14,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                                )
                                              : const Icon(
                                                  Icons.download_rounded,
                                                ),
                                          label: Text(
                                            isInstalling
                                                ? l10n.t('app.loading')
                                                : l10n.t('themePanel.installButton'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
            ),
            for (final w in info.warnings) ...[
              const SizedBox(height: StudioSpacing.sm),
              StudioAlertBanner(
                tone: w.severity == 'error'
                    ? StudioTone.danger
                    : StudioTone.warning,
                message: _presentDiagnostic(w.message),
              ),
            ],
            const SizedBox(height: StudioSpacing.md),
            Wrap(
              spacing: StudioSpacing.sm,
              runSpacing: StudioSpacing.sm,
              children: [
                FilledButton.icon(
                  onPressed: canApply ? _apply : null,
                  icon: _applying
                      ? const SizedBox(
                          width: StudioIconSize.sm,
                          height: StudioIconSize.sm,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.check_circle_outline_rounded,
                          size: StudioIconSize.md,
                        ),
                  label: Text(
                    _applying
                        ? l10n.t('app.saving')
                        : l10n.t('themePanel.applyButton'),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _applying || isStreaming
                      ? null
                      : () async {
                          await widget.onRefreshThemes?.call();
                          await _load(announceCatalog: true);
                        },
                  icon: const Icon(
                    Icons.manage_search_rounded,
                    size: StudioIconSize.md,
                  ),
                  label: Text(l10n.t('themePanel.refreshCatalog')),
                ),
                if (showAiButton)
                  FilledButton.tonalIcon(
                    key: const ValueKey('theme_panel_ai_create_btn'),
                    onPressed: _applying ? null : _handleCreateWithAi,
                    icon: const Icon(
                      Icons.auto_awesome_rounded,
                      size: StudioIconSize.md,
                    ),
                    label: Text(l10n.t('themePanel.createWithAi')),
                  ),
                if (widget.controller != null)
                  OutlinedButton.icon(
                    key: const ValueKey('theme_panel_import_btn'),
                    onPressed: _applying ? null : _handleImportCustomTheme,
                    icon: const Icon(
                      Icons.folder_zip_outlined,
                      size: StudioIconSize.md,
                    ),
                    label: Text(l10n.t('themePanel.importCustom')),
                  ),
              ],
            ),
            if (_catalogMessage.isNotEmpty) ...[
              const SizedBox(height: StudioSpacing.md),
              Container(
                padding: const EdgeInsets.all(StudioSpacing.md),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLow,
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                  borderRadius: StudioRadius.medium,
                ),
                child: Text(
                  _catalogMessage,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
          if (_message.isNotEmpty) ...[
            const SizedBox(height: StudioSpacing.md),
            StudioAlertBanner(tone: StudioTone.success, message: _message),
          ],
        ],
      ),
    );
  }
}
