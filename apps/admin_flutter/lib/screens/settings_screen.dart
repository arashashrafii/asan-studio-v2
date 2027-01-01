import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';
import '../widgets/ai_field_chat_sheet.dart';
import '../widgets/ai_workflow_dialogs.dart';
import '../widgets/editing_language_picker.dart';
import '../widgets/gemini_api_key_field.dart';
import '../widgets/language_selector_button.dart';
import '../widgets/legacy_translation_migration_dialog.dart';
import '../widgets/studio_ui.dart';
import '../widgets/theme_import_dialog.dart';
import '../widgets/theme_settings_panel.dart';

class SettingsScreen extends StatefulWidget {
  final StudioController controller;

  const SettingsScreen({super.key, required this.controller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _aiNameRev = 0;
  int _aiTaglineRev = 0;
  String? _contentLangsError;

  StudioController get controller => widget.controller;

  Future<void> _pickAndRestoreBackup(StudioLocalizations l10n) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip', 'json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      controller.showMessage(l10n.t('settings.readFileFailed'), isError: true);
      return;
    }
    await controller.restoreBackup(bytes, file.name);
  }

  Future<void> _showDeleteDataConfirmationDialog(
    StudioLocalizations l10n,
  ) async {
    final confirmCtrl = TextEditingController();
    bool confirmed = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final matches =
              confirmCtrl.text.trim().toLowerCase() == 'delete data';
          return AlertDialog(
            title: Text(l10n.t('settings.deleteDataConfirmTitle')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.t('settings.deleteDataConfirmDesc')),
                const SizedBox(height: StudioSpacing.md),
                TextField(
                  controller: confirmCtrl,
                  decoration: const InputDecoration(hintText: 'delete data'),
                  onChanged: (_) => setDialogState(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(l10n.t('app.cancel')),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: matches
                    ? () {
                        confirmed = true;
                        Navigator.of(ctx).pop();
                      }
                    : null,
                child: Text(l10n.t('settings.deleteDataConfirmAction')),
              ),
            ],
          );
        },
      ),
    );
    confirmCtrl.dispose();
    if (confirmed) {
      final resetSucceeded = await controller.resetSiteData();
      if (resetSucceeded) {
        controller.showMessage(l10n.t('settings.deleteDataSuccess'));
      }
    }
  }

  Future<void> _showImportThemeSampleConfirmationDialog(
    StudioLocalizations l10n,
  ) async {
    final activeTheme = controller.selectedTheme;
    final defaultRepo =
        (activeTheme.repository != null && activeTheme.repository!.isNotEmpty)
        ? activeTheme.repository!
        : (activeTheme.id == 'asan-starter'
              ? 'arashashrafii/asan-starter-theme'
              : '');
    final repoCtrl = TextEditingController(text: defaultRepo);
    String selectedLang = l10n.code == 'fa' ? 'fa' : 'en';
    bool useActiveRepo = true;

    final repos = controller.gitHubStatus?.repositories ?? const [];
    final otherRepos = controller.installedThemes
        .map((t) => t.repository)
        .whereType<String>()
        .where((r) => r.isNotEmpty && r != defaultRepo)
        .toSet()
        .toList();
    final allRepoSuggestions = {...repos, ...otherRepos}.toList();

    bool? confirmed = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final scheme = Theme.of(ctx).colorScheme;
          return AlertDialog(
            title: Row(
              children: [
                Icon(Icons.auto_awesome_motion_outlined, color: scheme.primary),
                const SizedBox(width: StudioSpacing.sm),
                Expanded(
                  child: Text(l10n.t('settings.importThemeSampleTitle')),
                ),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.tf('settings.importThemeSampleConfirmDesc', {
                      'theme': activeTheme.name,
                    }),
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: StudioSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: Text(
                            l10n.t('settings.importSourceActiveTheme'),
                          ),
                          selected: useActiveRepo,
                          onSelected: (val) {
                            if (val) {
                              setDialogState(() {
                                useActiveRepo = true;
                                repoCtrl.text = defaultRepo;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: StudioSpacing.xs),
                      Expanded(
                        child: ChoiceChip(
                          label: Text(
                            l10n.t('settings.importSourceCustomRepo'),
                          ),
                          selected: !useActiveRepo,
                          onSelected: (val) {
                            if (val) {
                              setDialogState(() {
                                useActiveRepo = false;
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: StudioSpacing.md),
                  if (!useActiveRepo && allRepoSuggestions.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      value: allRepoSuggestions.contains(repoCtrl.text.trim())
                          ? repoCtrl.text.trim()
                          : null,
                      decoration: InputDecoration(
                        labelText: l10n.t('settings.importFromRepoLabel'),
                      ),
                      items: allRepoSuggestions
                          .map(
                            (r) => DropdownMenuItem(
                              value: r,
                              child: Text(r, textDirection: TextDirection.ltr),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            repoCtrl.text = val;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: StudioSpacing.sm),
                  ],
                  TextField(
                    controller: repoCtrl,
                    enabled: !useActiveRepo,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: l10n.t('settings.importFromRepoLabel'),
                      hintText: l10n.t('settings.importFromRepoHint'),
                      prefixIcon: const Icon(Icons.code_rounded),
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: StudioSpacing.md),
                  Text(
                    l10n.t('settings.importLangLabel'),
                    style: Theme.of(ctx).textTheme.labelMedium,
                  ),
                  const SizedBox(height: StudioSpacing.xs),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'en',
                        label: Text(l10n.t('settings.importLangEn')),
                      ),
                      ButtonSegment(
                        value: 'fa',
                        label: Text(l10n.t('settings.importLangFa')),
                      ),
                    ],
                    selected: {selectedLang},
                    onSelectionChanged: (set) {
                      if (set.isNotEmpty) {
                        setDialogState(() => selectedLang = set.first);
                      }
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(l10n.t('app.cancel')),
              ),
              FilledButton.icon(
                onPressed: () {
                  confirmed = true;
                  Navigator.of(ctx).pop();
                },
                icon: const Icon(Icons.download_done_rounded, size: 18),
                label: Text(l10n.t('settings.importThemeSampleBtn')),
              ),
            ],
          );
        },
      ),
    );

    final targetRepo = repoCtrl.text.trim();
    repoCtrl.dispose();

    if (confirmed == true) {
      final success = await controller.importThemeExampleData(
        githubRepo: targetRepo.isNotEmpty ? targetRepo : null,
        language: selectedLang,
      );
      if (success) {
        controller.showMessage(l10n.t('settings.importThemeSampleSuccess'));
      } else if (!controller.messageIsError) {
        controller.showMessage(
          l10n.t('settings.importThemeSampleFailed'),
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final site = data.site;
    final errors = controller.fieldErrors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: l10n.t('settings.title'),
          subtitle: l10n.t('settings.subtitle'),
        ),
        LanguageSettingsCard(controller: controller),
        const SizedBox(height: StudioSpacing.lg),

        StudioSectionCard(
          title: l10n.t('settings.appearanceTitle'),
          subtitle: l10n.t('settings.appearanceSubtitle'),
          icon: Icons.palette_outlined,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  icon: const Icon(
                    Icons.brightness_auto_outlined,
                    size: StudioIconSize.sm,
                  ),
                  label: Text(l10n.t('app.themeModeAuto')),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  icon: const Icon(
                    Icons.light_mode_outlined,
                    size: StudioIconSize.sm,
                  ),
                  label: Text(l10n.t('app.themeModeLight')),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  icon: const Icon(
                    Icons.dark_mode_outlined,
                    size: StudioIconSize.sm,
                  ),
                  label: Text(l10n.t('app.themeModeDark')),
                ),
              ],
              selected: {controller.themeMode},
              onSelectionChanged: (selection) {
                controller.setThemeMode(selection.first);
              },
            ),
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),

        ThemeSettingsPanel(
          controller: controller,
          themeGateway: controller.themeGateway,
          themeStorage: controller.themeStorage,
          serverAvailable: controller.serverAvailable,
          activeThemeId: controller.selectedTheme.id,
          onApplyTheme: controller.selectTheme,
          onRefreshThemes: controller.loadThemes,
          onCreateWithAi: () => showAiThemeGeneratorDialog(
            context,
            controller,
            applyImmediately: true,
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),

        // Site Identity & Contact
        StudioSectionCard(
          title: l10n.t('settings.siteInfoTitle'),
          icon: Icons.badge_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      key: ValueKey('site_name_$_aiNameRev'),
                      initialValue: site.name,
                      decoration: InputDecoration(
                        labelText: l10n.t('settings.siteName'),
                        errorText: errors['site.name'],
                      ),
                      onChanged: (v) => controller.updateSiteConfig(
                        controller.content!.site.copyWith(name: v),
                      ),
                    ),
                  ),
                  const SizedBox(width: StudioSpacing.xs),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: AiFieldButton(
                      controller: controller,
                      fieldLabel: l10n.t('settings.siteName'),
                      initialValue: site.name,
                      onApplyText: (text) {
                        controller.updateSiteConfig(
                          controller.content!.site.copyWith(name: text.trim()),
                        );
                        setState(() => _aiNameRev++);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: StudioSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      key: ValueKey('site_tagline_$_aiTaglineRev'),
                      initialValue: site.tagline,
                      decoration: InputDecoration(
                        labelText: l10n.t('settings.siteTagline'),
                      ),
                      onChanged: (v) => controller.updateSiteConfig(
                        controller.content!.site.copyWith(tagline: v),
                      ),
                    ),
                  ),
                  const SizedBox(width: StudioSpacing.xs),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: AiFieldButton(
                      controller: controller,
                      fieldLabel: l10n.t('settings.siteTagline'),
                      initialValue: site.tagline,
                      onApplyText: (text) {
                        controller.updateSiteConfig(
                          controller.content!.site.copyWith(
                            tagline: text.trim(),
                          ),
                        );
                        setState(() => _aiTaglineRev++);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: StudioSpacing.md),
              StudioResponsiveGrid(
                minColumnWidth: 240,
                maxColumns: 2,
                children: [
                  TextFormField(
                    key: const ValueKey('site_email'),
                    initialValue: site.email,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: l10n.t('settings.siteEmail'),
                      errorText: errors['site.email'],
                    ),
                    onChanged: (v) => controller.updateSiteConfig(
                      site.copyWith(email: v.trim()),
                    ),
                  ),
                  TextFormField(
                    key: const ValueKey('site_phone'),
                    initialValue: site.phone,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: l10n.t('settings.sitePhone'),
                    ),
                    onChanged: (v) => controller.updateSiteConfig(
                      site.copyWith(phone: v.trim()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: StudioSpacing.md),
              StudioResponsiveGrid(
                minColumnWidth: 240,
                maxColumns: 2,
                children: [
                  DropdownButtonFormField<String>(
                    value: site.direction == 'rtl' ? 'rtl' : 'ltr',
                    decoration: InputDecoration(
                      labelText: l10n.t('settings.siteContentDir'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'ltr',
                        child: Text(l10n.t('settings.dirLtr')),
                      ),
                      DropdownMenuItem(
                        value: 'rtl',
                        child: Text(l10n.t('settings.dirRtl')),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        controller.updateSiteConfig(
                          site.copyWith(direction: v),
                        );
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),

        // Content Languages (issue #26 P3): default + enabled set.
        // Choices come from the StudioLocaleRegistry (v1); custom BCP 47
        // tags already present on the site stay listed so they can be
        // managed, but new custom tags cannot be typed here yet. The
        // per-site direction above remains the default language's
        // direction; changing default/enabled never re-slugs records.
        StudioSectionCard(
          title: l10n.t('settings.contentLangsTitle'),
          subtitle: l10n.t('settings.contentLangsSubtitle'),
          icon: Icons.language_rounded,
          child: Builder(
            builder: (context) {
              final enabledLangs = site.effectiveEnabledLanguages;
              final defaultTag = site.defaultLanguage;
              final defaultChoices = enabledLangs.contains(defaultTag)
                  ? enabledLangs
                  : [defaultTag, ...enabledLangs];
              final registryCodes = StudioLocaleRegistry.supported
                  .map((def) => def.code)
                  .toList();
              final chipTags = <String>[
                ...registryCodes,
                for (final tag in enabledLangs)
                  if (!registryCodes.contains(tag)) tag,
              ];
              void applyLanguageChange(String? error) {
                setState(() => _contentLangsError = error);
                if (error != null) {
                  controller.showMessage(error, isError: true);
                }
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    key: const ValueKey('settings_default_lang'),
                    value: defaultTag,
                    decoration: InputDecoration(
                      labelText: l10n.t('settings.defaultContentLang'),
                    ),
                    items: [
                      for (final tag in defaultChoices)
                        DropdownMenuItem(
                          value: tag,
                          child: Text(contentLanguageLabel(tag)),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null || v == defaultTag) return;
                      applyLanguageChange(
                        controller.updateContentLanguages(defaultLanguage: v),
                      );
                    },
                  ),
                  const SizedBox(height: StudioSpacing.md),
                  Text(
                    l10n.t('settings.enabledContentLangs'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: StudioSpacing.xs),
                  Wrap(
                    spacing: StudioSpacing.sm,
                    runSpacing: StudioSpacing.xs,
                    children: [
                      for (final tag in chipTags)
                        FilterChip(
                          key: ValueKey('content_lang_chip_$tag'),
                          label: Text(contentLanguageLabel(tag)),
                          selected: enabledLangs.contains(tag),
                          onSelected: (selected) {
                            final next = selected
                                ? [...enabledLangs, tag]
                                : enabledLangs.where((t) => t != tag).toList();
                            applyLanguageChange(
                              controller.updateContentLanguages(
                                enabledLanguages: next,
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  Text(
                    l10n.t('settings.contentLangsHint'),
                    style: theme.textTheme.bodySmall,
                  ),
                  if (_contentLangsError != null) ...[
                    const SizedBox(height: StudioSpacing.sm),
                    Text(
                      _contentLangsError!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                  // Legacy suffixed translations (issue #26 P5): only
                  // shown when deterministic pair proposals exist.
                  // Opening the review never applies anything by itself.
                  Builder(
                    builder: (context) {
                      final detection = controller.legacyMigrationDetection;
                      if (detection == null || !detection.hasProposals) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: StudioSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: OutlinedButton.icon(
                                key: const ValueKey(
                                  'legacy_migration_review_btn',
                                ),
                                onPressed: controller.busy
                                    ? null
                                    : () =>
                                          showLegacyTranslationMigrationDialog(
                                            context,
                                            controller,
                                          ),
                                icon: const Icon(
                                  Icons.link_rounded,
                                  size: StudioIconSize.md,
                                ),
                                label: Text(
                                  l10n.tf('migration.reviewButton', {
                                    'count': detection.pairs.length,
                                  }),
                                ),
                              ),
                            ),
                            const SizedBox(height: StudioSpacing.xs),
                            Text(
                              l10n.t('migration.reviewHint'),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),

        // Backup & Restore
        StudioSectionCard(
          title: l10n.t('overview.backupSectionTitle'),
          subtitle: l10n.t('settings.backupSectionTitle'),
          icon: Icons.backup_outlined,
          child: Wrap(
            spacing: StudioSpacing.md,
            runSpacing: StudioSpacing.md,
            children: [
              FilledButton.icon(
                onPressed: controller.busy ? null : controller.downloadBackup,
                icon: const Icon(
                  Icons.download_rounded,
                  size: StudioIconSize.md,
                ),
                label: Text(l10n.t('overview.downloadBackup')),
              ),
              OutlinedButton.icon(
                onPressed: controller.busy
                    ? null
                    : () => _pickAndRestoreBackup(l10n),
                icon: const Icon(
                  Icons.restore_rounded,
                  size: StudioIconSize.md,
                ),
                label: Text(l10n.t('overview.restoreBackup')),
              ),
              OutlinedButton.icon(
                key: const ValueKey('settings_github_backup_btn'),
                onPressed: controller.busy
                    ? null
                    : () => showGitHubBackupDialog(context, controller),
                icon: const Icon(
                  Icons.cloud_upload_outlined,
                  size: StudioIconSize.md,
                ),
                label: Text(l10n.t('account.backupNowBtn')),
              ),
            ],
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),

        // Personal Gemini API key (stored only in the local secret store).
        // Shared with the AI login dialog so every AI form offers the same
        // key entry and tells the user when a key is saved/removed.
        StudioSectionCard(
          title: l10n.t('settings.geminiKeyTitle'),
          subtitle: l10n.t('settings.geminiKeySubtitle'),
          icon: Icons.key_outlined,
          child: GeminiApiKeyField(controller: controller),
        ),
        const SizedBox(height: StudioSpacing.lg),
        StudioSectionCard(
          title: l10n.t('settings.importThemeSampleTitle'),
          subtitle: l10n.t('settings.importThemeSampleSubtitle'),
          icon: Icons.auto_awesome_motion_outlined,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: controller.busy
                  ? null
                  : () => _showImportThemeSampleConfirmationDialog(l10n),
              icon: const Icon(
                Icons.download_done_rounded,
                size: StudioIconSize.md,
              ),
              label: Text(l10n.t('settings.importThemeSampleBtn')),
            ),
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),
        StudioSectionCard(
          title: l10n.t('settings.openSetupTitle'),
          subtitle: l10n.t('settings.openSetupSubtitle'),
          icon: Icons.restart_alt_rounded,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              key: const ValueKey('settings_open_setup_btn'),
              onPressed: controller.busy ? null : controller.openSetupScreen,
              icon: const Icon(
                Icons.rocket_launch_outlined,
                size: StudioIconSize.md,
              ),
              label: Text(l10n.t('settings.openSetupBtn')),
            ),
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),
        StudioSectionCard(
          title: l10n.t('settings.deleteDataTitle'),
          subtitle: l10n.t('settings.deleteDataSubtitle'),
          icon: Icons.delete_forever_outlined,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
              ),
              onPressed: controller.busy
                  ? null
                  : () => _showDeleteDataConfirmationDialog(l10n),
              icon: const Icon(
                Icons.warning_amber_rounded,
                size: StudioIconSize.md,
              ),
              label: Text(l10n.t('settings.deleteDataBtn')),
            ),
          ),
        ),
        const SizedBox(height: StudioSpacing.sm),
        Text(
          l10n.t('settings.appearanceFooter'),
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
