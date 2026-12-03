import 'package:flutter/material.dart';
import 'design_tokens.dart';

export 'design_tokens.dart';

/// Material 3 visual design system for the Asan Studio admin application.
/// These tokens govern the admin interface only and do not alter customer Hugo themes.
class StudioTheme {
  static const brandBlue = Color(0xFF2458E8);
  static const brandBlueLight = Color(0xFF739BFF);
  static const brandViolet = Color(0xFF7543D7);
  static const brandVioletLight = Color(0xFFA78BFA);
  static const brandMagenta = Color(0xFFC846F7);
  static const brandCyan = Color(0xFF08CBE6);

  // Light palette tokens
  static const appBackground = Color(0xFFF6F8FC);
  static const cardSurface = Color(0xFFFFFFFF);
  static const mutedSurface = Color(0xFFF0F4FC);
  static const primaryTint = Color(0xFFEAF0FF);
  static const violetTint = Color(0xFFF2EBFF);
  static const divider = Color(0xFFE0E7F1);
  static const ink = Color(0xFF101936);
  static const mutedInk = Color(0xFF4B5675);

  // Dark palette tokens
  static const darkBackground = Color(0xFF0B1020);
  static const darkSurface = Color(0xFF131A2E);
  static const darkMutedSurface = Color(0xFF192238);
  static const darkHighestSurface = Color(0xFF212C47);
  static const darkPrimaryTint = Color(0xFF192B56);
  static const darkVioletTint = Color(0xFF291D4D);
  static const darkDivider = Color(0xFF273452);
  static const darkInk = Color(0xFFEEF2FF);
  static const darkMutedInk = Color(0xFFA5B1CE);

