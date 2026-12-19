import 'package:flutter/material.dart';

import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/surfaces.dart';

/// Metric card: tinted icon tile, tabular value, label and an optional footnote (Untitled UI
/// metric card). Status metrics take their tone; others take the brand tint.
class KpiTile extends StatelessWidget {
  const KpiTile({
    required this.label,
    required this.value,
    this.icon,
    this.tone,
    this.footnote,
    this.onTap,
    this.semanticValue,
    super.key,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Tone? tone;
  final String? footnote;
  final VoidCallback? onTap;

  /// Full value for screen readers when [value] is abbreviated (e.g. "IDR 1.3M").
  final String? semanticValue;

  @override
  Widget build(BuildContext context) {
    final tone = this.tone;
    final tile = tone == null
        ? IconTile(icon: icon ?? Icons.insights_outlined, size: 36)
        : IconTile.tone(tone, icon: icon, size: 36);
    return Semantics(
      button: onTap != null,
      label: '$label: ${semanticValue ?? value}${footnote == null ? '' : '. $footnote'}',
      excludeSemantics: true,
      onTap: onTap,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(Space.s3 + 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                tile,
                const Spacer(),
                if (onTap != null)
                  const Icon(Icons.chevron_right, size: 20, color: AppColors.textTertiary),
              ],
            ),
            const SizedBox(height: Space.s3),
            Text(value, style: NumericStyles.lg),
            const SizedBox(height: 2),
            Text(label, style: context.text.labelMedium?.copyWith(color: AppColors.textSecondary)),
            if (footnote != null) ...[
              const SizedBox(height: Space.s2),
              const Divider(height: 1),
              const SizedBox(height: Space.s2),
              Text(
                footnote!,
                style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
