import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../services/analytics_search.dart';
import '../services/offline_store.dart';
import '../state/studio_controller.dart';
import '../widgets/ai_workflow_dialogs.dart';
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

  static const _englishWeekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  String _weekdayLabel(DateTime date, StudioLocalizations l10n) {
    if (l10n.isRtl) {
      final idx = (date.weekday + 1) % 7;
      return _persianWeekdays[idx];
    }
    return _englishWeekdays[(date.weekday - 1) % 7];
  }

  List<_DayActivity> _build7DaySeries(
    List<ActivityEvent> events,
    StudioLocalizations l10n,
  ) {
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
      result.add(_DayActivity(_weekdayLabel(day, l10n), count));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final data = controller.content;
    if (data == null) return const SizedBox.shrink();

    final l10n = context.l10n;
    final theme = Theme.of(context);
    final analytics = computeAnalyticsV2(data);
    final stats = controller.mediaStats;
    final daySeries = _build7DaySeries(controller.activities, l10n);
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
                        l10n.tf('overview.welcomeTitle', {'name': data.site.name}),
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: StudioSpacing.xs),
                      Text(
                        l10n.t('overview.subtitle'),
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
                    FilledButton.tonalIcon(
                      key: const ValueKey('overview_ai_page_btn'),
                      onPressed: controller.busy
                          ? null
                          : () async {
                              final created = await showAiPageDialog(
                                context,
                                controller,
                              );
                              if (created != null) {
                                controller.goTo('page:${created.id}');
                              }
                            },
                      icon: const Icon(
                        Icons.auto_awesome_rounded,
                        size: StudioIconSize.md,
                      ),
                      label: Text(l10n.t('overview.actionAiPage')),
                    ),
                    FilledButton.tonalIcon(
                      key: const ValueKey('overview_ai_theme_btn'),
                      onPressed: controller.busy
                          ? null
                          : () => showAiThemeGeneratorDialog(
                              context,
                              controller,
                              applyImmediately: true,
                            ),
                      icon: const Icon(
                        Icons.palette_outlined,
                        size: StudioIconSize.md,
                      ),
                      label: Text(l10n.t('overview.actionAiTheme')),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => controller.goTo('preview'),
                      icon: const Icon(
                        Icons.visibility_outlined,
                        size: StudioIconSize.md,
                      ),
                      label: Text(l10n.t('overview.actionPreview')),
                    ),
                    FilledButton.icon(
                      onPressed: () => controller.goTo('publish'),
                      icon: const Icon(
                        Icons.rocket_launch_outlined,
                        size: StudioIconSize.md,
                      ),
                      label: Text(l10n.t('overview.actionPublish')),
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
              label: l10n.t('overview.kpiPages'),
              value: '${analytics.pageCount}',
              subtitle: l10n.t('overview.pagesCardSubtitle'),
              onTap: () => controller.goTo('pages'),
            ),
            StudioMetricCard(
              icon: Icons.folder_copy_outlined,
              label: l10n.t('overview.kpiCollections'),
              value: '${data.collections.length}',
              subtitle: l10n.tf('overview.collectionsCardSubtitle', {
                'count': '${analytics.projectCount}',
              }),
              onTap: () => controller.goTo('collections'),
            ),
            StudioMetricCard(
              icon: Icons.perm_media_outlined,
              label: l10n.t('overview.kpiMedia'),
              value: '${stats.hostedMediaCount}',
              subtitle: l10n.tf('overview.mediaCardSubtitle', {
                'mb': (stats.totalMediaBytes / (1024 * 1024)).toStringAsFixed(1),
              }),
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
              label: l10n.t('overview.kpiWords'),
              value: '${analytics.totalWordCount}',
            ),
            StudioMetricCard(
              label: l10n.t('overview.kpiPublished'),
              value: '${analytics.publishedCount}',
            ),
            StudioMetricCard(
              label: l10n.t('overview.kpiDrafts'),
              value: '${analytics.draftCount}',
            ),
            StudioMetricCard(
              label: l10n.t('overview.kpiAvgWords'),
              value: '${analytics.averageProjectWords}',
            ),
          ],
        ),
        const SizedBox(height: StudioSpacing.lg),

        StudioSectionCard(
          title: l10n.t('overview.activityChartTitle'),
          icon: Icons.bar_chart_rounded,
          trailing: StudioStatusBadge(
            label: l10n.tf('overview.eventsBadge', {
              'count': '${controller.activities.length}',
            }),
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
