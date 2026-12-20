import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../models/content_v2.dart';
import '../state/studio_controller.dart';
import '../widgets/help_dialog.dart';
import '../widgets/studio_ui.dart';

class CollectionSettingsScreen extends StatefulWidget {
  final StudioController controller;
  final String collectionId;

  const CollectionSettingsScreen({
    super.key,
    required this.controller,
    required this.collectionId,
  });

  @override
  State<CollectionSettingsScreen> createState() =>
      _CollectionSettingsScreenState();
}

class _CollectionSettingsScreenState extends State<CollectionSettingsScreen> {
  final _tagInputCtrl = TextEditingController();
  final _fieldLabelCtrl = TextEditingController();
  String _newFieldType = 'text';
  String _newFieldFormat = 'plain';

  @override
  void dispose() {
    _tagInputCtrl.dispose();
    _fieldLabelCtrl.dispose();
    super.dispose();
  }

  List<String> _crossCollectionTagSuggestions(
    ContentV2 data,
    CollectionV2 current,
  ) {
    final ownNames = tagFieldsForCollection(current)
        .expand((f) => f.categories)
        .map((c) => c.name.trim())
        .toSet();
    final suggestions = <String>{};
    for (final c in data.collections) {
      if (c.id == current.id) continue;
      for (final f in tagFieldsForCollection(c)) {
        for (final cat in f.categories) {
          final name = cat.name.trim();
          if (name.isNotEmpty && !ownNames.contains(name)) {
            suggestions.add(name);
          }
        }
      }
    }
    return suggestions.toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final data = widget.controller.content;
    // Issue #26 P3: a group opened from any variant shows the
    // editing-language variant when one exists.
    final collection = widget.controller.resolveCollectionForEditing(
      widget.collectionId,
    );
    if (data == null || collection == null) {
      return StudioEmptyState(
        icon: Icons.collections_bookmark_outlined,
        title: l10n.t('collections.notFound'),
        description: l10n.t('collections.notFoundDesc'),
      );
    }

    final theme = Theme.of(context);
    final tagFields = tagFieldsForCollection(collection);
    final primaryTagField = tagFields.isNotEmpty ? tagFields.first : null;
    final suggestions = _crossCollectionTagSuggestions(data, collection);
    final textFields = collection.fields.where((f) => f.type == 'text').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: l10n.tf('collections.settingsPageTitle', {
            'name': collection.name,
          }),
          subtitle: l10n.tf('collections.settingsPageSubtitle', {
            'route': collection.routeBase,
          }),
        ),
        StudioSectionCard(
          title: l10n.t('collections.basicSettingsTitle'),
          icon: Icons.tune_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: ValueKey('col_name_${collection.id}'),
                initialValue: collection.name,
                textDirection:
                    directionForLanguage(
                          resolveLanguageTag(
                            collection.language,
                            data.defaultLanguage,
                          ),
                        ) ==
                        'rtl'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: l10n.t('collections.nameLabel'),
                ),
                onChanged: (v) => widget.controller.updateCollection(
                  collection.copyWith(name: v),
                ),
              ),
              const SizedBox(height: StudioSpacing.md),
              TextFormField(
                key: ValueKey('col_slug_${collection.id}'),
                initialValue: collection.slug,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: l10n.t('collections.slugLabel'),
                  suffixIcon: HelpButton(
                    title: l10n.t('pages.slugHelpTitle'),
                    description: l10n.t('collections.slugAutoHelp'),
                    controller: widget.controller,
                  ),
                ),
                onChanged: (v) => widget.controller.updateCollection(
                  collection.copyWith(
                    slug: v.trim(),
                    routeBase: v.trim(),
                  ),
                ),
              ),
              const SizedBox(height: StudioSpacing.md),
              Wrap(
                spacing: StudioSpacing.md,
                runSpacing: StudioSpacing.md,
                children: [
                  SizedBox(
                    width: 220,
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: collection.listLayout,
                      decoration: InputDecoration(
                        labelText: l10n.t('collections.layoutLabel'),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'grid',
                          child: Text(l10n.t('collections.layoutGrid')),
                        ),
                        if (collection.kind == 'content')
                          DropdownMenuItem(
                            value: 'list',
                            child: Text(l10n.t('collections.layoutList')),
                          ),
                        if (collection.kind == 'gallery')
                          DropdownMenuItem(
                            value: 'masonry',
                            child: Text(l10n.t('collections.layoutMasonry')),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          widget.controller.updateCollection(
                            collection.copyWith(listLayout: v),
                          );
                        }
                      },
                    ),
                  ),
                  SizedBox(
                    width: 230,
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: collection.loading,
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
                        if (v != null) {
                          widget.controller.updateCollection(
                            collection.copyWith(loading: v),
                          );
                        }
                      },
                    ),
                  ),
                  SizedBox(
                    width: 170,
                    child: TextFormField(
                      key: ValueKey('col_ps_${collection.id}'),
                      initialValue: '${collection.pageSize}',
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.t('collections.pageSizeLabel'),
                      ),
                      onChanged: (v) {
                        final n = int.tryParse(v);
                        if (n != null && n >= 1 && n <= 100) {
                          widget.controller.updateCollection(
                            collection.copyWith(pageSize: n),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
              if (textFields.isNotEmpty) ...[
                const SizedBox(height: StudioSpacing.md),
                DropdownButtonFormField<String?>(
                  value: textFields.any(
                          (f) => f.id == collection.excerptSourceFieldId)
                      ? collection.excerptSourceFieldId
                      : null,
                  decoration: InputDecoration(
                    labelText: l10n.t('collections.excerptSourceLabel'),
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(l10n.t('collections.excerptNoAuto')),
                    ),
                    for (final f in textFields)
                      DropdownMenuItem<String?>(
                        value: f.id,
                        child: Text(f.label),
                      ),
                  ],
                  onChanged: (v) => widget.controller.updateCollection(
                    collection.copyWith(
                      excerptSourceFieldId: v,
                      clearExcerptSource: v == null,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),

        // Tag management
        if (primaryTagField != null) ...[
          StudioSectionCard(
            title: l10n.t('collections.tagsTitle'),
            subtitle: l10n.t('collections.tagsSubtitle'),
            icon: Icons.sell_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final input = TextField(
                      controller: _tagInputCtrl,
                      decoration: InputDecoration(
                        labelText: l10n.t('collections.addTagHint'),
                        isDense: true,
                      ),
                      onSubmitted: (_) {
                        widget.controller.addTagToCollection(
                          collection.id,
                          primaryTagField.id,
                          _tagInputCtrl.text,
                        );
                        _tagInputCtrl.clear();
                      },
                    );
                    final addButton = SizedBox(
                      height: 44,
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          widget.controller.addTagToCollection(
                            collection.id,
                            primaryTagField.id,
                            _tagInputCtrl.text,
                          );
                          _tagInputCtrl.clear();
                        },
                        icon: const Icon(
                          Icons.add_rounded,
                          size: StudioIconSize.md,
                        ),
                        label: Text(l10n.t('collections.addTagButton')),
                      ),
                    );
                    if (StudioBreakpoints.isMobile(constraints.maxWidth)) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          input,
                          const SizedBox(height: StudioSpacing.sm),
                          addButton,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: input),
                        const SizedBox(width: StudioSpacing.sm),
                        addButton,
                      ],
                    );
                  },
                ),
                const SizedBox(height: StudioSpacing.md),
                if (primaryTagField.categories.isEmpty)
                  Text(
                    l10n.t('collections.noTagsYet'),
                    style: theme.textTheme.bodySmall,
                  )
                else
                  Wrap(
                    spacing: StudioSpacing.sm,
                    runSpacing: StudioSpacing.sm,
                    children: [
                      for (final cat in primaryTagField.categories)
                        InputChip(
                          label: Text(cat.name),
                          onDeleted: () {
                            final err = widget.controller
                                .deleteTagFromCollection(
                              collection.id,
                              primaryTagField.id,
                              cat.id,
                            );
                            if (err != null) {
                              widget.controller.showMessage(err, isError: true);
                            }
                          },
                        ),
                    ],
                  ),
                if (suggestions.isNotEmpty) ...[
                  const SizedBox(height: StudioSpacing.lg),
                  Text(
                    l10n.t('collections.tagSuggestions'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  Wrap(
                    spacing: StudioSpacing.sm,
                    runSpacing: StudioSpacing.xs,
                    children: [
                      for (final s in suggestions)
                        ActionChip(
                          avatar: const Icon(
                            Icons.add_rounded,
                            size: StudioIconSize.sm,
                          ),
                          label: Text(s),
                          onPressed: () =>
                              widget.controller.addTagToCollection(
                            collection.id,
                            primaryTagField.id,
                            s,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: StudioSpacing.lg),
        ],

        // Custom Fields Manager
        StudioSectionCard(
          title: l10n.t('collections.fieldsTitle'),
          subtitle: l10n.t('collections.fieldsSubtitle'),
          icon: Icons.view_list_outlined,
          titleTrailing: HelpButton(
            title: l10n.t('collections.fieldsTitle'),
            description: l10n.t('collections.fieldsHelpDesc'),
            controller: widget.controller,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (collection.fields.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: StudioSpacing.md),
                  child: Text(
                    l10n.t('collections.noFieldsYet'),
                    style: theme.textTheme.bodySmall,
                  ),
                )
              else
                for (final f in collection.fields)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(f.label),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: StudioSpacing.xs),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: StudioStatusBadge(
                          dense: true,
                          tone: StudioTone.neutral,
                          label: f.type == 'text'
                              ? (f.format == 'rich'
                                  ? l10n.t('collections.fieldTextRich')
                                  : l10n.t('collections.fieldTextPlain'))
                              : f.type == 'category'
                                  ? l10n.t('collections.tagsTitle')
                                  : f.type == 'gallery'
                                      ? l10n.t('collections.fieldGallery')
                                      : l10n.t('collections.fieldLink'),
                        ),
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: l10n.t('collections.deleteField'),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: theme.colorScheme.error,
                      ),
                      onPressed: () =>
                          widget.controller.removeFieldFromCollection(
                        collection.id,
                        f.id,
                      ),
                    ),
                  ),
              const Divider(height: StudioSpacing.xxl),
              Wrap(
                spacing: StudioSpacing.sm,
                runSpacing: StudioSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 220,
                    child: TextField(
                      controller: _fieldLabelCtrl,
                      decoration: InputDecoration(
                        labelText: l10n.t('collections.fieldLabel'),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: _newFieldType,
                      decoration: InputDecoration(
                        labelText: l10n.t('collections.fieldType'),
                        isDense: true,
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'text',
                          child: Text(l10n.t('collections.fieldTextPlain')),
                        ),
                        DropdownMenuItem(
                          value: 'link',
                          child: Text(l10n.t('collections.fieldLink')),
                        ),
                        DropdownMenuItem(
                          value: 'category',
                          child: Text(l10n.t('collections.tagsTitle')),
                        ),
                        DropdownMenuItem(
                          value: 'gallery',
                          child: Text(l10n.t('collections.fieldGallery')),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _newFieldType = v);
                      },
                    ),
                  ),
                  if (_newFieldType == 'text')
                    SizedBox(
                      width: 180,
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: _newFieldFormat,
                        decoration: InputDecoration(
                          labelText: l10n.t('collections.textFormatLabel'),
                          isDense: true,
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'plain',
                            child: Text(l10n.t('collections.textFormatPlain')),
                          ),
                          DropdownMenuItem(
                            value: 'rich',
                            child: Text(l10n.t('collections.textFormatRich')),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _newFieldFormat = v);
                        },
                      ),
                    ),
                  SizedBox(
                    height: 44,
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        final label = _fieldLabelCtrl.text.trim();
                        if (label.isEmpty) return;
                        widget.controller.addFieldToCollection(
                          collection.id,
                          CollectionFieldV2(
                            id: newUuid(),
                            type: _newFieldType,
                            label: label,
                            format:
                                _newFieldType == 'text' ? _newFieldFormat : null,
                          ),
                        );
                        _fieldLabelCtrl.clear();
                      },
                      icon: const Icon(
                        Icons.add_rounded,
                        size: StudioIconSize.md,
                      ),
                      label: Text(l10n.t('collections.addFieldButton')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
