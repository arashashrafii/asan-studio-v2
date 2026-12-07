import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';
import 'hugo_preview_frame.dart';

class OfflinePreviewDialog extends StatelessWidget {
  final StudioController controller;

  const OfflinePreviewDialog({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final width = MediaQuery.of(context).size.width;
    final isMobile = StudioBreakpoints.isMobile(width);

    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 64,
          title: Text('${l10n.t('preview.title')} — ${data.site.name}'),
          leading: IconButton(
            tooltip: l10n.t('app.back'),
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
          actions: [
            if (isMobile)
              IconButton(
                tooltip: l10n.t('preview.downloadZipButton'),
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
                label: Text(l10n.t('preview.downloadZipButton')),
              ),
              const SizedBox(width: StudioSpacing.md),
            ],
          ],
        ),
        body: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final files = controller.previewFiles;
            if (files != null) return HugoPreviewFrame(files: files);
            if (controller.busy) {
              return const Center(child: CircularProgressIndicator());
            }
            return Center(
              child: OutlinedButton(
                onPressed: controller.buildLocalSite,
                child: Text(l10n.t('preview.rebuildButton')),
              ),
            );
          },
        ),
      ),
    );
  }
}
