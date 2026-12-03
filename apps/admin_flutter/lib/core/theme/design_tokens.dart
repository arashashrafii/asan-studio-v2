import 'package:flutter/material.dart';

/// Centralized spacing scale (4px baseline grid).
class StudioSpacing {
  const StudioSpacing._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  static double pagePadding(double width) {
    if (width < StudioBreakpoints.mobile) return md;
    if (width < StudioBreakpoints.tablet) return lg;
    return xxl;
  }

  static const EdgeInsets cardInsets = EdgeInsets.all(xl);
  static const EdgeInsets compactCardInsets = EdgeInsets.all(lg);
}

/// Centralized border radius tokens.
class StudioRadius {
  const StudioRadius._();

  static const double xs = 6;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;

  static final BorderRadius small = BorderRadius.circular(sm);
  static final BorderRadius medium = BorderRadius.circular(md);
  static final BorderRadius large = BorderRadius.circular(lg);
  static final BorderRadius extraLarge = BorderRadius.circular(xl);
}

/// Standardized icon sizing tokens.
class StudioIconSize {
  const StudioIconSize._();

  static const double xs = 14;
  static const double sm = 16;
  static const double md = 18;
  static const double lg = 22;
  static const double xl = 28;
  static const double hero = 40;
}

/// Responsive layout breakpoints.
class StudioBreakpoints {
  const StudioBreakpoints._();

  static const double mobile = 600;
  static const double tablet = 960;
  static const double contentMaxWidth = 1040;
  static const double formMaxWidth = 720;

  static bool isMobile(double width) => width < mobile;
  static bool isTablet(double width) => width >= mobile && width < tablet;
  static bool isDesktop(double width) => width >= tablet;
}

/// Purposeful motion durations.
class StudioDurations {
  const StudioDurations._();

  static const Duration fast = Duration(milliseconds: 140);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 320);
}

/// Semantic feedback and surface tokens for both Light and Dark modes.
@immutable
class StudioSemanticColors extends ThemeExtension<StudioSemanticColors> {
  final Color successContainer;
  final Color onSuccessContainer;
  final Color successBorder;
  final Color successAccent;

  final Color warningContainer;
  final Color onWarningContainer;
  final Color warningBorder;
  final Color warningAccent;

  final Color infoContainer;
  final Color onInfoContainer;
  final Color infoBorder;
  final Color infoAccent;

  final Color dangerContainer;
  final Color onDangerContainer;
  final Color dangerBorder;
  final Color dangerAccent;

  final Color subtleSurface;
  final Color elevatedSurface;
  final Color borderSubtle;

  const StudioSemanticColors({
    required this.successContainer,
    required this.onSuccessContainer,
    required this.successBorder,
    required this.successAccent,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.warningBorder,
    required this.warningAccent,
    required this.infoContainer,
    required this.onInfoContainer,
    required this.infoBorder,
    required this.infoAccent,
    required this.dangerContainer,
    required this.onDangerContainer,
    required this.dangerBorder,
    required this.dangerAccent,
    required this.subtleSurface,
    required this.elevatedSurface,
    required this.borderSubtle,
  });

  static const StudioSemanticColors light = StudioSemanticColors(
    successContainer: Color(0xFFECFDF3),
    onSuccessContainer: Color(0xFF0F5C2E),
    successBorder: Color(0xFFA7F3D0),
    successAccent: Color(0xFF15803D),
    warningContainer: Color(0xFFFFFBEB),
    onWarningContainer: Color(0xFF854D0E),
    warningBorder: Color(0xFFFDE68A),
    warningAccent: Color(0xFFD97706),
    infoContainer: Color(0xFFEFF6FF),
    onInfoContainer: Color(0xFF1E40AF),
    infoBorder: Color(0xFFBFDBFE),
    infoAccent: Color(0xFF2563EB),
    dangerContainer: Color(0xFFFEF2F2),
    onDangerContainer: Color(0xFF991B1B),
    dangerBorder: Color(0xFFFECACA),
    dangerAccent: Color(0xFFDC2626),
    subtleSurface: Color(0xFFF3F6FC),
    elevatedSurface: Color(0xFFFFFFFF),
    borderSubtle: Color(0xFFE0E7F1),
  );

