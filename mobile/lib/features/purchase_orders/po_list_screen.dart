import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/models/branch.dart';
import 'package:parline/core/models/purchase_order.dart';
import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/pill_segmented.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/core/widgets/status_badge.dart';
import 'package:parline/core/widgets/surfaces.dart';
import 'package:parline/features/purchase_orders/po_review_screen.dart';

enum _OrdersTab { drafts, decided }

/// S15: drafts first, then decided orders.
class PoListScreen extends ConsumerStatefulWidget {
  const PoListScreen({super.key});

  @override
  ConsumerState<PoListScreen> createState() => _PoListScreenState();
}

class _PoListScreenState extends ConsumerState<PoListScreen> {
  _OrdersTab _tab = _OrdersTab.drafts;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final orders = ref.watch(purchaseOrdersProvider);
    final names = {
      for (final b in ref.watch(branchesProvider).value?.data.items ?? const <BranchSummary>[])
        b.branchId: b.name,
    };
    final cached = orders.value;
    if (cached == null) {
      return orders.hasError
          ? ErrorState(error: orders.error!, onRetry: () => ref.invalidate(purchaseOrdersProvider))
          : const SkeletonList();
    }
    final drafts = cached.data.items.where((po) => po.status == PoStatus.draft).toList();
    final decided = cached.data.items.where((po) => po.status != PoStatus.draft).toList();
    final (items, empty) = switch (_tab) {
      _OrdersTab.drafts => (drafts, l10n.ordersEmpty),
      _OrdersTab.decided => (decided, l10n.ordersDecidedEmpty),
    };
    return Column(
      children: [
        if (cached.fromCache)
          StaleDataBanner(
            fetchedAt: cached.fetchedAt,
            onRetry: () => ref.invalidate(purchaseOrdersProvider),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, Space.s2),
          child: PillSegmented<_OrdersTab>(
            segments: [
              PillSegment(
                value: _OrdersTab.drafts,
                label: l10n.ordersDrafts(drafts.length),
                icon: Icons.edit_note_outlined,
              ),
              PillSegment(
                value: _OrdersTab.decided,
                label: l10n.ordersDecided,
                icon: Icons.task_alt_outlined,
              ),
            ],
            selected: _tab,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(purchaseOrdersProvider);
              await ref.read(purchaseOrdersProvider.future);
            },
            child: items.isEmpty
                ? ListView(
                    children: [
                      SizedBox(
                        height: 320,
                        child: EmptyState(icon: Icons.inbox_outlined, title: empty),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, Space.s6),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: Space.s3),
                    itemBuilder: (context, index) =>
                        _PoCard(po: items[index], branchName: names[items[index].branchId]),
                  ),
          ),
        ),
      ],
    );
  }
}

class _PoCard extends StatelessWidget {
  const _PoCard({required this.po, required this.branchName});

  final PurchaseOrderSummary po;
  final String? branchName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final (tone, label) = poStatusBadge(l10n, po.status);
    return AppCard(
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => PoReviewScreen(poId: po.poId))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconTile(icon: Icons.receipt_long_outlined, size: 44),
          const SizedBox(width: Space.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.poTitle('${po.poId}')} · ${branchName ?? po.branchId}',
                  style: context.text.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  [l10n.poItems(po.itemCount), fmt.dateTime(po.createdAt)].join(' · '),
                  style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: Space.s2),
                StatusBadge(tone: tone, label: label),
              ],
            ),
          ),
          const SizedBox(width: Space.s2),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Semantics(
                label: l10n.poValue(fmt.idr(po.totalRecommendedValueIdr)),
                excludeSemantics: true,
                child: Text(fmt.idrCompact(po.totalRecommendedValueIdr), style: NumericStyles.md),
              ),
              const SizedBox(height: Space.s1),
              const Icon(Icons.chevron_right, color: AppColors.textTertiary),
            ],
          ),
        ],
      ),
    );
  }
}
