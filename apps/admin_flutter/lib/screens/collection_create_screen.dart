import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../models/content_v2.dart';
import '../state/studio_controller.dart';
import '../widgets/ai_field_chat_sheet.dart';
import '../widgets/ai_workflow_dialogs.dart';
import '../widgets/help_dialog.dart';
import '../widgets/studio_ui.dart';

class CollectionCreateScreen extends StatefulWidget {
  final StudioController controller;
  final bool showInlineActions;

  const CollectionCreateScreen({
    super.key,
    required this.controller,
    this.showInlineActions = true,
  });

  @override
  State<CollectionCreateScreen> createState() => CollectionCreateScreenState();
}

class CollectionCreateScreenState extends State<CollectionCreateScreen> {
  final _nameCtrl = TextEditingController();
  final _slugCtrl = TextEditingController();
  String _kind = 'content';
  String _layout = 'grid';
  String _loading = 'show-more';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _slugCtrl.dispose();
    super.dispose();
  }

  void submit() {
    final l10n = widget.controller.l10n;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      widget.controller.showMessage(
        l10n.t('val.collectionNameRequired'),
        isError: true,
      );
      return;
    }
    final slug = _slugCtrl.text.trim().isNotEmpty
        ? _slugCtrl.text.trim()
        : slugify(name);
    final created = widget.controller.createCollection(
      name: name,
      slug: slug,
      kind: _kind,
      layout: _layout,
      loading: _loading,
    );
    widget.controller.goTo('collection:${created.id}');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: l10n.t('collections.createTitle'),
          subtitle: l10n.t('collections.createSubtitle'),
          actions: [
            FilledButton.tonalIcon(
              key: const ValueKey('collection_create_ai_btn'),
              onPressed: widget.controller.busy
                  ? null
                  : () async {
                      final created = await showAiCollectionDialog(
                        context,
                        widget.controller,
                      );
                      if (created != null && created.isNotEmpty) {
                        widget.controller.goTo('collection:${created.first.id}');
                      }
                    },
              icon: const Icon(
                Icons.auto_awesome_rounded,
                size: StudioIconSize.md,
              ),
              label: Text(l10n.t('collections.aiCreateOrImport')),
            ),
          ],
        ),
        StudioSectionCard(
          title: l10n.t('collections.detailsTitle'),
          icon: Icons.collections_bookmark_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameCtrl,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: l10n.t('collections.nameLabel'),
                      ),
                    ),
                  ),
                  const SizedBox(width: StudioSpacing.xs),
                  AiFieldButton(
                    controller: widget.controller,
                    fieldLabel: l10n.t('collections.nameLabel'),
                    fieldKind: 'text',
                    initialValue: _nameCtrl.text,
                    onApplyText: (txt) => _nameCtrl.text = txt.trim(),
                  ),
                ],
              ),
              const SizedBox(height: StudioSpacing.md),
              TextField(
                controller: _slugCtrl,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: l10n.t('collections.slugLabel'),
                  hintText: 'articles',
                  suffixIcon: HelpButton(
                    title: l10n.t('pages.slugHelpTitle'),
                    description: l10n.t('collections.slugAutoHelp'),
                    controller: widget.controller,
                  ),
                ),
              ),
              const SizedBox(height: StudioSpacing.lg),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.t('collections.kindLabel'),
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(width: StudioSpacing.xs),
                  HelpButton(
                    title: l10n.t('collections.kindHelpTitle'),
                    description: l10n.t('collections.kindHelpDesc'),
                    controller: widget.controller,
                  ),
                ],
              ),
              const SizedBox(height: StudioSpacing.sm),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'content',
                    icon: const Icon(
                      Icons.library_books_outlined,
                      size: StudioIconSize.sm,
                    ),
                    label: Text(l10n.t('collections.kindContent')),
                  ),
                  ButtonSegment(
                    value: 'gallery',
                    icon: const Icon(
                      Icons.photo_library_outlined,
                      size: StudioIconSize.sm,
                    ),
                    label: Text(l10n.t('collections.kindGallery')),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (sel) {
                  setState(() {
                    _kind = sel.first;
                    if (_kind == 'content' && _layout == 'masonry') {
                      _layout = 'grid';
                    }
                    if (_kind == 'gallery' && _layout == 'list') {
                      _layout = 'grid';
                    }
                  });
                },
              ),
              const SizedBox(height: StudioSpacing.lg),
              StudioResponsiveGrid(
                minColumnWidth: 240,
                maxColumns: 2,
                children: [
                  DropdownButtonFormField<String>(
                    value: _layout,
                    decoration: InputDecoration(
                      labelText: l10n.t('collections.layoutLabel'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'grid',
                        child: Text(l10n.t('collections.layoutGrid')),
                      ),
                      if (_kind == 'content')
                        DropdownMenuItem(
                          value: 'list',
                          child: Text(l10n.t('collections.layoutList')),
                        ),
                      if (_kind == 'gallery')
                        DropdownMenuItem(
                          value: 'masonry',
                          child: Text(l10n.t('collections.layoutMasonry')),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _layout = v);
                    },
                  ),
                  DropdownButtonFormField<String>(
                    value: _loading,
                    decoration: InputDecoration(
                      labelText: l10n.t('collections.loadingLabel'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'show-more',
                        child: Text(l10n.t('collections.loadingShowMore')),
                      ),
                      DropdownMenuItem(
                        value: 'pagination',
                        child: Text(l10n.t('collections.loadingPagination')),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _loading = v);
                    },
                  ),
                ],
              ),
              if (widget.showInlineActions) ...[
                const SizedBox(height: StudioSpacing.xl),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: StudioSpacing.sm,
                    runSpacing: StudioSpacing.sm,
                    children: [
                      OutlinedButton.icon(
                        onPressed: widget.controller.goBack,
                        icon: const Icon(
                          Icons.close_rounded,
                          size: StudioIconSize.md,
                        ),
                        label: Text(l10n.t('app.cancel')),
                      ),
                      FilledButton.icon(
                        onPressed: submit,
                        icon: const Icon(
                          Icons.save_outlined,
                          size: StudioIconSize.md,
                        ),
                        label: Text(l10n.t('app.saveChanges')),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
