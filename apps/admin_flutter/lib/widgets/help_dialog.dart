import 'package:flutter/material.dart';
import '../core/theme/studio_theme.dart';

class HelpButton extends StatelessWidget {
  final String title;
  final String description;
  final double? iconSize;

  const HelpButton({
    super.key,
    required this.title,
    required this.description,
    this.iconSize,
  });

  static Future<void> showHelpPopup(
    BuildContext context, {
    required String title,
    required String description,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          Icons.help_outline_rounded,
          color: Theme.of(ctx).colorScheme.primary,
          size: StudioIconSize.xl,
        ),
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(description),
        ),
        actions: [
          FilledButton.tonalIcon(
            onPressed: () => Navigator.of(ctx).pop(),
            icon: const Icon(Icons.check_rounded, size: StudioIconSize.md),
            label: const Text('بستن'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IconButton(
      tooltip: 'راهنما',
      visualDensity: VisualDensity.compact,
      icon: Icon(
        Icons.help_outline_rounded,
        size: iconSize ?? (StudioIconSize.lg - 2),
        color: theme.colorScheme.onSurfaceVariant,
      ),
      onPressed: () => showHelpPopup(
        context,
        title: title,
        description: description,
      ),
    );
  }
}
