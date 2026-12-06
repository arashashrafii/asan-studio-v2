import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';
import '../widgets/help_dialog.dart';
import '../widgets/studio_ui.dart';
import '../widgets/theme_settings_panel.dart';

class SettingsScreen extends StatelessWidget {
  final StudioController controller;

  const SettingsScreen({super.key, required this.controller});

  Future<void> _pickAndRestoreBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      controller.showMessage(
        'خواندن فایل انتخاب‌شده ممکن نشد.',
        isError: true,
      );
      return;
    }
    await controller.restoreBackup(bytes, file.name);
  }

  @override
  Widget build(BuildContext context) {
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final site = data.site;
    final errors = controller.fieldErrors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StudioPageHeader(
          title: 'تنظیمات و قالب',
          subtitle: 'مدیریت ظاهر داشبورد، قالب سایت، مشخصات هویتی و پشتیبان‌گیری',
        ),
        StudioSectionCard(
          title: 'ظاهر برنامه (حالت روشن / تاریک)',
          subtitle: 'تغییر حالت نمایش پنل مدیریت بدون تأثیر بر قالب خروجی سایت',
          icon: Icons.palette_outlined,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  icon: Icon(
                    Icons.brightness_auto_outlined,
                    size: StudioIconSize.sm,
                  ),
                  label: Text('خودکار سیستم'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  icon: Icon(
                    Icons.light_mode_outlined,
                    size: StudioIconSize.sm,
                  ),
                  label: Text('روشن'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  icon: Icon(
                    Icons.dark_mode_outlined,
                    size: StudioIconSize.sm,
                  ),
                  label: Text('تاریک'),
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
          themeGateway: controller.themeGateway,
          themeStorage: controller.themeStorage,
          serverAvailable: controller.serverAvailable,
          activeThemeId: controller.selectedTheme.id,
          onApplyTheme: controller.selectTheme,
          onRefreshThemes: controller.loadThemes,
          usingPureDartFallback: controller.usingPureDartFallback,
        ),
        const SizedBox(height: StudioSpacing.lg),

        // Site Identity & Contact
        StudioSectionCard(
          title: 'هویت و اطلاعات تماس سایت',
          icon: Icons.badge_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: ValueKey('site_name_${site.name.hashCode}'),
                initialValue: site.name,
                decoration: InputDecoration(
                  labelText: 'نام سایت',
                  errorText: errors['site.name'],
                ),
                onChanged: (v) => controller.updateSiteConfig(
                  site.copyWith(name: v),
                ),
              ),
              const SizedBox(height: StudioSpacing.md),
              TextFormField(
                key: ValueKey('site_tagline_${site.tagline.hashCode}'),
                initialValue: site.tagline,
                decoration: const InputDecoration(
                  labelText: 'شعار یا معرفی کوتاه',
                ),
                onChanged: (v) => controller.updateSiteConfig(
                  site.copyWith(tagline: v),
                ),
              ),
              const SizedBox(height: StudioSpacing.md),
              StudioResponsiveGrid(
                minColumnWidth: 240,
                maxColumns: 2,
                children: [
                  TextFormField(
                    key: ValueKey('site_email_${site.email.hashCode}'),
                    initialValue: site.email,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'ایمیل تماس',
                      errorText: errors['site.email'],
                    ),
                    onChanged: (v) => controller.updateSiteConfig(
                      site.copyWith(email: v.trim()),
                    ),
                  ),
                  TextFormField(
                    key: ValueKey('site_phone_${site.phone.hashCode}'),
                    initialValue: site.phone,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(labelText: 'شماره تماس'),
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
                    decoration: const InputDecoration(labelText: 'جهت متن سایت'),
                    items: const [
                      DropdownMenuItem(
                        value: 'rtl',
                        child: Text('راست‌به‌چپ (RTL)'),
                      ),
                      DropdownMenuItem(
                        value: 'ltr',
                        child: Text('چپ‌به‌راست (LTR)'),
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
                    key: ValueKey('site_lang_${site.language.hashCode}'),
                    initialValue: site.language,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'کد زبان (مثلاً fa یا en)',
                      suffixIcon: HelpButton(
                        title: 'راهنمای کد زبان',
                        description:
                            'کد دوحرفی زبان استاندارد (مانند fa برای فارسی یا en برای انگلیسی) که در تگ HTML سایت قرار می‌گیرد.',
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
          title: 'پشتیبان‌گیری و بازیابی',
          subtitle:
              'تمامی صفحه‌ها، مجموعه‌ها و تصاویر شما در یک فایل JSON قابل دریافت و انتقال است.',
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
                label: const Text('دانلود نسخهٔ پشتیبان'),
              ),
              OutlinedButton.icon(
                onPressed: controller.busy ? null : _pickAndRestoreBackup,
                icon: const Icon(
                  Icons.restore_rounded,
                  size: StudioIconSize.md,
                ),
                label: const Text('بازیابی از فایل پشتیبان'),
              ),
            ],
          ),
        ),
        const SizedBox(height: StudioSpacing.sm),
        Text(
          'حالت ظاهر فعلی در حافظهٔ محلی دستگاه ذخیره می‌شود.',
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
