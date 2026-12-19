import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:parline/core/theme/tokens.dart';

/// Plus Jakarta Sans (SIL OFL 1.1), bundled in assets/fonts so it works offline.
const appFontFamily = 'PlusJakartaSans';

/// Brand gradient behind enabled filled buttons. `Ink` paints on the button's Material, so the
/// press ripple still shows on top of it.
Widget brandButtonBackground(BuildContext context, Set<WidgetState> states, Widget? child) {
  if (states.contains(WidgetState.disabled)) return child!;
  return Ink(
    decoration: BoxDecoration(
      gradient: AppGradients.brand,
      borderRadius: BorderRadius.circular(Radii.md),
    ),
    child: child,
  );
}

/// Opts a filled button out of the brand gradient (destructive actions use a flat fill).
Widget plainButtonBackground(BuildContext context, Set<WidgetState> states, Widget? child) =>
    child!;

/// Material 3 theme built only from the tokens in tokens.dart.
ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.brandSolid,
    onPrimary: AppColors.textOnBrand,
    primaryContainer: AppColors.brandSubtle,
    onPrimaryContainer: AppColors.brandOnSubtle,
    secondary: AppColors.textSecondary,
    onSecondary: AppColors.textOnBrand,
    secondaryContainer: AppColors.brandSubtle,
    onSecondaryContainer: AppColors.brandOnSubtle,
    error: AppColors.dangerSolid,
    onError: AppColors.textOnBrand,
    surface: AppColors.bgPrimary,
    onSurface: AppColors.textPrimary,
    onSurfaceVariant: AppColors.textSecondary,
    surfaceContainerLowest: AppColors.bgPrimary,
    surfaceContainerLow: AppColors.bgPrimary,
    surfaceContainer: AppColors.bgPrimary,
    surfaceContainerHigh: AppColors.bgPrimary,
    surfaceContainerHighest: AppColors.bgTertiary,
    surfaceTint: Colors.transparent,
    outline: AppColors.borderStrong,
    outlineVariant: AppColors.borderSubtle,
    scrim: AppColors.scrim,
  );
  const base = TextTheme(
    displaySmall: TextStyle(
      fontSize: 30,
      height: 38 / 30,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.6,
    ),
    headlineSmall: TextStyle(
      fontSize: 24,
      height: 32 / 24,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      height: 28 / 20,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
    ),
    titleMedium: TextStyle(fontSize: 17, height: 24 / 17, fontWeight: FontWeight.w700),
    titleSmall: TextStyle(fontSize: 15, height: 22 / 15, fontWeight: FontWeight.w600),
    bodyLarge: TextStyle(fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w400),
    bodyMedium: TextStyle(fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w400),
    labelLarge: TextStyle(fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w700),
    labelMedium: TextStyle(fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600),
    labelSmall: TextStyle(fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w500),
  );
  final text = base.apply(
    fontFamily: appFontFamily,
    bodyColor: AppColors.textPrimary,
    displayColor: AppColors.textPrimary,
  );
  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md));
  const buttonSize = Size(minTouchTarget, 52);
  OutlineInputBorder field(Color color, {double width = 1}) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Radii.md),
    borderSide: BorderSide(color: color, width: width),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: appFontFamily,
    scaffoldBackgroundColor: AppColors.bgCanvas,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.bgCanvas,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    cardTheme: CardThemeData(
      color: AppColors.bgPrimary,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        shape: rounded,
        textStyle: text.labelLarge,
        backgroundColor: AppColors.brandSolid,
        foregroundColor: AppColors.textOnBrand,
        disabledBackgroundColor: AppColors.borderSubtle,
        disabledForegroundColor: AppColors.textTertiary,
        padding: const EdgeInsets.symmetric(horizontal: Space.s5),
        backgroundBuilder: brandButtonBackground,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: rounded,
        side: const BorderSide(color: AppColors.borderDefault),
        backgroundColor: AppColors.bgPrimary,
        foregroundColor: AppColors.textPrimary,
        textStyle: text.labelLarge,
        padding: const EdgeInsets.symmetric(horizontal: Space.s5),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(minTouchTarget, minTouchTarget),
        shape: rounded,
        foregroundColor: AppColors.brandSolid,
        textStyle: text.labelMedium,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(minTouchTarget, minTouchTarget),
        foregroundColor: AppColors.textSecondary,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bgPrimary,
      contentPadding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s4),
      labelStyle: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
      floatingLabelStyle: text.labelMedium?.copyWith(color: AppColors.textSecondary),
      prefixIconColor: AppColors.textSecondary,
      suffixIconColor: AppColors.textSecondary,
      border: field(AppColors.borderStrong),
      enabledBorder: field(AppColors.borderStrong),
      focusedBorder: field(AppColors.brandSolid, width: 2),
      errorBorder: field(StatusTones.of(Tone.critical).foreground, width: 2),
      focusedErrorBorder: field(StatusTones.of(Tone.critical).foreground, width: 2),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected)
              ? AppColors.brandSolid
              : AppColors.borderDefault,
        ),
      ),
      color: WidgetStateColor.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? AppColors.brandSolid : AppColors.bgPrimary,
      ),
      checkmarkColor: AppColors.textOnBrand,
      labelStyle: text.labelMedium?.copyWith(
        color: WidgetStateColor.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? AppColors.textOnBrand : AppColors.textPrimary,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: Space.s2),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.brandSolid,
        selectedForegroundColor: AppColors.textOnBrand,
        side: const BorderSide(color: AppColors.borderDefault),
        textStyle: text.labelMedium,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateColor.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? AppColors.brandSolid : AppColors.borderStrong,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.textSecondary,
      contentPadding: EdgeInsets.symmetric(horizontal: Space.s4),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
      iconColor: AppColors.textSecondary,
      collapsedIconColor: AppColors.textSecondary,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.bgPrimary,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: AppColors.borderDefault,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xxl)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.bgPrimary,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyLarge,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.bgPrimary,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
      textStyle: text.bodyLarge,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.brandSolid,
      unselectedLabelColor: AppColors.textSecondary,
      indicatorColor: AppColors.brandSolid,
      labelStyle: text.labelMedium,
      unselectedLabelStyle: text.labelMedium,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.brandSolid),
    dividerTheme: const DividerThemeData(color: AppColors.borderSubtle, space: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.textPrimary,
      contentTextStyle: text.bodyMedium?.copyWith(color: AppColors.textOnBrand),
      actionTextColor: AppColors.brandOnDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.textPrimary,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      textStyle: text.labelSmall?.copyWith(color: AppColors.textOnBrand),
    ),
    materialTapTargetSize: MaterialTapTargetSize.padded,
  );
}

/// Numeric text styles with tabular figures (UX_SPEC §3.5).
abstract final class NumericStyles {
  /// Hero numbers on the brand gradient.
  static const hero = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 36,
    height: 44 / 36,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    fontFeatures: tabularFigures,
    color: AppColors.textOnBrand,
  );
  static const xl = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 40,
    height: 48 / 40,
    fontWeight: FontWeight.w700,
    fontFeatures: tabularFigures,
    color: AppColors.textPrimary,
  );
  static const lg = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    fontFeatures: tabularFigures,
    color: AppColors.textPrimary,
  );
  static const md = TextStyle(
    fontFamily: appFontFamily,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w700,
    fontFeatures: tabularFigures,
    color: AppColors.textPrimary,
  );
}
