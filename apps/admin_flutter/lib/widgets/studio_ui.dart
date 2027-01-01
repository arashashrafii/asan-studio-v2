import 'package:flutter/material.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';

/// Semantic tone used across badges, alert banners, and status rows.
enum StudioTone {
  neutral,
  primary,
  secondary,
  info,
  success,
  warning,
  danger,
}

class _ToneColors {
  final Color background;
  final Color foreground;
  final Color border;

  const _ToneColors({
    required this.background,
    required this.foreground,
    required this.border,
  });
}

_ToneColors _resolveTone(BuildContext context, StudioTone tone) {
  final colors = Theme.of(context).colorScheme;
  final semantic = context.semanticColors;

  return switch (tone) {
    StudioTone.neutral => _ToneColors(
        background: semantic.subtleSurface,
        foreground: colors.onSurfaceVariant,
        border: colors.outlineVariant,
      ),
    StudioTone.primary => _ToneColors(
        background: colors.primaryContainer,
        foreground: colors.onPrimaryContainer,
        border: colors.primary.withValues(alpha: 0.35),
      ),
    StudioTone.secondary => _ToneColors(
        background: colors.secondaryContainer,
        foreground: colors.onSecondaryContainer,
        border: colors.secondary.withValues(alpha: 0.35),
      ),
    StudioTone.info => _ToneColors(
        background: semantic.infoContainer,
        foreground: semantic.onInfoContainer,
        border: semantic.infoBorder,
      ),
    StudioTone.success => _ToneColors(
        background: semantic.successContainer,
        foreground: semantic.onSuccessContainer,
        border: semantic.successBorder,
      ),
    StudioTone.warning => _ToneColors(
        background: semantic.warningContainer,
        foreground: semantic.onWarningContainer,
        border: semantic.warningBorder,
      ),
    StudioTone.danger => _ToneColors(
        background: semantic.dangerContainer,
        foreground: semantic.onDangerContainer,
        border: semantic.dangerBorder,
      ),
  };
}

/// Compact semantic status badge (non-pill rectangular badge per Material 3 design tokens).
class StudioStatusBadge extends StatelessWidget {
  final String label;
  final StudioTone tone;
  final IconData? icon;
  final bool dense;

  const StudioStatusBadge({
    super.key,
    required this.label,
    this.tone = StudioTone.neutral,
    this.icon,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = _resolveTone(context, tone);
    final textStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
          color: palette.foreground,
          fontWeight: FontWeight.w700,
          fontSize: dense ? 11 : 12,
        );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? StudioSpacing.sm : StudioSpacing.md - 2,
        vertical: dense ? StudioSpacing.xxs + 1 : StudioSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: StudioRadius.small,
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: dense ? StudioIconSize.xs : StudioIconSize.sm,
              color: palette.foreground,
            ),
            const SizedBox(width: StudioSpacing.xs),
          ],
          Flexible(
            child: Text(
              label,
              style: textStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Consistent screen header with title, optional subtitle/help, and wrapping action slots.
class StudioPageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? titleTrailing;
  final List<Widget> actions;

  const StudioPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.titleTrailing,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: StudioSpacing.lg),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: StudioSpacing.md,
        runSpacing: StudioSpacing.md,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                    if (titleTrailing != null) ...[
                      const SizedBox(width: StudioSpacing.xs),
                      titleTrailing!,
                    ],
                  ],
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: StudioSpacing.xs),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          if (actions.isNotEmpty)
            Wrap(
              spacing: StudioSpacing.sm,
              runSpacing: StudioSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: actions,
            ),
        ],
      ),
    );
  }
}

