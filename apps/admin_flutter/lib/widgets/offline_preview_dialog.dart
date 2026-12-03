import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';
import 'hugo_preview_frame.dart';
import 'site_preview_view.dart';

class OfflinePreviewDialog extends StatelessWidget {
  final StudioController controller;

  const OfflinePreviewDialog({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();
    final width = MediaQuery.of(context).size.width;
    final isMobile = StudioBreakpoints.isMobile(width);

    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 64,
          title: Text('پیش‌نمایش سایت — ${data.site.name}'),
          leading: IconButton(
            tooltip: 'بازگشت به استودیو',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
          actions: [
            if (isMobile)
              IconButton(
                tooltip: 'خروجی ZIP سایت',
                icon: const Icon(Icons.folder_zip_outlined),
                onPressed: controller.busy
                    ? null
                    : controller.downloadStaticZip,
              )
            else ...[
              OutlinedButton.icon(
                onPressed: controller.busy
                    ? null
                    : controller.downloadStaticZip,
                icon: const Icon(
                  Icons.folder_zip_outlined,
                  size: StudioIconSize.md,
                ),
                label: const Text('خروجی ZIP سایت'),
              ),
              const SizedBox(width: StudioSpacing.md),
            ],
          ],
        ),
        body: kIsWeb
            ? ListenableBuilder(
                listenable: controller,
                builder: (context, _) {
                  final files = controller.webPreviewFiles;
                  if (files != null) return HugoPreviewFrame(files: files);
                  if (controller.busy) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return Center(
                    child: OutlinedButton(
                      onPressed: controller.buildLocalSite,
                      child: const Text('ساخت پیش‌نمایش Hugo'),
                    ),
                  );
                },
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: StudioBreakpoints.contentMaxWidth,
                  ),
                  child: ListView(
                    padding: EdgeInsets.all(StudioSpacing.pagePadding(width)),
                    children: [SitePreviewView(controller: controller)],
                  ),
                ),
              ),
      ),
    );
  }
}
