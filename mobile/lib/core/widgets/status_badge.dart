import 'package:flutter/material.dart';

import 'package:parline/core/theme/tokens.dart';

/// Pill with icon + text in a status tone (UX_SPEC §7). Status is never colour alone.
class StatusBadge extends StatelessWidget {
  const StatusBadge({required this.tone, required this.label, super.key});

  final Tone tone;
  final String label;

  @override
  Widget build(BuildContext context) {
    final style = StatusTones.of(tone);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: 2),
        decoration: BoxDecoration(
          color: style.background,
          border: Border.all(color: style.border),
          borderRadius: BorderRadius.circular(Radii.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(style.icon, size: 16, color: style.foreground),
            const SizedBox(width: Space.s1),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: style.foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
