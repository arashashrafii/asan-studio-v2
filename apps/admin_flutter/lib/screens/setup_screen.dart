import 'package:flutter/material.dart';
import '../core/theme/studio_theme.dart';
import '../models/theme_config.dart';
import '../state/studio_controller.dart';
import '../widgets/asan_studio_logo.dart';
import '../widgets/studio_ui.dart';

class SetupScreen extends StatefulWidget {
  final StudioController controller;

  const SetupScreen({super.key, required this.controller});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  InstalledTheme? _selectedTheme;
  final _nameController = TextEditingController(text: 'استودیو من');

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = widget.controller.busy;
    final atelierSelected = _selectedTheme == bundledAtelierTheme;
    final canStart = !busy && _selectedTheme != null;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        shape: const Border(),
        actions: [
          IconButton(
            tooltip: isDark ? 'حالت روشن' : 'حالت تاریک',
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            onPressed: () =>
                widget.controller.toggleThemeMode(theme.brightness),
          ),
          const SizedBox(width: StudioSpacing.sm),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(StudioSpacing.xxl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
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
                      'راه‌اندازی Asan Studio',
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: StudioSpacing.sm),
                    Text(
                      'ابتدا قالب را انتخاب کنید. سپس با یک سایت خالی یا نمونهٔ شخصی شروع کنید.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (widget.controller.message != null) ...[
                      const SizedBox(height: StudioSpacing.lg),
                      StudioAlertBanner(
                        tone: widget.controller.messageIsError
                            ? StudioTone.danger
                            : StudioTone.info,
                        message: widget.controller.message!,
                        onDismiss: widget.controller.clearMessage,
                      ),
                    ],
                    const SizedBox(height: StudioSpacing.xxl),
                    Text('قالب سایت', style: theme.textTheme.titleSmall),
                    const SizedBox(height: StudioSpacing.sm),
                    Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      color: atelierSelected
                          ? theme.colorScheme.primaryContainer
                          : theme.colorScheme.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: StudioRadius.medium,
                        side: BorderSide(
                          color: atelierSelected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: InkWell(
                        onTap: busy
                            ? null
                            : () => setState(
                                () => _selectedTheme = bundledAtelierTheme,
                              ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AspectRatio(
                              aspectRatio: 720 / 520,
                              child: Image.asset(
                                'assets/themes/atelier.png',
                                fit: BoxFit.contain,
                                semanticLabel: 'پیش‌نمایش قالب Atelier',
                              ),
                            ),
                            ListTile(
                              title: const Text('Atelier'),
                              selected: atelierSelected,
                              trailing: Icon(
                                atelierSelected
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                              ),
                              enabled: !busy,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: StudioSpacing.md),
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'نام سایت (برای سایت تازه)',
                      ),
                    ),
                    const SizedBox(height: StudioSpacing.lg),
                    FilledButton.icon(
                      onPressed: !canStart
                          ? null
                          : () => widget.controller.initializeSite('sample'),
                      icon: const Icon(Icons.play_lesson_outlined),
                      label: const Text('داده نمونه'),
                    ),
                    const SizedBox(height: StudioSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: !canStart
                          ? null
                          : () => widget.controller.initializeSite(
                              'new-site',
                              siteName: _nameController.text,
                            ),
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      label: const Text('سایت خالی'),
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
