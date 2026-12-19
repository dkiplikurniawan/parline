import 'package:flutter/material.dart';

import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';

@immutable
class PillSegment<T> {
  const PillSegment({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Two-to-three way switch: the selected segment is a brand-gradient pill with white text on a
/// white track. Each segment is a 48 dp button announced as selected or not.
class PillSegmented<T> extends StatelessWidget {
  const PillSegmented({
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.trackColor = AppColors.bgPrimary,
    super.key,
  });

  final List<PillSegment<T>> segments;
  final T? selected;
  final ValueChanged<T> onChanged;

  /// White on the canvas; gray when the control sits inside a white card.
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    return Container(
      padding: const EdgeInsets.all(Space.s1),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(Radii.lg),
        boxShadow: trackColor == AppColors.bgPrimary ? Shadows.card : null,
      ),
      child: Row(
        children: [
          for (final segment in segments)
            Expanded(
              child: _Segment(
                label: segment.label,
                icon: segment.icon,
                selected: segment.value == selected,
                animate: animate,
                onTap: () => onChanged(segment.value),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.animate,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final bool animate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.textOnBrand : AppColors.textSecondary;
    final radius = BorderRadius.circular(Radii.md);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration: animate ? const Duration(milliseconds: 200) : Duration.zero,
        curve: const Cubic(0.2, 0, 0, 1),
        constraints: const BoxConstraints(minHeight: minTouchTarget),
        decoration: BoxDecoration(
          gradient: selected ? AppGradients.brand : null,
          borderRadius: radius,
          boxShadow: selected ? Shadows.brand : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            excludeFromSemantics: true,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: Space.s2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: color),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelMedium?.copyWith(color: color),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
