import 'package:flutter/material.dart';

import 'package:parline/core/db/database.dart';
import 'package:parline/core/models/inventory.dart';
import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/status_badge.dart';
import 'package:parline/core/widgets/surfaces.dart';

String categoryLabel(BuildContext context, String category) {
  final l10n = context.l10n;
  return switch (category) {
    'bakery' => l10n.categoryBakery,
    'beverages' => l10n.categoryBeverages,
    'chilled_dairy' => l10n.categoryChilledDairy,
    'household' => l10n.categoryHousehold,
    'pantry' => l10n.categoryPantry,
    'ready_meals' => l10n.categoryReadyMeals,
    'snacks' => l10n.categorySnacks,
    _ => category,
  };
}

IconData categoryIcon(String category) => switch (category) {
  'bakery' => Icons.bakery_dining_outlined,
  'beverages' => Icons.local_drink_outlined,
  'chilled_dairy' => Icons.kitchen_outlined,
  'household' => Icons.cleaning_services_outlined,
  'pantry' => Icons.rice_bowl_outlined,
  'ready_meals' => Icons.lunch_dining_outlined,
  'snacks' => Icons.cookie_outlined,
  _ => Icons.inventory_2_outlined,
};

/// Polaris ResourceItem-style card: category tile, name + meta + badges, qty, Count action.
class InventoryRow extends StatelessWidget {
  const InventoryRow({
    required this.item,
    required this.onCount,
    this.local,
    this.onReview,
    this.trailingNote,
    super.key,
  });

  final InventoryItem item;
  final OutboxEntry? local;
  final VoidCallback onCount;
  final VoidCallback? onReview;
  final String? trailingNote;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final tone = inventoryTone(item);
    final local = this.local;
    final conflict = local?.state == OutboxState.conflict;
    final meta = [
      item.skuId,
      categoryLabel(context, item.category),
      if (item.earliestExpiryDate != null) l10n.expiresOn(fmt.shortDate(item.earliestExpiryDate!)),
    ].join(' · ');
    final secondary = context.text.labelSmall?.copyWith(color: AppColors.textSecondary);
    return AppCard(
      onTap: conflict && onReview != null ? onReview : onCount,
      radius: Radii.lg,
      padding: const EdgeInsets.fromLTRB(Space.s3, Space.s3, Space.s2, Space.s3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile.neutral(icon: categoryIcon(item.category), size: 44),
          const SizedBox(width: Space.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(meta, style: secondary),
                const SizedBox(height: Space.s2),
                Wrap(
                  spacing: Space.s1,
                  runSpacing: Space.s1,
                  children: [
                    StatusBadge(tone: tone, label: toneLabel(l10n, tone)),
                    if (local != null)
                      StatusBadge(
                        tone: conflict
                            ? Tone.conflict
                            : local.state == OutboxState.failed
                            ? Tone.failed
                            : Tone.pending,
                        label: conflict
                            ? l10n.statusConflict
                            : local.state == OutboxState.failed
                            ? l10n.statusFailed
                            : l10n.statusPending,
                      ),
                  ],
                ),
                if (local != null)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.s1),
                    child: Text(l10n.localQty(fmt.qty(local.countedQty)), style: secondary),
                  ),
                if (trailingNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.s1),
                    child: Text(trailingNote!, style: secondary),
                  ),
              ],
            ),
          ),
          const SizedBox(width: Space.s2),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(fmt.qty(item.onHandQty), style: NumericStyles.md),
              Text(item.unit, style: secondary),
              const SizedBox(height: Space.s1),
              Semantics(
                button: true,
                label: '${l10n.countAction} ${item.name}',
                excludeSemantics: true,
                onTap: onCount,
                child: TextButton(
                  onPressed: onCount,
                  style: TextButton.styleFrom(
                    backgroundColor: AppColors.brandSubtle,
                    minimumSize: const Size(64, 36),
                    padding: const EdgeInsets.symmetric(horizontal: Space.s3),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
                  ),
                  child: Text(l10n.countAction),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
