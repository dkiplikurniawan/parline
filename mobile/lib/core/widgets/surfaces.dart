import 'package:flutter/material.dart';

import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';

/// White rounded card with a soft shadow on the gray canvas. The transparent [Material] gives
/// ink and list tiles inside it a surface to paint on.
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(Space.s4),
    this.margin = EdgeInsets.zero,
    this.radius = Radii.xl,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final content = Padding(padding: padding, child: child);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.bgPrimary,
          borderRadius: shape,
          boxShadow: Shadows.card,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: shape,
          clipBehavior: Clip.antiAlias,
          child: onTap == null ? content : InkWell(onTap: onTap, child: content),
        ),
      ),
    );
  }
}

/// Brand-gradient card for the one number a screen is about. All text on it is white: the
/// gradient keeps ≥ 4.5:1 everywhere, and the lighter glow sits in a corner without text.
class HeroCard extends StatelessWidget {
  const HeroCard({
    required this.child,
    this.padding = const EdgeInsets.all(Space.s5),
    this.margin = EdgeInsets.zero,
    this.radius = const BorderRadius.all(Radius.circular(Radii.xxl)),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    final shape = radius;
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppGradients.brand,
          borderRadius: shape,
          boxShadow: Shadows.brand,
        ),
        child: ClipRRect(
          borderRadius: shape,
          child: Stack(
            children: [
              const Positioned(top: -96, right: -72, child: _Glow(size: 220)),
              Padding(
                padding: padding,
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: AppColors.textOnBrand),
                  child: IconTheme.merge(
                    data: const IconThemeData(color: AppColors.textOnBrand),
                    child: child,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            AppColors.brandGlow.withValues(alpha: 0.6),
            AppColors.brandGlow.withValues(alpha: 0),
          ],
        ),
      ),
    ),
  );
}

/// Opaque white pill on a hero card (date, counts). Brand text on white is 5.8:1.
class HeroChip extends StatelessWidget {
  const HeroChip({required this.label, this.icon, super.key});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.bgPrimary,
      borderRadius: BorderRadius.circular(Radii.full),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: AppColors.brandSolid),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            label,
            style: context.text.labelSmall?.copyWith(
              color: AppColors.brandSolid,
              fontWeight: FontWeight.w700,
              fontFeatures: tabularFigures,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Hero title with a chip on the right; the chip drops below the title when space runs out
/// (long Indonesian strings, large text).
class HeroHeader extends StatelessWidget {
  const HeroHeader({required this.title, this.chip, super.key});

  final String title;
  final Widget? chip;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: Space.s2,
    runSpacing: Space.s2,
    children: [
      Text(title, style: context.text.titleSmall?.copyWith(color: AppColors.textOnBrand)),
      ?chip,
    ],
  );
}

/// White progress bar on a hero card. Decorative: the caption beside it carries the value.
class HeroProgress extends StatelessWidget {
  const HeroProgress({required this.value, super.key});

  final double value;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(Radii.full),
      child: SizedBox(
        height: 8,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: AppColors.textOnBrand.withValues(alpha: 0.28)),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: value.clamp(0, 1),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.textOnBrand,
                  borderRadius: BorderRadius.circular(Radii.full),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Icon in a tinted rounded square. Status tiles take their tone; metrics take the brand tint.
class IconTile extends StatelessWidget {
  const IconTile({
    required this.icon,
    this.background = AppColors.brandSubtle,
    this.foreground = AppColors.brandSolid,
    this.size = 40,
    super.key,
  });

  /// Neutral tile for categories, so colour stays meaningful for status.
  const IconTile.neutral({required this.icon, this.size = 40, super.key})
    : background = AppColors.bgTertiary,
      foreground = AppColors.textSecondary;

  factory IconTile.tone(Tone tone, {IconData? icon, double size = 40, Key? key}) {
    final style = StatusTones.of(tone);
    return IconTile(
      icon: icon ?? style.icon,
      background: style.background,
      foreground: style.foreground,
      size: size,
      key: key,
    );
  }

  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size >= 40 ? Radii.md : Radii.sm),
      ),
      child: Icon(icon, size: size * 0.55, color: foreground),
    ),
  );
}

/// Initials on the brand gradient. Decorative: the name next to it is the label.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({required this.name, this.size = 44, super.key});

  final String name;
  final double size;

  static String initialsOf(String name) {
    final words = name
        .split(RegExp(r'[^A-Za-z0-9]+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase());
    final initials = words.join();
    return initials.isEmpty ? '?' : initials;
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppGradients.brand),
      child: Text(
        initialsOf(name),
        style: context.text.labelMedium?.copyWith(
          color: AppColors.textOnBrand,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

/// Section title on the canvas with an optional trailing text action ("See all").
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(Space.s4, Space.s6, Space.s2, Space.s2),
    super.key,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        Expanded(
          child: Semantics(header: true, child: Text(title, style: context.text.titleMedium)),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    ),
  );
}
