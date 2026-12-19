import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/models/inventory.dart';
import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/core/widgets/status_badge.dart';
import 'package:parline/core/widgets/surfaces.dart';
import 'package:parline/features/stock_count/count_sheet.dart';

/// S09: units expiring within 48 hours, grouped by day, soonest and largest first.
class ExpiryScreen extends ConsumerWidget {
  const ExpiryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final branchId = ref.watch(currentUserProvider)!.branchId!;
    final inventory = ref.watch(inventoryProvider(branchId));
    final cached = inventory.value;
    final Widget body;
    if (cached == null) {
      body = inventory.hasError
          ? ErrorState(
              error: inventory.error!,
              onRetry: () => ref.invalidate(inventoryProvider(branchId)),
            )
          : const SkeletonList();
    } else {
      final asOf = cached.data.asOf;
      final expiring =
          cached.data.items
              .where((i) => i.isPerishable && i.expiringSoonQty > 0 && i.earliestExpiryDate != null)
              .toList()
            ..sort((a, b) {
              final byDate = a.earliestExpiryDate!.compareTo(b.earliestExpiryDate!);
              return byDate != 0 ? byDate : b.expiringSoonQty.compareTo(a.expiringSoonQty);
            });
      String group(InventoryItem item) {
        final days = item.earliestExpiryDate!.difference(asOf).inDays;
        return switch (days) {
          <= 0 => l10n.today,
          1 => l10n.tomorrow,
          _ => fmt.date(item.earliestExpiryDate!),
        };
      }

      final groups = <String, List<InventoryItem>>{};
      for (final item in expiring) {
        groups.putIfAbsent(group(item), () => []).add(item);
      }
      body = expiring.isEmpty
          ? EmptyState(icon: Icons.event_available_outlined, title: l10n.expiryEmpty)
          : ListView(
              padding: const EdgeInsets.only(bottom: Space.s6),
              children: [
                if (cached.fromCache)
                  StaleDataBanner(
                    fetchedAt: cached.fetchedAt,
                    onRetry: () => ref.invalidate(inventoryProvider(branchId)),
                  ),
                for (final MapEntry(key: title, value: rows) in groups.entries) ...[
                  SectionHeader(
                    title: title,
                    padding: const EdgeInsets.fromLTRB(Space.s4, Space.s4, Space.s4, Space.s2),
                  ),
                  AppCard(
                    margin: const EdgeInsets.symmetric(horizontal: Space.s4),
                    padding: const EdgeInsets.symmetric(vertical: Space.s1),
                    child: Column(
                      children: [
                        for (final (index, item) in rows.indexed) ...[
                          if (index > 0)
                            const Divider(height: 1, indent: Space.s4, endIndent: Space.s4),
                          ListTile(
                            leading: IconTile.tone(Tone.expiry),
                            title: Text(item.name, style: context.text.titleSmall),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${l10n.expiringQty(fmt.qty(item.expiringSoonQty))} · '
                                  '${l10n.expiresOn(fmt.shortDate(item.earliestExpiryDate!))}',
                                ),
                                const SizedBox(height: Space.s1),
                                StatusBadge(tone: Tone.expiry, label: l10n.statusExpiry),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(fmt.qty(item.onHandQty), style: NumericStyles.md),
                                    Text(l10n.onHand, style: context.text.labelSmall),
                                  ],
                                ),
                                TextButton(
                                  onPressed: () => showCountSheet(context, ref, item),
                                  child: Text(l10n.countAction),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.kpiExpiring)),
      body: body,
    );
  }
}
