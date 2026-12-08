import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';
import '../widgets/ai_field_chat_sheet.dart';
import '../widgets/ai_workflow_dialogs.dart';
import '../widgets/help_dialog.dart';
import '../widgets/language_selector_button.dart';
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
      controller.showMessage(
        l10n.t('settings.readFileFailed'),
        isError: true,
      );
      return;
    }
    await controller.restoreBackup(bytes, file.name);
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
          usingPureDartFallback: controller.usingPureDartFallback,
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
                          controller.content!.site.copyWith(tagline: text.trim()),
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
                  TextFormField(
                    key: const ValueKey('site_lang'),
                    initialValue: site.language,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: l10n.t('settings.siteContentLang'),
                      suffixIcon: HelpButton(
                        title: l10n.t('settings.langCodeHelpTitle'),
                        description: l10n.t('settings.langCodeHelpDesc'),
                        controller: controller,
                      ),
                    ),
                    onChanged: (v) => controller.updateSiteConfig(
                      site.copyWith(language: v.trim()),
                    ),
                  ),
                ],
              ),
            ],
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