/// Standardized card container with optional header bar, icon, help/trailing widget, and body.
class StudioSectionCard extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final IconData? icon;
  final Widget? titleTrailing;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const StudioSectionCard({
    super.key,
    this.title,
    this.subtitle,
    this.icon,
    this.titleTrailing,
    this.trailing,
    required this.child,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasHeader =
        title != null || titleTrailing != null || trailing != null || icon != null;

    final hasSubtitle = subtitle != null && subtitle!.isNotEmpty;

    return Card(
      child: Padding(
        padding: padding ?? StudioSpacing.cardInsets,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasHeader) ...[
              Row(
                crossAxisAlignment: hasSubtitle
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: StudioRadius.small,
                      ),
                      child: Icon(
                        icon,
                        size: StudioIconSize.md,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: StudioSpacing.md),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (title != null || titleTrailing != null)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (title != null)
                                Flexible(
                                  child: Text(
                                    title!,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                              if (titleTrailing != null) ...[
                                const SizedBox(width: StudioSpacing.xs),
                                titleTrailing!,
                              ],
                            ],
                          ),
                        if (hasSubtitle) ...[
                          const SizedBox(height: StudioSpacing.xxs),
                          Text(subtitle!, style: theme.textTheme.bodySmall),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: StudioSpacing.sm),
                    trailing!,
                  ],
                ],
              ),
              const SizedBox(height: StudioSpacing.lg),
              const Divider(height: 1),
              const SizedBox(height: StudioSpacing.lg),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Semantic alert banner supporting info, success, warning, danger, and loading states.
class StudioAlertBanner extends StatelessWidget {
  final StudioTone tone;
  final String? title;
  final String message;
  final IconData? icon;
  final bool loading;
  final bool announce;
  final List<Widget> actions;
  final VoidCallback? onDismiss;

  const StudioAlertBanner({
    super.key,
    required this.tone,
    this.title,
    required this.message,
    this.icon,
    this.loading = false,
    this.announce = false,
    this.actions = const [],
    this.onDismiss,
  });

  IconData _defaultIcon() {
    return switch (tone) {
      StudioTone.success => Icons.check_circle_outline_rounded,
      StudioTone.warning => Icons.warning_amber_rounded,
      StudioTone.danger => Icons.error_outline_rounded,
      StudioTone.info || StudioTone.primary => Icons.info_outline_rounded,
      StudioTone.secondary || StudioTone.neutral => Icons.notifications_none_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = _resolveTone(context, tone);
    final messageText = Text(
      message,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: palette.foreground,
      ),
    );

    return Container(
      padding: const EdgeInsets.all(StudioSpacing.md + 2),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: StudioRadius.medium,
        border: Border.all(color: palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: StudioSpacing.xxs),
            child: loading
                ? SizedBox(
                    width: StudioIconSize.md,
                    height: StudioIconSize.md,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: palette.foreground,
                    ),
                  )
                : Icon(
                    icon ?? _defaultIcon(),
                    size: StudioIconSize.lg - 2,
                    color: palette.foreground,
                  ),
          ),
          const SizedBox(width: StudioSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null && title!.isNotEmpty) ...[
                  Text(
                    title!,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: palette.foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: StudioSpacing.xxs),
                ],
                if (announce)
                  Semantics(
                    container: true,
                    liveRegion: true,
                    label: message,
                    child: ExcludeSemantics(child: messageText),
                  )
                else
                  messageText,
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: StudioSpacing.sm),
                  Wrap(
                    spacing: StudioSpacing.sm,
                    runSpacing: StudioSpacing.xs,
                    children: actions,
                  ),
                ],
              ],
            ),
          ),
          if (onDismiss != null)
            IconButton(
              tooltip: context.l10n.t('app.close'),
              visualDensity: VisualDensity.compact,
              onPressed: onDismiss,
              icon: Icon(
                Icons.close_rounded,
                size: StudioIconSize.md,
                color: palette.foreground,
              ),
            ),
        ],
      ),
    );
  }
}