  static const StudioSemanticColors dark = StudioSemanticColors(
    successContainer: Color(0xFF0F2D1E),
    onSuccessContainer: Color(0xFF86EFAC),
    successBorder: Color(0xFF1E5639),
    successAccent: Color(0xFF4ADE80),
    warningContainer: Color(0xFF2D210B),
    onWarningContainer: Color(0xFFFCD34D),
    warningBorder: Color(0xFF5C4214),
    warningAccent: Color(0xFFFBBF24),
    infoContainer: Color(0xFF132445),
    onInfoContainer: Color(0xFF93C5FD),
    infoBorder: Color(0xFF23427A),
    infoAccent: Color(0xFF60A5FA),
    dangerContainer: Color(0xFF351317),
    onDangerContainer: Color(0xFFFCA5A5),
    dangerBorder: Color(0xFF6B222A),
    dangerAccent: Color(0xFFF87171),
    subtleSurface: Color(0xFF192238),
    elevatedSurface: Color(0xFF1D2740),
    borderSubtle: Color(0xFF283554),
  );

  @override
  StudioSemanticColors copyWith({
    Color? successContainer,
    Color? onSuccessContainer,
    Color? successBorder,
    Color? successAccent,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? warningBorder,
    Color? warningAccent,
    Color? infoContainer,
    Color? onInfoContainer,
    Color? infoBorder,
    Color? infoAccent,
    Color? dangerContainer,
    Color? onDangerContainer,
    Color? dangerBorder,
    Color? dangerAccent,
    Color? subtleSurface,
    Color? elevatedSurface,
    Color? borderSubtle,
  }) {
    return StudioSemanticColors(
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      successBorder: successBorder ?? this.successBorder,
      successAccent: successAccent ?? this.successAccent,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      warningBorder: warningBorder ?? this.warningBorder,
      warningAccent: warningAccent ?? this.warningAccent,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
      infoBorder: infoBorder ?? this.infoBorder,
      infoAccent: infoAccent ?? this.infoAccent,
      dangerContainer: dangerContainer ?? this.dangerContainer,
      onDangerContainer: onDangerContainer ?? this.onDangerContainer,
      dangerBorder: dangerBorder ?? this.dangerBorder,
      dangerAccent: dangerAccent ?? this.dangerAccent,
      subtleSurface: subtleSurface ?? this.subtleSurface,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      borderSubtle: borderSubtle ?? this.borderSubtle,
    );
  }

  @override
  StudioSemanticColors lerp(
    covariant ThemeExtension<StudioSemanticColors>? other,
    double t,
  ) {
    if (other is! StudioSemanticColors) return this;
    return StudioSemanticColors(
      successContainer:
          Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer:
          Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
      successBorder: Color.lerp(successBorder, other.successBorder, t)!,
      successAccent: Color.lerp(successAccent, other.successAccent, t)!,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer:
          Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      warningAccent: Color.lerp(warningAccent, other.warningAccent, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      onInfoContainer: Color.lerp(onInfoContainer, other.onInfoContainer, t)!,
      infoBorder: Color.lerp(infoBorder, other.infoBorder, t)!,
      infoAccent: Color.lerp(infoAccent, other.infoAccent, t)!,
      dangerContainer: Color.lerp(dangerContainer, other.dangerContainer, t)!,
      onDangerContainer:
          Color.lerp(onDangerContainer, other.onDangerContainer, t)!,
      dangerBorder: Color.lerp(dangerBorder, other.dangerBorder, t)!,
      dangerAccent: Color.lerp(dangerAccent, other.dangerAccent, t)!,
      subtleSurface: Color.lerp(subtleSurface, other.subtleSurface, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
    );
  }
}

extension StudioThemeContextExtension on BuildContext {
  StudioSemanticColors get semanticColors {
    final ext = Theme.of(this).extension<StudioSemanticColors>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.dark
        ? StudioSemanticColors.dark
        : StudioSemanticColors.light;
  }
}
