import 'package:flutter/material.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';

class OfflineMediaImage extends StatelessWidget {
  final StudioController controller;
  final String src;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const OfflineMediaImage({
    super.key,
    required this.controller,
    required this.src,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final bytes = controller.mediaService.bytesForSrc(src);
    final resolved = controller.resolveMediaUrl(src);
    final bundled = controller.mediaService.bundledAssetForSrc(src);

    Widget image;
    if (bytes != null) {
      image = Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _placeholder(context),
      );
    } else if (bundled != null) {
      image = Image.asset(
        bundled,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _placeholder(context),
      );
    } else if (resolved.startsWith('http://') ||
        resolved.startsWith('https://') ||
        resolved.startsWith('/')) {
      image = Image.network(
        resolved,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _placeholder(context),
      );
    } else {
      image = _placeholder(context);
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: image);
    }
    return image;
  }

  Widget _placeholder(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: borderRadius ?? StudioRadius.small,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.image_outlined,
        size: StudioIconSize.lg,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
