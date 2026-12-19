import 'package:flutter/material.dart';

import 'package:parline/core/theme/tokens.dart';

/// Sticky, safe-area padded action area: one full-width primary, up to two secondaries.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({required this.children, this.message, super.key});

  final List<Widget> children;
  final Widget? message;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xxl)),
      boxShadow: Shadows.raised,
    ),
    child: Material(
      color: AppColors.bgPrimary,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.xxl)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.s4, Space.s4, Space.s4, Space.s3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (message != null) ...[message!, const SizedBox(height: Space.s2)],
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: Space.s2),
                children[i],
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
