import 'package:flutter/material.dart';
import '../core/theme/studio_theme.dart';
import '../services/analytics_search.dart';
import '../services/offline_store.dart';
import '../state/studio_controller.dart';
import '../widgets/studio_ui.dart';

class OverviewScreen extends StatelessWidget {
  final StudioController controller;

  const OverviewScreen({super.key, required this.controller});

  static const _persianWeekdays = [
    'شنبه',
    'یکشنبه',
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنج‌شنبه',
    'جمعه',
  ];

  String _persianWeekdayLabel(DateTime date) {
    final idx = (date.weekday + 1) % 7;
    return _persianWeekdays[idx];
  }

  List<_DayActivity> _build7DaySeries(List<ActivityEvent> events) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final result = <_DayActivity>[];
    for (var offset = 6; offset >= 0; offset--) {
      final day = today.subtract(Duration(days: offset));
      final nextDay = day.add(const Duration(days: 1));
      final count = events.where((e) {
        final dt = DateTime.fromMillisecondsSinceEpoch(e.at);
        return !dt.isBefore(day) && dt.isBefore(nextDay);
      }).length;
      result.add(_DayActivity(_persianWeekdayLabel(day), count));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final analytics = computeAnalyticsV2(data);
    final stats = controller.mediaStats;
    final daySeries = _build7DaySeries(controller.activities);
    final maxDayCount = daySeries.fold<int>(
      1,
      (prev, el) => el.count > prev ? el.count : prev,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: StudioSpacing.cardInsets,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: StudioSpacing.lg,
              runSpacing: StudioSpacing.lg,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'خوش آمدید به Asan Studio (${data.site.name})',
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: StudioSpacing.xs),
                      Text(
                        'محتوای سایت شما مستقیماً به وب‌سایت استاتیک و خروجی ZIP تبدیل می‌شود و بدون نیاز به سرور یا اینترنت قابل ویرایش، پیش‌نمایش و ساخت است.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: StudioSpacing.sm,
                  runSpacing: StudioSpacing.sm,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => controller.goTo('preview'),
                      icon: const Icon(Icons.visibility_outlined,
                          size: StudioIconSize.md),
                      label: const Text('پیش‌نمایش سایت'),
                    ),
                    FilledButton.icon(
                      onPressed: () => controller.goTo('publish'),
                      icon: const Icon(Icons.rocket_launch_outlined,
                          size: StudioIconSize.md),
                      label: const Text('ساخت و انتشار'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: StudioSpacing.lg),

        StudioResponsiveGrid(
          minColumnWidth: 220,
          maxColumns: 3,
          children: [
            StudioMetricCard(
              icon: Icons.article_outlined,
              label: 'صفحه‌ها',
              value: '${analytics.pageCount}',
              subtitle: 'صفحه قابل تنظیم با بلوک‌ها',
              onTap: () => controller.goTo('pages'),
            ),
            StudioMetricCard(
              icon: Icons.folder_copy_outlined,
              label: 'مجموعه‌ها',
              value: '${data.collections.length}',
              subtitle: '${analytics.projectCount} مورد ثبت‌شده',
              onTap: () => controller.goTo('collections'),
            ),
            StudioMetricCard(
              icon: Icons.perm_media_outlined,
              label: 'تصاویر و رسانه',
              value: '${stats.hostedMediaCount}',
              subtitle:
                  '${(stats.totalMediaBytes / (1024 * 1024)).toStringAsFixed(1)} مگابایت ذخیره',
              onTap: () => controller.goTo('settings'),
            ),
          ],
        ),
        const SizedBox(height: StudioSpacing.lg),

        StudioResponsiveGrid(
          minColumnWidth: 180,
          maxColumns: 4,
          children: [
            StudioMetricCard(
              label: 'کل کلمات محتوا',
              value: '${analytics.totalWordCount}',
            ),
            StudioMetricCard(
              label: 'موارد منتشرشده',
              value: '${analytics.publishedCount}',
            ),
            StudioMetricCard(
              label: 'پیش‌نویس‌ها',
              value: '${analytics.draftCount}',
            ),
            StudioMetricCard(
              label: 'میانگین کلمات هر مورد',
              value: '${analytics.averageProjectWords}',
            ),
          ],
        ),
        const SizedBox(height: StudioSpacing.lg),

        StudioSectionCard(
          title: 'فعالیت ۷ روز گذشته',
          icon: Icons.bar_chart_rounded,
          trailing: StudioStatusBadge(
            label: '${controller.activities.length} رویداد',
            tone: StudioTone.neutral,
            dense: true,
          ),
          child: SizedBox(
            height: 148,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final day in daySeries)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: StudioSpacing.xs,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '${day.count}',
                            style: theme.textTheme.labelSmall,
                          ),
                          const SizedBox(height: StudioSpacing.xs),
                          Flexible(
                            child: FractionallySizedBox(
                              heightFactor: day.count == 0
                                  ? 0.08
                                  : (day.count / maxDayCount).clamp(0.14, 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: day.count == 0
                                      ? theme.colorScheme.surfaceContainerHigh
                                      : theme.colorScheme.primary,
                                  borderRadius: StudioRadius.small,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: StudioSpacing.sm),
                          Text(
                            day.label,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DayActivity {
  final String label;
  final int count;
  const _DayActivity(this.label, this.count);
}
