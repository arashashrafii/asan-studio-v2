import 'package:flutter/material.dart';
import '../core/interfaces/studio_interfaces.dart';
import '../core/theme/studio_theme.dart';
import '../models/theme_config.dart';
import 'studio_ui.dart';

class ThemeSettingsPanel extends StatefulWidget {
  final ThemeGateway themeGateway;
  final ThemeSelectionStorage themeStorage;
  final bool serverAvailable;
  final String? activeThemeId;
  final Future<ThemeStateInfo> Function(String themeId)? onApplyTheme;
  final Future<List<InstalledTheme>> Function()? onRefreshThemes;

  const ThemeSettingsPanel({
    super.key,
    required this.themeGateway,
    required this.themeStorage,
    required this.serverAvailable,
    this.activeThemeId,
    this.onApplyTheme,
    this.onRefreshThemes,
  });

  @override
  State<ThemeSettingsPanel> createState() => _ThemeSettingsPanelState();
}

class _ThemeSettingsPanelState extends State<ThemeSettingsPanel> {
  ThemeStateInfo? _info;
  String _choice = '';
  bool _loading = true;
  bool _applying = false;
  String _message = '';
  String _error = '';
  String _catalogMessage = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool announceCatalog = false}) async {
    setState(() => _loading = true);
    try {
      final result = await widget.themeGateway.getThemeState();
      final saved = await widget.themeStorage.readOfflineTheme();
      final themes = result.installedThemes.isNotEmpty
          ? result.installedThemes
          : [saved];
      final activeId = widget.activeThemeId ?? saved.id;
      final active = themes.where((t) => t.id == activeId).firstOrNull ??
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
        if (announceCatalog) {
          final names = themes.map((t) => t.name).join('، ');
          _catalogMessage =
              '${themes.length} قالب استاندارد Hugo به‌صورت آفلاین شناسایی شد ($names).';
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
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _presentDiagnostic(String msg) {
    if (msg.contains('not valid JSON')) {
      return 'فایل تنظیمات قالب قابل‌خواندن نیست. «اعمال قالب» را بزنید؛ محتوای سایت تغییر نمی‌کند.';
    }
    return msg;
  }

  Future<void> _apply() async {
    if (_choice.isEmpty || _applying) return;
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
        _message =
            'قالب ${result.selectedTheme.name} ساخته و فعال شد.';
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = _info;

    return StudioSectionCard(
      title: 'قالب سایت (Hugo)',
      subtitle:
          'قالب فقط ظاهر سایت را تعیین می‌کند. صفحه‌ها، مجموعه‌ها و تصاویر شما جداگانه نگهداری می‌شوند.',
      icon: Icons.palette_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_loading)
            const LinearProgressIndicator()
          else if (info != null) ...[
            if (_error.isNotEmpty) ...[
              StudioAlertBanner(tone: StudioTone.danger, message: _error),
              const SizedBox(height: StudioSpacing.md),
            ],
            for (final t in info.installedThemes)
              RadioListTile<String>(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: StudioSpacing.sm,
                ),
                shape: RoundedRectangleBorder(borderRadius: StudioRadius.medium),
                value: t.id,
                groupValue: _choice,
                onChanged: _applying
                    ? null
                    : (v) => setState(() => _choice = v ?? t.id),
                title: Row(
                  children: [
                    if (t.previewBytes != null && t.previewBytes!.isNotEmpty) ...[
                      ClipRRect(
                        borderRadius: StudioRadius.small,
                        child: Image.memory(
                          t.previewBytes!,
                          width: 48,
                          height: 36,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: StudioSpacing.sm),
                    ],
                    Expanded(child: Text(t.name)),
                  ],
                ),
                subtitle: Text(
                  t.description.isNotEmpty
                      ? 'نسخهٔ ${t.version} · ${t.description}'
                      : 'نسخهٔ ${t.version} · قالب داخلی Hugo (بدون نیاز به اینترنت)',
                ),
                secondary: t.id == info.selectedTheme.id
                    ? const StudioStatusBadge(
                        label: 'فعال',
                        tone: StudioTone.success,
                        icon: Icons.check_rounded,
                        dense: true,
                      )
                    : null,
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
                  onPressed: (_applying ||
                          _choice.isEmpty ||
                          (_choice == info.selectedTheme.id &&
                              info.configAvailable))
                      ? null
                      : _apply,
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
                    _applying ? 'در حال ساخت…' : 'اعمال قالب',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _applying
                      ? null
                      : () async {
                          await widget.onRefreshThemes?.call();
                          await _load(announceCatalog: true);
                        },
                  icon: const Icon(
                    Icons.manage_search_rounded,
                    size: StudioIconSize.md,
                  ),
                  label: const Text('بررسی قالب‌ها'),
                ),
              ],
            ),
            const SizedBox(height: StudioSpacing.md),
            Container(
              padding: const EdgeInsets.all(StudioSpacing.md),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                border: Border.all(color: theme.colorScheme.outlineVariant),
                borderRadius: StudioRadius.medium,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'مخزن داخلی قالب‌ها: تمام قالب‌های استاندارد Hugo درون برنامه تعبیه شده‌اند و ۱۰۰٪ آفلاین کار می‌کنند.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (_catalogMessage.isNotEmpty) ...[
                    const SizedBox(height: StudioSpacing.xs),
                    Text(
                      _catalogMessage,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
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
