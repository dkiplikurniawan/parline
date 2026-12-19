import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parline/core/app_state.dart';
import 'package:parline/core/models/branch.dart';
import 'package:parline/core/models/inventory.dart';
import 'package:parline/core/models/purchase_order.dart';
import 'package:parline/core/models/recommendation.dart';
import 'package:parline/core/network/api_exception.dart';
import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/bottom_action_bar.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/core/widgets/surfaces.dart';
import 'package:parline/features/forecasts/forecast_detail_screen.dart';
import 'package:parline/features/inventory/inventory_filter.dart';
import 'package:parline/features/inventory/inventory_row.dart';
import 'package:parline/features/purchase_orders/po_review_screen.dart';

/// S13: branch KPIs (28 days), exceptions with recommended quantities, PO draft action.
class BranchDetailScreen extends ConsumerStatefulWidget {
  const BranchDetailScreen({required this.branch, super.key});

  final BranchSummary branch;

  @override
  ConsumerState<BranchDetailScreen> createState() => _BranchDetailScreenState();
}

class _BranchDetailScreenState extends ConsumerState<BranchDetailScreen> {
  bool _creating = false;

  String get _branchId => widget.branch.branchId;

  Future<void> _openPo(int poId) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => PoReviewScreen(poId: poId)));

  Future<void> _createDraft() async {
    final l10n = context.l10n;
    setState(() => _creating = true);
    try {
      final po = await ref.read(apiProvider).createPurchaseOrder(_branchId);
      ref
        ..invalidate(purchaseOrdersProvider)
        ..invalidate(branchesProvider);
      if (!mounted) return;
      context.showSnack(l10n.draftCreated('${po.summary.poId}'));
      await _openPo(po.summary.poId);
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.code == 'NOTHING_TO_ORDER') {
        context.showSnack(l10n.nothingToOrder);
      } else {
        ref.invalidate(purchaseOrdersProvider);
        context.showSnack(error.message);
      }
    } on NetworkException catch (error) {
      if (mounted) context.showSnack(errorText(l10n, error));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final online = ref.watch(isOnlineProvider);
    final ops = ref.watch(kpisProvider(_branchId)).value?.data.operations;
    final inventory = ref.watch(inventoryProvider(_branchId));
    final recommendations = ref.watch(recommendationsProvider(_branchId)).value?.data;
    final draft = ref
        .watch(purchaseOrdersProvider)
        .value
        ?.data
        .items
        .where((po) => po.branchId == _branchId && po.status == PoStatus.draft)
        .firstOrNull;
    final recommended = {
      for (final r in recommendations?.items ?? const <Recommendation>[])
        r.skuId: r.recommendedOrderQty,
    };

    final cached = inventory.value;
    final Widget list;
    if (cached == null) {
      list = inventory.hasError
          ? ErrorState(
              error: inventory.error!,
              onRetry: () => ref.invalidate(inventoryProvider(_branchId)),
            )
          : const SkeletonList();
    } else {
      final items = cached.data.items;
      List<InventoryItem> group(Tone tone) =>
          items.where((i) => inventoryTone(i) == tone).toList()..sort(compareUrgency);
      final groups = [
        for (final tone in const [Tone.critical, Tone.low, Tone.expiry])
          if (group(tone).isNotEmpty) (tone, group(tone)),
      ];
      list = ListView(
        padding: const EdgeInsets.only(bottom: Space.s6),
        children: [
          if (cached.fromCache)
            StaleDataBanner(
              fetchedAt: cached.fetchedAt,
              onRetry: () => ref.invalidate(inventoryProvider(_branchId)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, 0),
            child: Row(
              children: [
                const Icon(Icons.date_range_outlined, size: 18, color: AppColors.textSecondary),
                const SizedBox(width: Space.s1),
                Text(
                  l10n.last28Days,
                  style: context.text.labelMedium?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          _StatStrip(
            stats: [
              _Stat(
                icon: Icons.remove_shopping_cart_outlined,
                label: l10n.stockoutRate,
                value: ops == null ? '—' : fmt.pct(ops.stockoutRatePct),
              ),
              _Stat(
                icon: Icons.delete_outline,
                label: l10n.wasteCost,
                value: ops == null ? '—' : fmt.idrCompact(ops.wasteCostIdr),
                semanticValue: ops == null ? null : fmt.idr(ops.wasteCostIdr),
              ),
              _Stat(
                icon: Icons.trending_down,
                label: l10n.lostSales,
                value: ops == null ? '—' : fmt.idrCompact(ops.estimatedLostSalesIdr),
                semanticValue: ops == null ? null : fmt.idr(ops.estimatedLostSalesIdr),
              ),
            ],
          ),
          if (groups.isEmpty)
            AppCard(
              margin: const EdgeInsets.fromLTRB(Space.s4, Space.s6, Space.s4, 0),
              child: EmptyState(
                icon: Icons.check_circle_outline,
                title: l10n.branchEmpty(widget.branch.name),
              ),
            )
          else
            for (final (tone, rows) in groups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.s4, Space.s6, Space.s4, Space.s2),
                child: Row(
                  children: [
                    IconTile.tone(tone, size: 32),
                    const SizedBox(width: Space.s2),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          '${toneLabel(l10n, tone)} · ${fmt.qty(rows.length)}',
                          style: context.text.titleMedium,
                        ),
                      ),
                    ),
                  ],
                ),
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
                        title: Text(item.name, style: context.text.titleSmall),
                        subtitle: Text(
                          [
                            '${l10n.onHand} ${fmt.qty(item.onHandQty)} ${item.unit}',
                            l10n.daysOfCover(fmt.decimal(item.daysOfCover)),
                            statusReasonLabel(l10n, item.statusReasonCode),
                          ].join(' · '),
                        ),
                        trailing: recommended[item.skuId] == null
                            ? const Icon(Icons.chevron_right)
                            : _RecommendedQty(
                                label: l10n.recommendedOrder,
                                value: l10n.units(fmt.qty(recommended[item.skuId]!), item.unit),
                              ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ForecastDetailScreen(
                              branchId: _branchId,
                              branchName: widget.branch.name,
                              skuId: item.skuId,
                              unit: item.unit,
                              categoryLabel: categoryLabel(context, item.category),
                            ),
                          ),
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
      appBar: AppBar(title: Text(widget.branch.name)),
      body: Column(
        children: [
          if (!online) OfflineReadOnlyBanner(fetchedAt: cached?.fetchedAt),
          Expanded(child: list),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        message: online ? null : Text(l10n.needsConnection, style: context.text.bodyMedium),
        children: [
          if (draft != null)
            FilledButton(
              onPressed: () => _openPo(draft.poId),
              child: Text(l10n.reviewDraft('${draft.poId}')),
            )
          else
            FilledButton(
              onPressed: online && !_creating ? _createDraft : null,
              child: Text(l10n.createDraft),
            ),
        ],
      ),
    );
  }
}

/// "Recommended" over the order quantity in a brand-tinted block at the end of a row.
class _RecommendedQty extends StatelessWidget {
  const _RecommendedQty({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: Space.s1),
    decoration: BoxDecoration(
      color: AppColors.brandSubtle,
      borderRadius: BorderRadius.circular(Radii.sm),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(label, style: context.text.labelSmall?.copyWith(color: AppColors.brandOnSubtle)),
        Text(
          value,
          style: context.text.labelLarge?.copyWith(
            color: AppColors.textPrimary,
            fontFeatures: tabularFigures,
          ),
        ),
      ],
    ),
  );
}

/// Manager screens are read-only offline: "Offline · showing data from 07:42".
class OfflineReadOnlyBanner extends StatelessWidget {
  const OfflineReadOnlyBanner({required this.fetchedAt, super.key});

  final DateTime? fetchedAt;

  @override
  Widget build(BuildContext context) => InlineBanner(
    tone: Tone.pending,
    icon: Icons.cloud_off_outlined,
    message: fetchedAt == null
        ? context.l10n.offlineBanner(0)
        : context.l10n.offlineReadOnly(context.fmt.dateTime(fetchedAt!)),
  );
}

class _Stat {
  const _Stat({required this.icon, required this.label, required this.value, this.semanticValue});

  final IconData icon;
  final String label;
  final String value;
  final String? semanticValue;
}

/// Three read-only 28-day figures in one card: side-by-side columns split by hairlines when
/// they fit, stacked label/value rows when the text scale makes the columns too narrow.
class _StatStrip extends StatelessWidget {
  const _StatStrip({required this.stats});

  final List<_Stat> stats;

  @override
  Widget build(BuildContext context) => AppCard(
    margin: const EdgeInsets.fromLTRB(Space.s4, Space.s3, Space.s4, 0),
    padding: const EdgeInsets.symmetric(vertical: Space.s4),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final column = constraints.maxWidth / stats.length - 2 * Space.s3;
        final fits = column >= MediaQuery.textScalerOf(context).scale(80);
        if (!fits) {
          return Column(
            children: [
              for (final (i, stat) in stats.indexed) ...[
                if (i > 0) const Divider(height: Space.s6, indent: Space.s4, endIndent: Space.s4),
                _StatRow(stat: stat),
              ],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            children: [
              for (final (i, stat) in stats.indexed) ...[
                if (i > 0) const VerticalDivider(width: 1, thickness: 1),
                Expanded(child: _StatColumn(stat: stat)),
              ],
            ],
          ),
        );
      },
    ),
  );
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.stat});

  final _Stat stat;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon: stat.icon, size: 32),
          const SizedBox(height: Space.s3),
          Semantics(
            label: stat.semanticValue,
            excludeSemantics: stat.semanticValue != null,
            child: Text(
              stat.value,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: NumericStyles.md,
            ),
          ),
          const SizedBox(height: Space.s1),
          Text(
            stat.label,
            style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    ),
  );
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.stat});

  final _Stat stat;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s4),
      child: Row(
        children: [
          IconTile(icon: stat.icon, size: 32),
          const SizedBox(width: Space.s3),
          Expanded(
            child: Text(
              stat.label,
              style: context.text.labelMedium?.copyWith(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: Space.s3),
          Semantics(
            label: stat.semanticValue,
            excludeSemantics: stat.semanticValue != null,
            child: Text(stat.value, style: NumericStyles.md),
          ),
        ],
      ),
    ),
  );
}
