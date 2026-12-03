import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';
import '../widgets/hugo_preview_frame.dart';
import '../widgets/offline_preview_dialog.dart';
import '../widgets/site_preview_view.dart';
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
      if (!c.busy && kIsWeb && c.webPreviewFiles == null) {
        c.buildLocalSite();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final screenSize = MediaQuery.of(context).size;
    final files = controller.webPreviewFiles;
    final showLiveHugo = kIsWeb && files != null;
    final frameHeight = math.max(560.0, screenSize.height - 270);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: 'پیش‌نمایش سایت',
          subtitle: kIsWeb
              ? 'خروجی واقعی ساخته شده با Hugo؛ صفحه‌ها و مسیرها را مستقیماً بررسی کنید.'
              : 'نمای شبیه‌سازی‌شده از محتوای فعلی سایت',
          actions: [
            if (showLiveHugo && !StudioBreakpoints.isMobile(screenSize.width))
              SegmentedButton<_PreviewViewport>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: _PreviewViewport.desktop,
                    icon: Icon(
                      Icons.desktop_windows_outlined,
                      size: StudioIconSize.sm,
                    ),
                    tooltip: 'نمای دسکتاپ',
                  ),
                  ButtonSegment(
                    value: _PreviewViewport.tablet,
                    icon: Icon(
                      Icons.tablet_mac_outlined,
                      size: StudioIconSize.sm,
                    ),
                    tooltip: 'نمای تبلت (768px)',
                  ),
                  ButtonSegment(
                    value: _PreviewViewport.mobile,
                    icon: Icon(
                      Icons.phone_iphone_rounded,
                      size: StudioIconSize.sm,
                    ),
                    tooltip: 'نمای موبایل (390px)',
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
              label: const Text('خروجی ZIP سایت'),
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
              label: const Text('نمای تمام‌صفحه'),
            ),
          ],
        ),
        if (kIsWeb && controller.busy && files == null)
          const Card(
            child: StudioLoadingState(
              label: 'در حال ساخت پیش‌نمایش واقعی Hugo…',
            ),
          )
        else if (showLiveHugo)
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
        else if (kIsWeb)
          Center(
            child: OutlinedButton(
              onPressed: controller.busy ? null : controller.buildLocalSite,
              child: const Text('ساخت پیش‌نمایش Hugo'),
            ),
          )
        else
          SitePreviewView(controller: controller),
      ],
    );
  }
}
