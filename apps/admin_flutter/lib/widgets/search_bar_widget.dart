import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../services/analytics_search.dart';
import '../state/studio_controller.dart';
import 'studio_ui.dart';

class StudioSearchButton extends StatelessWidget {
  final StudioController controller;
  final bool compact;

  const StudioSearchButton({
    super.key,
    required this.controller,
    this.compact = false,
  });

  void _openDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => _SearchDialog(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (compact) {
      return IconButton(
        tooltip: l10n.t('search.placeholder'),
        icon: const Icon(Icons.search_rounded),
        onPressed: () => _openDialog(context),
      );
    }
    return OutlinedButton.icon(
      onPressed: () => _openDialog(context),
      icon: const Icon(Icons.search_rounded, size: StudioIconSize.md),
      label: Text(l10n.t('search.placeholder')),
    );
  }
}

class _SearchDialog extends StatefulWidget {
  final StudioController controller;

  const _SearchDialog({required this.controller});

  @override
  State<_SearchDialog> createState() => _SearchDialogState();
}

class _SearchDialogState extends State<_SearchDialog> {
  final _textController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final data = widget.controller.content;
    final results =
        data == null ? <SearchResult>[] : searchContentV2(data, _query);

    return AlertDialog(
      title: Text(l10n.t('search.placeholder')),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _textController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: l10n.t('search.placeholder'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          tooltip: l10n.t('app.discard'),
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _textController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: StudioSpacing.md),
              if (_query.trim().isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: StudioSpacing.xl),
                  child: Text(
                    l10n.t('search.placeholder'),
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                )
              else if (results.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: StudioSpacing.xl),
                  child: Column(
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: StudioIconSize.xl,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: StudioSpacing.sm),
                      Text(
                        l10n.t('search.noResults'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 340),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: results.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (ctx, idx) {
                      final r = results[idx];
                      return ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(StudioSpacing.sm),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: StudioRadius.small,
                          ),
                          child: Icon(
                            r.kind == 'page'
                                ? Icons.article_outlined
                                : Icons.folder_copy_outlined,
                            size: StudioIconSize.md,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        title: Text(r.title),
                        subtitle: Text(
                          r.snippet,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: StudioStatusBadge(
                          label: r.kindLabel,
                          tone: StudioTone.neutral,
                          dense: true,
                        ),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          widget.controller.goTo(r.target);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded, size: StudioIconSize.md),
          label: Text(l10n.t('app.close')),
        ),
      ],
    );
  }
}