  const StudioTheme._();

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: brandBlue,
      brightness: Brightness.light,
    ).copyWith(
      primary: brandBlue,
      onPrimary: Colors.white,
      primaryContainer: primaryTint,
      onPrimaryContainer: const Color(0xFF14377C),
      secondary: brandViolet,
      onSecondary: Colors.white,
      secondaryContainer: violetTint,
      onSecondaryContainer: const Color(0xFF3B2076),
      tertiary: brandCyan,
      onTertiary: ink,
      surface: cardSurface,
      onSurface: ink,
      onSurfaceVariant: mutedInk,
      surfaceContainerLowest: cardSurface,
      surfaceContainerLow: mutedSurface,
      surfaceContainer: const Color(0xFFEAF0FA),
      surfaceContainerHigh: const Color(0xFFE4ECF8),
      surfaceContainerHighest: const Color(0xFFDCE5F4),
      outline: const Color(0xFFBAC6DC),
      outlineVariant: divider,
      error: const Color(0xFFDC2626),
      onError: Colors.white,
      errorContainer: const Color(0xFFFEF2F2),
      onErrorContainer: const Color(0xFF991B1B),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackground: appBackground,
      semanticColors: StudioSemanticColors.light,
      isDark: false,
    );
  }

  static ThemeData dark() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: brandBlue,
      brightness: Brightness.dark,
    ).copyWith(
      primary: brandBlueLight,
      onPrimary: const Color(0xFF0A1D4D),
      primaryContainer: darkPrimaryTint,
      onPrimaryContainer: const Color(0xFFD7E2FF),
      secondary: brandVioletLight,
      onSecondary: const Color(0xFF24114F),
      secondaryContainer: darkVioletTint,
      onSecondaryContainer: const Color(0xFFE6DCFF),
      tertiary: brandCyan,
      onTertiary: darkBackground,
      surface: darkSurface,
      onSurface: darkInk,
      onSurfaceVariant: darkMutedInk,
      surfaceContainerLowest: darkSurface,
      surfaceContainerLow: darkMutedSurface,
      surfaceContainer: const Color(0xFF1C263F),
      surfaceContainerHigh: darkHighestSurface,
      surfaceContainerHighest: const Color(0xFF283453),
      outline: const Color(0xFF3D4D73),
      outlineVariant: darkDivider,
      error: const Color(0xFFF87171),
      onError: const Color(0xFF450A0A),
      errorContainer: const Color(0xFF351317),
      onErrorContainer: const Color(0xFFFCA5A5),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackground: darkBackground,
      semanticColors: StudioSemanticColors.dark,
      isDark: true,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBackground,
    required StudioSemanticColors semanticColors,
    required bool isDark,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
    );

    final textTheme = _buildTextTheme(base.textTheme, colorScheme);
    final borderShape = RoundedRectangleBorder(
      borderRadius: StudioRadius.medium,
    );

    return base.copyWith(
      textTheme: textTheme,
      extensions: [semanticColors],
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        toolbarHeight: 64,
        backgroundColor: colorScheme.surfaceContainerLowest,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        titleTextStyle: textTheme.titleMedium,
        shape: Border(
          bottom: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: StudioRadius.large,
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: borderShape,
        iconColor: colorScheme.onSurfaceVariant,
        titleTextStyle: textTheme.titleSmall,
        subtitleTextStyle: textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? colorScheme.surfaceContainerLow
            : colorScheme.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: StudioSpacing.md,
          vertical: StudioSpacing.md,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
        ),
        helperStyle: textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        errorStyle: textTheme.bodySmall?.copyWith(
          color: colorScheme.error,
          fontWeight: FontWeight.w500,
        ),
        border: OutlineInputBorder(
          borderRadius: StudioRadius.medium,
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: StudioRadius.medium,
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: StudioRadius.medium,
          borderSide: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: StudioRadius.medium,
          borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: StudioRadius.medium,
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: StudioRadius.medium,
          borderSide: BorderSide(color: colorScheme.error, width: 1.8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(
            horizontal: StudioSpacing.lg,
            vertical: StudioSpacing.sm,
          ),
          shape: borderShape,
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(
            horizontal: StudioSpacing.lg,
            vertical: StudioSpacing.sm,
          ),
          shape: borderShape,
          side: BorderSide(color: colorScheme.outlineVariant),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(
            horizontal: StudioSpacing.md,
            vertical: StudioSpacing.sm,
          ),
          shape: borderShape,
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: StudioRadius.small),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: StudioRadius.medium),
          ),
          side: WidgetStatePropertyAll(
            BorderSide(color: colorScheme.outlineVariant),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: StudioRadius.small),
        side: BorderSide(color: colorScheme.outlineVariant),
        backgroundColor: colorScheme.surfaceContainerLow,
        selectedColor: colorScheme.primaryContainer,
        labelStyle: textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: StudioSpacing.sm,
          vertical: StudioSpacing.xxs,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: StudioRadius.large,
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: StudioRadius.medium,
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? colorScheme.surfaceContainerHighest : ink,
          borderRadius: StudioRadius.small,
        ),
        textStyle: textTheme.bodySmall?.copyWith(
          color: isDark ? darkInk : Colors.white,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? colorScheme.surfaceContainerHighest : ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? darkInk : Colors.white,
        ),
        shape: RoundedRectangleBorder(borderRadius: StudioRadius.medium),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colorScheme.surfaceContainerLowest,
        indicatorColor: colorScheme.primaryContainer,
        selectedIconTheme: IconThemeData(color: colorScheme.primary),
        unselectedIconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return colorScheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.surfaceContainerHigh;
        }),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: colorScheme.onSurfaceVariant,
        collapsedIconColor: colorScheme.onSurfaceVariant,
      ),
    );
  }

  static TextTheme _buildTextTheme(TextTheme base, ColorScheme colors) {
    return base.copyWith(
      headlineMedium: base.headlineMedium?.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.35,
        color: colors.onSurface,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: colors.onSurface,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: colors.onSurface,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        height: 1.45,
        color: colors.onSurface,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.45,
        color: colors.onSurface,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontSize: 15,
        height: 1.6,
        color: colors.onSurface,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: 13.5,
        height: 1.55,
        color: colors.onSurface,
      ),
      bodySmall: base.bodySmall?.copyWith(
        fontSize: 12,
        height: 1.5,
        color: colors.onSurfaceVariant,
      ),
      labelLarge: base.labelLarge?.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      labelSmall: base.labelSmall?.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.35,
      ),
    );
  }
}
