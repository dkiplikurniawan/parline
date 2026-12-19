import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parline/core/app_state.dart';
import 'package:parline/core/models/inventory.dart';
import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/kpi_tile.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/core/widgets/surfaces.dart';
import 'package:parline/features/inventory/expiry_screen.dart';
import 'package:parline/features/inventory/inventory_filter.dart';
import 'package:parline/features/inventory/inventory_row.dart';
import 'package:parline/features/shell/staff_shell.dart';
import 'package:parline/features/stock_count/conflict_sheet.dart';
import 'package:parline/features/stock_count/count_sheet.dart';

/// S05: shift alerts for the staff member's branch.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final branchId = ref.watch(currentUserProvider)!.branchId!;
    final inventory = ref.watch(inventoryProvider(branchId));
    final outbox = ref.watch(outboxProvider).value ?? const [];
    final counts = OutboxCounts.of(outbox);
    final local = openEntriesBySku(outbox, branchId);

    void goToInventory(Tone? tone) {
      ref.read(inventoryFilterProvider.notifier).setTone(tone);
      ref.read(staffTabProvider.notifier).select(StaffTab.inventory);
    }

    Future<void> refresh() async {
      ref
        ..invalidate(inventoryProvider(branchId))
        ..invalidate(branchesProvider);
      await ref.read(inventoryProvider(branchId).future);
    }

    final cached = inventory.value;
    if (cached == null) {
      return inventory.hasError
          ? ErrorState(
              error: inventory.error!,
              onRetry: () => ref.invalidate(inventoryProvider(branchId)),
            )
          : const SkeletonList(rows: 8);
    }
    final page = cached.data;
    final items = page.items;
    int count(Tone tone) => items.where((i) => inventoryTone(i) == tone).length;
    final critical = items.where((i) => i.status == InventoryStatus.critical).length;
    final low = items.where((i) => i.status == InventoryStatus.low).length;
    final expiring = items.where((i) => i.isPerishable && i.expiringSoonQty > 0).length;
    final healthy = items.where((i) => i.status == InventoryStatus.healthy).length;
    final urgent = items.where((i) => i.status != InventoryStatus.healthy).toList()
      ..sort(compareUrgency);
    final tiles = [
      KpiTile(
        label: l10n.statusCritical,
        value: fmt.qty(critical),
        tone: Tone.critical,
        onTap: () => goToInventory(Tone.critical),
      ),
      KpiTile(
        label: l10n.statusLow,
        value: fmt.qty(low),
        tone: Tone.low,
        onTap: () => goToInventory(Tone.low),
      ),
      KpiTile(
        label: l10n.kpiExpiring,
        value: fmt.qty(expiring),
        tone: Tone.expiry,
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const ExpiryScreen())),
      ),
      KpiTile(
        label: l10n.statusOverstock,
        value: fmt.qty(count(Tone.overstock)),
        tone: Tone.overstock,
        onTap: () => goToInventory(Tone.overstock),
      ),
    ];
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.only(bottom: Space.s6),
        children: [
          if (counts.conflict > 0)
            InlineBanner(
              tone: Tone.conflict,
              message: l10n.conflictBanner(counts.conflict),
              actionLabel: l10n.review,
              onAction: () => ref.read(staffTabProvider.notifier).select(StaffTab.outbox),
            ),
          if (cached.fromCache) StaleDataBanner(fetchedAt: cached.fetchedAt, onRetry: refresh),
          _AttentionHero(
            urgent: urgent.length,
            healthy: healthy,
            total: items.length,
            asOf: page.asOf,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.s4, Space.s4, Space.s4, 0),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final half = (constraints.maxWidth - Space.s3) / 2;
                final width = half < 140 ? constraints.maxWidth : half;
                return Wrap(
                  spacing: Space.s3,
                  runSpacing: Space.s3,
                  children: [for (final tile in tiles) SizedBox(width: width, child: tile)],
                );
              },
            ),
          ),
          SectionHeader(
            title: l10n.mostUrgent,
            actionLabel: urgent.isEmpty ? null : l10n.seeAll,
            onAction: () => goToInventory(null),
          ),
          if (urgent.isEmpty)
            AppCard(
              margin: const EdgeInsets.symmetric(horizontal: Space.s4),
              child: EmptyState(
                icon: Icons.check_circle_outline,
                title: l10n.homeEmpty,
                actionLabel: l10n.viewInventory,
                onAction: () => goToInventory(null),
              ),
            )
          else
            for (final item in urgent.take(5))
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.s4, 0, Space.s4, Space.s2),
                child: InventoryRow(
                  item: item,
                  local: local[item.skuId],
                  onCount: () => showCountSheet(context, ref, item),
                  onReview: local[item.skuId] == null
                      ? null
                      : () => showConflictSheet(context, ref, local[item.skuId]!),
                ),
              ),
        ],
      ),
    );
  }
}

/// "Needs attention: 12 of 50 items", with the healthy share as a bar and in words.
class _AttentionHero extends StatelessWidget {
  const _AttentionHero({
    required this.urgent,
    required this.healthy,
    required this.total,
    required this.asOf,
  });

  final int urgent;
  final int healthy;
  final int total;
  final DateTime asOf;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final share = total == 0 ? 0.0 : healthy / total;
    final white = context.text.bodyMedium?.copyWith(color: AppColors.textOnBrand);
    return HeroCard(
      margin: const EdgeInsets.fromLTRB(Space.s4, Space.s3, Space.s4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HeroHeader(
            title: l10n.needsAttention,
            chip: HeroChip(icon: Icons.event_outlined, label: l10n.asOfDate(fmt.date(asOf))),
          ),
          const SizedBox(height: Space.s3),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: Space.s2,
            children: [
              Text(fmt.qty(urgent), style: NumericStyles.hero),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(l10n.ofItems(total), style: white),
              ),
            ],
          ),
          const SizedBox(height: Space.s4),
          HeroProgress(value: share),
          const SizedBox(height: Space.s2),
          Text(
            l10n.healthyShare(healthy, fmt.pct(share * 100, digits: 0)),
            style: context.text.labelMedium?.copyWith(color: AppColors.textOnBrand),
          ),
        ],
      ),
    );
  }
}
