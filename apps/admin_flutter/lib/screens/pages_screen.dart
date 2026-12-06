import 'package:flutter/material.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/help_dialog.dart';
import '../widgets/studio_ui.dart';
import '../widgets/paged_local_list.dart';

class PagesScreen extends StatelessWidget {
  final StudioController controller;

  const PagesScreen({super.key, required this.controller});

  static Future<void> showCreatePageDialog(
    BuildContext context,
    StudioController controller,
  ) async {
    var title = '';
    var slug = '';
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final canCreate = title.trim().isNotEmpty;
          return AlertDialog(
            title: const Text('ساخت صفحه جدید'),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    autofocus: true,
                    onChanged: (value) => setDialogState(() => title = value),
                    decoration: const InputDecoration(labelText: 'عنوان صفحه'),
                  ),
                  const SizedBox(height: StudioSpacing.md),
                  TextField(
                    textDirection: TextDirection.ltr,
                    onChanged: (value) => slug = value,
                    decoration: const InputDecoration(
                      labelText: 'نشانی کوتاه (اختیاری، انگلیسی)',
                      hintText: 'about-us',
                      suffixIcon: HelpButton(
                        title: 'راهنمای نشانی (Slug)',
                        description:
                            'نشانی کوتاه فقط با حروف کوچک انگلیسی، عدد و خط تیره نوشته می‌شود و آدرس صفحه در سایت را می‌سازد (مثلاً about-us).',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton.icon(
                onPressed: () => Navigator.of(ctx).pop(false),
                icon: const Icon(Icons.close_rounded, size: StudioIconSize.md),
                label: const Text('انصراف'),
              ),
              FilledButton.icon(
                onPressed: canCreate ? () => Navigator.of(ctx).pop(true) : null,
                icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
                label: const Text('افزودن'),
              ),
            ],
          );
        },
      ),
    );
    if (created == true && title.trim().isNotEmpty) {
      final page = controller.createPage(title: title, slug: slug);
      controller.goTo('page:${page.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioPageHeader(
          title: 'صفحه‌ها',
          subtitle: '${data.pages.length} صفحه ثبت‌شده در ساختار سایت',
        ),
        if (data.pages.isEmpty)
          StudioEmptyState(
            icon: Icons.article_outlined,
            title: 'هنوز صفحه‌ای ساخته نشده است',
            description:
                'اولین صفحه سایت خود (مثل درباره ما یا تماس) را بسازید و با بلوک‌های محتوا بچینید.',
            action: FilledButton.icon(
              onPressed: () => showCreatePageDialog(context, controller),
              icon: const Icon(Icons.add_rounded, size: StudioIconSize.md),
              label: const Text('افزودن'),
            ),
          )
        else
          PagedLocalList(items: data.pages, itemBuilder: (context, page) => Column(children: [
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: StudioSpacing.lg,
                  vertical: StudioSpacing.sm,
                ),
                leading: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: StudioRadius.small,
                  ),
                  child: Icon(
                    Icons.article_outlined,
                    size: StudioIconSize.lg - 2,
                    color: theme.colorScheme.primary,
                  ),
                ),
                title: Text(page.title),
                subtitle: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '/${page.slug}/  ·  ${page.blocks.length} بلوک',
                    ),
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StudioStatusBadge(
                      label: page.published ? 'منتشرشده' : 'پیش‌نویس',
                      tone: page.published
                          ? StudioTone.success
                          : StudioTone.neutral,
                      dense: true,
                    ),
                    const SizedBox(width: StudioSpacing.xs),
                    IconButton(
                      tooltip: 'ویرایش',
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: StudioIconSize.md,
                      ),
                      onPressed: () => controller.goTo('page:${page.id}'),
                    ),
                    IconButton(
                      tooltip: 'حذف',
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: StudioIconSize.md,
                        color: theme.colorScheme.error,
                      ),
                      onPressed: () async {
                        final confirmed = await showConfirmDialog(
                          context,
                          title: 'حذف صفحه',
                          message:
                              'آیا از حذف صفحهٔ «${page.title}» مطمئن هستید؟',
                          confirmLabel: 'حذف',
                          destructive: true,
                        );
                        if (confirmed) {
                          controller.deletePage(page.id);
                        }
                      },
                    ),
                  ],
                ),
                onTap: () => controller.goTo('page:${page.id}'),
              ),
            ),
            const SizedBox(height: StudioSpacing.sm),
          ])),
      ],
    );
  }
}
