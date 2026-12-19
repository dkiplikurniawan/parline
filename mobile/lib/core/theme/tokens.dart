import 'package:flutter/material.dart';

/// Design tokens from docs/UX_SPEC.md §3.11 (Polaris behaviour, Untitled UI structure, warm
/// gradient surfaces). Feature code uses these names, never raw hex values.
abstract final class AppColors {
  static const bgPrimary = Color(0xFFFFFFFF);
  static const bgSecondary = Color(0xFFF9FAFB);
  static const bgTertiary = Color(0xFFF2F4F7);

  /// App background behind cards. Text placed directly on it uses primary or secondary ink.
  static const bgCanvas = Color(0xFFF2F4F7);
  static const textPrimary = Color(0xFF101828);
  static const textSecondary = Color(0xFF475467);
  static const textTertiary = Color(0xFF667085);
  static const textOnBrand = Color(0xFFFFFFFF);

  /// Inputs and other controls that have no text label to identify them (≥ 3:1).
  static const borderStrong = Color(0xFF667085);

  /// Outline of chips and secondary buttons; their label identifies them, the line is decoration.
  static const borderDefault = Color(0xFFD0D5DD);
  static const borderSubtle = Color(0xFFEAECF0);

  /// Untitled UI Orange 700 / 800 / 50 / 200.
  static const brandSolid = Color(0xFFB93815);
  static const brandSolidPressed = Color(0xFF932F19);
  static const brandSubtle = Color(0xFFFEF6EE);
  static const brandOnSubtle = Color(0xFFB93815);
  static const brandBorder = Color(0xFFF9DBAF);

  /// Lighter end of the brand gradient: still ≥ 4.5:1 under white text.
  static const brandGradientEnd = Color(0xFFCF4A0C);

  /// Orange 400 glow in a hero corner. Decoration only: never behind text.
  static const brandGlow = Color(0xFFF38744);

  /// Orange 300: brand accent on dark ink (snackbar actions).
  static const brandOnDark = Color(0xFFF7B27A);
  static const dangerSolid = Color(0xFFC4231A);
  static const offlineBanner = Color(0xFF344054);
  static const scrim = Color(0x99101828);
  static const skeleton = Color(0xFFEAECF0);

  static const chartSeries1 = Color(0xFF257DE0);
  static const chartActual = Color(0xFF344054);
  static const chartReference = Color(0xFF475467);
  static const chartGrid = Color(0xFFEAECF0);
}

abstract final class AppGradients {
  /// Primary buttons, hero cards, the selected segment and the scan button.
  static const brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.brandSolid, AppColors.brandGradientEnd],
  );
}

/// Soft shadows in `#101828` (Untitled UI style) plus a warm one under brand surfaces.
abstract final class Shadows {
  static const card = [
    BoxShadow(color: Color(0x0A101828), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0F101828), blurRadius: 24, spreadRadius: -6, offset: Offset(0, 8)),
  ];

  /// Bottom navigation and the sticky action bar, lifted above the content.
  static const raised = [
    BoxShadow(color: Color(0x14101828), blurRadius: 24, spreadRadius: -4, offset: Offset(0, -6)),
  ];

  static const brand = [
    BoxShadow(color: Color(0x4DB93815), blurRadius: 24, spreadRadius: -8, offset: Offset(0, 12)),
  ];
}

/// Colour + icon + text for one status (docs/UX_SPEC.md §3.3). Never colour alone.
@immutable
class StatusTone {
  const StatusTone({
    required this.foreground,
    required this.background,
    required this.border,
    required this.icon,
  });

  final Color foreground;
  final Color background;
  final Color border;
  final IconData icon;
}

enum Tone { critical, low, healthy, expiry, overstock, pending, conflict, synced, failed, info }

abstract final class StatusTones {
  static const _critical = StatusTone(
    foreground: Color(0xFFB42318),
    background: Color(0xFFFEF3F2),
    border: Color(0xFFFECDCA),
    icon: Icons.error_outline,
  );

  static const Map<Tone, StatusTone> all = {
    Tone.critical: _critical,
    Tone.low: StatusTone(
      foreground: Color(0xFF93370D),
      background: Color(0xFFFFFAEB),
      border: Color(0xFFFEDF89),
      icon: Icons.arrow_circle_down_outlined,
    ),
    Tone.healthy: StatusTone(
      foreground: Color(0xFF05603A),
      background: Color(0xFFECFDF3),
      border: Color(0xFFABEFC6),
      icon: Icons.check_circle_outline,
    ),
    Tone.expiry: StatusTone(
      foreground: Color(0xFF5925DC),
      background: Color(0xFFF4F3FF),
      border: Color(0xFFD9D6FE),
      icon: Icons.hourglass_bottom_outlined,
    ),
    Tone.overstock: StatusTone(
      foreground: Color(0xFF5925DC),
      background: Color(0xFFF4F3FF),
      border: Color(0xFFD9D6FE),
      icon: Icons.layers_outlined,
    ),
    Tone.pending: StatusTone(
      foreground: Color(0xFF344054),
      background: Color(0xFFF2F4F7),
      border: Color(0xFFD0D5DD),
      icon: Icons.schedule_outlined,
    ),
    // Pink, so "needs review" never reads as the orange brand accent.
    Tone.conflict: StatusTone(
      foreground: Color(0xFFC11574),
      background: Color(0xFFFDF2FA),
      border: Color(0xFFFCCEEE),
      icon: Icons.sync_problem_outlined,
    ),
    Tone.synced: StatusTone(
      foreground: Color(0xFF05603A),
      background: Color(0xFFECFDF3),
      border: Color(0xFFABEFC6),
      icon: Icons.cloud_done_outlined,
    ),
    Tone.failed: _critical,
    Tone.info: StatusTone(
      foreground: Color(0xFF1E429F),
      background: Color(0xFFEFF4FF),
      border: Color(0xFFB2CCFF),
      icon: Icons.info_outline,
    ),
  };

  static StatusTone of(Tone tone) => all[tone]!;
}

/// 4 pt base, 8 pt rhythm.
abstract final class Space {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s10 = 40;
  static const double s12 = 48;
}

abstract final class Radii {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;
  static const double full = 999;
}

const double minTouchTarget = 48;

/// Every quantity, price, date and percentage uses tabular figures.
const List<FontFeature> tabularFigures = [FontFeature.tabularFigures()];