/// Standardized empty state widget.
class StudioEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? description;
  final Widget? action;

  const StudioEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: StudioSpacing.xxl,
          vertical: StudioSpacing.xxxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(StudioSpacing.lg),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: StudioRadius.large,
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Icon(
                icon,
                size: StudioIconSize.xl,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: StudioSpacing.lg),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (description != null && description!.isNotEmpty) ...[
              const SizedBox(height: StudioSpacing.xs),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(
                  description!,
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: StudioSpacing.lg),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Standardized loading indicator state.
class StudioLoadingState extends StatelessWidget {
  final String? label;

  const StudioLoadingState({super.key, this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(StudioSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            if (label != null && label!.isNotEmpty) ...[
              const SizedBox(height: StudioSpacing.md),
              Text(label!, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

/// Standardized error state card with optional retry action.
class StudioErrorState extends StatelessWidget {
  final String? title;
  final String message;
  final VoidCallback? onRetry;
  final String? retryLabel;

  const StudioErrorState({
    super.key,
    this.title,
    required this.message,
    this.onRetry,
    this.retryLabel,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return StudioAlertBanner(
      tone: StudioTone.danger,
      title: title ?? l10n.t('app.retry'),
      message: message,
      actions: [
        if (onRetry != null)
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: StudioIconSize.md),
            label: Text(retryLabel ?? l10n.t('app.retry')),
          ),
      ],
    );
  }
}

/// Responsive grid wrapping children evenly across columns without overflow.
class StudioResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  final double minColumnWidth;
  final int maxColumns;
  final double spacing;

  const StudioResponsiveGrid({
    super.key,
    required this.children,
    this.minColumnWidth = 220,
    this.maxColumns = 4,
    this.spacing = StudioSpacing.md,
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final rawCols = ((constraints.maxWidth + spacing) / (minColumnWidth + spacing))
            .floor()
            .clamp(1, maxColumns);
        final cols = rawCols < 1 ? 1 : rawCols;
        final itemWidth =
            (constraints.maxWidth - spacing * (cols - 1)) / cols;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}

/// Unified KPI / overview metric card.
class StudioMetricCard extends StatelessWidget {
  final IconData? icon;
  final String label;
  final String value;
  final String? subtitle;
  final VoidCallback? onTap;

  const StudioMetricCard({
    super.key,
    this.icon,
    required this.label,
    required this.value,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(
      padding: const EdgeInsets.all(StudioSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  padding: const EdgeInsets.all(StudioSpacing.sm),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: StudioRadius.small,
                  ),
                  child: Icon(
                    icon,
                    size: StudioIconSize.md,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: StudioSpacing.sm),
              ],
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.chevron_right_rounded,
                  size: StudioIconSize.md,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
            ],
          ),
          const SizedBox(height: StudioSpacing.md),
          Text(value, style: theme.textTheme.headlineMedium),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: StudioSpacing.xs),
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) {
      return Card(child: content);
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: StudioRadius.large,
        child: content,
      ),
    );
  }
}

/// Key-value or readiness checklist row using semantic color tokens.
class StudioStatusRow extends StatelessWidget {
  final bool ready;
  final String label;
  final String statusText;

  const StudioStatusRow({
    super.key,
    required this.ready,
    required this.label,
    required this.statusText,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    return Row(
      children: [
        Icon(
          ready ? Icons.check_circle_rounded : Icons.schedule_rounded,
          size: StudioIconSize.md,
          color:
              ready ? semantic.successAccent : theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: StudioSpacing.sm),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: theme.textTheme.bodySmall,
              children: [
                TextSpan(text: '$label: '),
                TextSpan(
                  text: statusText,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: ready
                        ? semantic.onSuccessContainer
                        : theme.colorScheme.onSurface,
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

/// Visual tone / emphasis of an operational button inside the bottom toolbar.
enum StudioActionVariant { primary, tonal, outlined, text, danger }

/// Descriptor for a single operational action shown in the dashboard bottom toolbar.
class StudioBottomAction {
  final String label;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final StudioActionVariant variant;
  final bool loading;

  const StudioBottomAction({
    required this.label,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.variant = StudioActionVariant.outlined,
    this.loading = false,
  });
}

/// Renders an icon+label button on desktop/tablet and an icon-only button with tooltip on mobile.
class StudioAdaptiveActionButton extends StatelessWidget {
  final StudioBottomAction action;
  final bool compact;

  const StudioAdaptiveActionButton({
    super.key,
    required this.action,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final Widget iconWidget = action.loading
        ? const SizedBox(
            width: StudioIconSize.md,
            height: StudioIconSize.md,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(action.icon, size: StudioIconSize.md);

    if (compact) {
      final compactShape = RoundedRectangleBorder(
        borderRadius: StudioRadius.medium,
      );
      final compactBaseStyle = IconButton.styleFrom(
        minimumSize: const Size(42, 42),
        fixedSize: const Size(42, 42),
        padding: const EdgeInsets.all(StudioSpacing.sm),
        shape: compactShape,
      );
      return switch (action.variant) {
        StudioActionVariant.primary => IconButton.filled(
            tooltip: action.tooltip,
            style: compactBaseStyle.copyWith(
              side: WidgetStatePropertyAll(
                BorderSide(color: colors.primary),
              ),
            ),
            onPressed: action.onPressed,
            icon: iconWidget,
          ),
        StudioActionVariant.tonal => IconButton.filledTonal(
            tooltip: action.tooltip,
            style: compactBaseStyle.copyWith(
              side: WidgetStatePropertyAll(
                BorderSide(color: colors.outlineVariant),
              ),
            ),
            onPressed: action.onPressed,
            icon: iconWidget,
          ),
        StudioActionVariant.danger => IconButton.outlined(
            tooltip: action.tooltip,
            style: compactBaseStyle.copyWith(
              foregroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.disabled)) {
                  return colors.onSurface.withValues(alpha: 0.38);
                }
                return colors.error;
              }),
              side: WidgetStatePropertyAll(
                BorderSide(color: colors.error.withValues(alpha: 0.45)),
              ),
            ),
            onPressed: action.onPressed,
            icon: iconWidget,
          ),
        StudioActionVariant.outlined || StudioActionVariant.text =>
          IconButton.outlined(
            tooltip: action.tooltip,
            style: compactBaseStyle.copyWith(
              side: WidgetStatePropertyAll(
                BorderSide(color: colors.outlineVariant),
              ),
            ),
            onPressed: action.onPressed,
            icon: iconWidget,
          ),
      };
    }

    final frameShape = RoundedRectangleBorder(borderRadius: StudioRadius.medium);
    final Widget button = switch (action.variant) {
      StudioActionVariant.primary => FilledButton.icon(
          onPressed: action.onPressed,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 42),
            fixedSize: const Size.fromHeight(42),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: frameShape.copyWith(
              side: BorderSide(color: colors.primary),
            ),
          ),
          icon: iconWidget,
          label: Text(action.label),
        ),
      StudioActionVariant.tonal => FilledButton.tonalIcon(
          onPressed: action.onPressed,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 42),
            fixedSize: const Size.fromHeight(42),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: frameShape.copyWith(
              side: BorderSide(color: colors.outlineVariant),
            ),
          ),
          icon: iconWidget,
          label: Text(action.label),
        ),
      StudioActionVariant.danger => OutlinedButton.icon(
          onPressed: action.onPressed,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 42),
            fixedSize: const Size.fromHeight(42),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            foregroundColor: colors.error,
            shape: frameShape,
            side: BorderSide(color: colors.error.withValues(alpha: 0.45)),
          ),
          icon: iconWidget,
          label: Text(action.label),
        ),
      StudioActionVariant.outlined || StudioActionVariant.text =>
        OutlinedButton.icon(
          onPressed: action.onPressed,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 42),
            fixedSize: const Size.fromHeight(42),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: frameShape,
            side: BorderSide(color: colors.outlineVariant),
          ),
          icon: iconWidget,
          label: Text(action.label),
        ),
    };

    return Tooltip(
      message: action.tooltip,
      child: button,
    );
  }
}

/// Consistent docked bottom action bar that shows leading status/actions and trailing operational buttons.
class StudioBottomBarContainer extends StatelessWidget {
  final Widget? leading;
  final List<StudioBottomAction> actions;

  const StudioBottomBarContainer({
    super.key,
    this.leading,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty && leading == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final isMobile = StudioBreakpoints.isMobile(width);

    final actionsWrap = Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: isMobile ? StudioSpacing.xs + 2 : StudioSpacing.sm,
      runSpacing: StudioSpacing.xs,
      children: [
        for (final action in actions)
          StudioAdaptiveActionButton(
            action: action,
            compact: isMobile,
          ),
      ],
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? StudioSpacing.md : StudioSpacing.xxl,
        vertical: isMobile ? StudioSpacing.sm : StudioSpacing.md,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: StudioBreakpoints.contentMaxWidth,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (leading != null) ...[
                Expanded(child: leading!),
                const SizedBox(width: StudioSpacing.sm),
                Flexible(flex: 0, child: actionsWrap),
              ] else
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: actionsWrap,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
