import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';
import '../widgets/hugo_preview_frame.dart';
import '../widgets/offline_preview_dialog.dart';
import '../widgets/studio_ui.dart';

enum _PreviewViewport { desktop, tablet, mobile }

/// In-shell real Hugo site preview screen so navigation drawer/sidebar remains active.
class PreviewScreen extends StatefulWidget {
  final StudioController controller;

  const PreviewScreen({super.key, required this.controller});

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  _PreviewViewport _viewport = _PreviewViewport.desktop;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = widget.controller;
      if (!c.busy && c.previewFiles == null) {
        c.buildLocalSite();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final controller = widget.controller;
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final screenSize = MediaQuery.of(context).size;
    final files = controller.previewFiles;
    final frameHeight = math.max(560.0, screenSize.height - 270);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: l10n.t('preview.title'),
          subtitle: l10n.tf('preview.subtitleWithTheme', {
            'theme': controller.selectedTheme.name,
          }),
          actions: [
            if (files != null && !StudioBreakpoints.isMobile(screenSize.width))
              SegmentedButton<_PreviewViewport>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: _PreviewViewport.desktop,
                    icon: const Icon(
                      Icons.desktop_windows_outlined,
                      size: StudioIconSize.sm,
                    ),
                    tooltip: l10n.t('preview.viewportDesktop'),
                  ),
                  ButtonSegment(
                    value: _PreviewViewport.tablet,
                    icon: const Icon(
                      Icons.tablet_mac_outlined,
                      size: StudioIconSize.sm,
                    ),
                    tooltip: l10n.t('preview.viewportTablet'),
                  ),
                  ButtonSegment(
                    value: _PreviewViewport.mobile,
                    icon: const Icon(
                      Icons.phone_iphone_rounded,
                      size: StudioIconSize.sm,
                    ),
                    tooltip: l10n.t('preview.viewportMobile'),
                  ),
                ],
                selected: {_viewport},
                onSelectionChanged: (sel) {
                  setState(() => _viewport = sel.first);
                },
              ),
            OutlinedButton.icon(
              onPressed: controller.busy ? null : controller.downloadStaticZip,
              icon: const Icon(
                Icons.folder_zip_outlined,
                size: StudioIconSize.md,
              ),
              label: Text(l10n.t('preview.downloadZipButton')),
            ),
            FilledButton.tonalIcon(
              onPressed: () {
                showDialog<void>(
                  context: context,
                  builder: (_) => OfflinePreviewDialog(controller: controller),
                );
              },
              icon: const Icon(
                Icons.open_in_full_rounded,
                size: StudioIconSize.md,
              ),
              label: Text(l10n.t('preview.openFullscreen')),
            ),
          ],
        ),
        if (controller.busy && files == null)
          Card(
            child: StudioLoadingState(
              label: l10n.t('preview.buildingHugo'),
            ),
          )
        else if (files != null)
          LayoutBuilder(
            builder: (context, constraints) {
              final targetWidth = switch (_viewport) {
                _PreviewViewport.desktop => constraints.maxWidth,
                _PreviewViewport.tablet => math.min(
                  constraints.maxWidth,
                  768.0,
                ),
                _PreviewViewport.mobile => math.min(
                  constraints.maxWidth,
                  390.0,
                ),
              };
              return Center(
                child: AnimatedContainer(
                  duration: StudioDurations.fast,
                  width: targetWidth,
                  height: frameHeight,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: StudioRadius.large,
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      HugoPreviewFrame(files: files),
                      if (controller.busy)
                        const Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: LinearProgressIndicator(minHeight: 3),
                        ),
                    ],
                  ),
                ),
              );
            },
          )
        else
          Center(
            child: OutlinedButton(
              onPressed: controller.busy ? null : controller.buildLocalSite,
              child: Text(l10n.t('preview.buildButton')),
            ),
          ),
      ],
    );
  }
}
