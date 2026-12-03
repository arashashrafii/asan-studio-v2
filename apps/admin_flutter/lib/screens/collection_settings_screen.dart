import 'package:flutter/material.dart';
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
    final data = widget.controller.content;
    final collection = widget.controller.findCollection(widget.collectionId);
    if (data == null || collection == null) {
      return const StudioEmptyState(
        icon: Icons.collections_bookmark_outlined,
        title: 'مجموعه مورد نظر پیدا نشد',
        description: 'ممکن است این مجموعه حذف شده باشد.',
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
          title: 'تنظیمات ${collection.name}',
          subtitle: '/${collection.routeBase}/  ·  ساختار، چیدمان و برچسب‌ها',
        ),
        StudioSectionCard(
          title: 'تنظیمات پایه و نمایش',
          icon: Icons.tune_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: ValueKey('col_name_${collection.id}'),
                initialValue: collection.name,
                decoration: const InputDecoration(labelText: 'نام مجموعه'),
                onChanged: (v) => widget.controller.updateCollection(
                  collection.copyWith(name: v),
                ),
              ),
              const SizedBox(height: StudioSpacing.md),
              TextFormField(
                key: ValueKey('col_slug_${collection.id}'),
                initialValue: collection.slug,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'نشانی فهرست (Slug)',
                  suffixIcon: HelpButton(
                    title: 'راهنمای نشانی فهرست',
                    description:
                        'نشانی فهرست باید فقط با حروف کوچک انگلیسی، عدد و خط تیره نوشته شود و آدرس پایه موارد این مجموعه را تعیین می‌کند.',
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
                      decoration:
                          const InputDecoration(labelText: 'چیدمان فهرست'),
                      items: [
                        const DropdownMenuItem(
                            value: 'grid', child: Text('شبکه‌ای')),
                        if (collection.kind == 'content')
                          const DropdownMenuItem(
                              value: 'list', child: Text('فهرستی')),
                        if (collection.kind == 'gallery')
                          const DropdownMenuItem(
                              value: 'masonry', child: Text('آجری')),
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
                      decoration: const InputDecoration(labelText: 'بارگذاری'),
                      items: const [
                        DropdownMenuItem(
                            value: 'show-more', child: Text('نمایش بیشتر')),
                        DropdownMenuItem(
                            value: 'pagination', child: Text('صفحه‌بندی')),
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
                      decoration:
                          const InputDecoration(labelText: 'تعداد در صفحه'),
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
                  decoration: const InputDecoration(
                    labelText: 'فیلد منبع برای خلاصه خودکار',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('بدون منبع خودکار'),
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
            title: 'مدیریت برچسب‌ها',
            subtitle: 'برای برچسب‌گذاری و فیلتر موارد این مجموعه استفاده می‌شود.',
            icon: Icons.sell_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final input = TextField(
                      controller: _tagInputCtrl,
                      decoration: const InputDecoration(
                        labelText: 'نام برچسب جدید',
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
                        label: const Text('افزودن برچسب'),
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
                    'هنوز برچسبی تعریف نشده است.',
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
                    'پیشنهاد از سایر مجموعه‌ها:',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  Wrap(
                    spacing: StudioSpacing.sm,
                    runSpacing: StudioSpacing.xs,
                    children: [
                      for (final s in suggestions)
                        ActionChip(
                          avatar: const Icon(Icons.add_rounded,
                              size: StudioIconSize.sm),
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
          title: 'فیلدهای ساختار مجموعه',
          subtitle: 'فیلدهایی که برای هر مورد در این مجموعه تکمیل می‌شوند.',
          icon: Icons.view_list_outlined,
          titleTrailing: const HelpButton(
            title: 'راهنمای فیلدهای ساختار',
            description:
                'فیلدهای متنی (ساده یا پیشرفته)، پیوند، برچسب و گالری ساختار فرم ویرایش هر مورد در این مجموعه را می‌سازند.',
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (collection.fields.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: StudioSpacing.md),
                  child: Text(
                    'هنوز فیلد اضافه‌ای تعریف نشده است.',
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
                                  ? 'متن پیشرفته'
                                  : 'متن ساده')
                              : f.type == 'category'
                                  ? 'برچسب'
                                  : f.type == 'gallery'
                                      ? 'گالری تصویر'
                                      : 'پیوند (Link)',
                        ),
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: 'حذف فیلد',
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
                      decoration: const InputDecoration(
                        labelText: 'عنوان فیلد جدید',
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: _newFieldType,
                      decoration: const InputDecoration(
                        labelText: 'نوع فیلد',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 'text', child: Text('متن')),
                        DropdownMenuItem(value: 'link', child: Text('پیوند')),
                        DropdownMenuItem(
                            value: 'category', child: Text('برچسب')),
                        DropdownMenuItem(
                            value: 'gallery', child: Text('گالری')),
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
                        decoration: const InputDecoration(
                          labelText: 'قالب متن',
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 'plain', child: Text('ساده')),
                          DropdownMenuItem(
                              value: 'rich', child: Text('پیشرفته')),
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
                      label: const Text('افزودن فیلد'),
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
