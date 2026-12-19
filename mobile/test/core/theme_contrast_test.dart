import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/contrast.dart';
import 'package:parline/core/theme/tokens.dart';

/// Re-computes the UX_SPEC §3.4 pairs from the tokens the app actually uses.
void main() {
  const white = Color(0xFFFFFFFF);
  final theme = buildAppTheme();

  void expectRatio(String name, Color fg, Color bg, double min) {
    final ratio = contrastRatio(fg, bg);
    expect(ratio, greaterThanOrEqualTo(min), reason: '$name: ${ratio.toStringAsFixed(2)}:1');
  }

  test('text tokens meet 4.5:1 on their surfaces', () {
    for (final bg in [AppColors.bgPrimary, AppColors.bgSecondary]) {
      expectRatio('text-primary', AppColors.textPrimary, bg, 4.5);
    }
    for (final bg in [AppColors.bgPrimary, AppColors.bgSecondary, AppColors.bgTertiary]) {
      expectRatio('text-secondary', AppColors.textSecondary, bg, 4.5);
      expectRatio('text-tertiary', AppColors.textTertiary, bg, 4.5);
    }
    expectRatio('on brand', AppColors.textOnBrand, AppColors.brandSolid, 4.5);
    expectRatio('on brand pressed', AppColors.textOnBrand, AppColors.brandSolidPressed, 4.5);
    expectRatio('brand link', AppColors.brandSolid, white, 4.5);
    expectRatio('brand on subtle', AppColors.brandOnSubtle, AppColors.brandSubtle, 4.5);
    expectRatio('on danger', AppColors.textOnBrand, AppColors.dangerSolid, 4.5);
    expectRatio('offline banner', AppColors.textOnBrand, AppColors.offlineBanner, 4.5);
    for (final ink in [AppColors.textPrimary, AppColors.textSecondary]) {
      expectRatio('ink on canvas', ink, AppColors.bgCanvas, 4.5);
    }
    expectRatio('brand text on canvas', AppColors.brandSolid, AppColors.bgCanvas, 4.5);
    expectRatio('snackbar action', AppColors.brandOnDark, AppColors.textPrimary, 4.5);
  });

  test('white text reads at 4.5:1 on every point of the brand gradient', () {
    final colors = AppGradients.brand.colors;
    for (var step = 0; step <= 20; step++) {
      final color = Color.lerp(colors.first, colors.last, step / 20)!;
      expectRatio('gradient at ${step * 5} %', AppColors.textOnBrand, color, 4.5);
    }
    expectRatio('hero chip text', AppColors.brandSolid, white, 4.5);
    expectRatio('selected chip label', AppColors.textOnBrand, AppColors.brandSolid, 4.5);
    expectRatio('stepper icon on brand tint', AppColors.brandSolid, AppColors.brandSubtle, 3);
  });

  test('every status tone reads at 4.5:1 on its fill and on white', () {
    for (final tone in Tone.values) {
      final style = StatusTones.of(tone);
      expectRatio('$tone on fill', style.foreground, style.background, 4.5);
      expectRatio('$tone on white', style.foreground, white, 4.5);
    }
  });

  test('UI boundaries and chart marks meet 3:1', () {
    expectRatio('border-strong', AppColors.borderStrong, white, 3);
    expectRatio('border-strong on secondary', AppColors.borderStrong, AppColors.bgSecondary, 3);
    expectRatio('chart actual', AppColors.chartActual, white, 3);
    expectRatio('chart p50', AppColors.chartSeries1, white, 3);
    expectRatio('chart reference', AppColors.chartReference, white, 3);
    expectRatio('chart axis labels', AppColors.textSecondary, white, 4.5);
  });

  test('the Material theme is built from the same tokens', () {
    expect(theme.colorScheme.primary, AppColors.brandSolid);
    expect(theme.colorScheme.onPrimary, AppColors.textOnBrand);
    expect(theme.colorScheme.onSurface, AppColors.textPrimary);
    expect(theme.colorScheme.outline, AppColors.borderStrong);
    expectRatio('scheme onSurface', theme.colorScheme.onSurface, theme.colorScheme.surface, 4.5);
    expectRatio('scheme onPrimary', theme.colorScheme.onPrimary, theme.colorScheme.primary, 4.5);
  });
}
