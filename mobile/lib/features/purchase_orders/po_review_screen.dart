import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/models/branch.dart';
import 'package:parline/core/models/purchase_order.dart';
import 'package:parline/core/network/api_exception.dart';
import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/bottom_action_bar.dart';
import 'package:parline/core/widgets/qty_input.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/core/widgets/status_badge.dart';
import 'package:parline/core/widgets/surfaces.dart';
import 'package:parline/features/purchase_orders/reason_sheet.dart';

/// S16: line items with recommended qty and range; approve, modify (with reason) or reject.
/// Decisions need a connection: they are never queued offline (API_CONTRACT §3.10).
class PoReviewScreen extends ConsumerStatefulWidget {
  const PoReviewScreen({required this.poId, super.key});

  final int poId;

  @override
  ConsumerState<PoReviewScreen> createState() => _PoReviewScreenState();
}

class _PoReviewScreenState extends ConsumerState<PoReviewScreen> {
  final Map<int, TextEditingController> _edits = {};
  bool _deciding = false;

  @override
  void dispose() {
    for (final controller in _edits.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(PurchaseOrderItem item) => _edits.putIfAbsent(
    item.poItemId,
    () => TextEditingController(text: '${item.recommendedQty}'),
  );

  Map<int, int> _changes(PurchaseOrderDetail po) => {
    for (final item in po.items)
      if (parseQty(_controller(item).text) case final qty?)
        if (qty != item.recommendedQty) item.poItemId: qty,
  };

  bool _hasInvalid(PurchaseOrderDetail po) =>
      po.items.any((item) => parseQty(_controller(item).text) == null);

  void _discard(PurchaseOrderDetail po) {
    setState(() {
      for (final item in po.items) {
        _controller(item).text = '${item.recommendedQty}';
      }
    });
  }

  Future<void> _decide(PurchaseOrderDetail po, DecisionRequest request) async {
    final l10n = context.l10n;
    setState(() => _deciding = true);
    try {
      final result = await ref.read(apiProvider).decide(po.summary.poId, request);
      // Approved quantities are now on order: stock, risk and recommendations all change.
      ref
        ..invalidate(purchaseOrdersProvider)
        ..invalidate(purchaseOrderProvider(po.summary.poId))
        ..invalidate(branchesProvider)
        ..invalidate(inventoryProvider)
        ..invalidate(recommendationsProvider)
        ..invalidate(forecastDetailProvider);
      if (!mounted) return;
      context.showSnack(switch (request.decision) {
        'reject' => l10n.rejectedSnack,
        'modify' => l10n.modifiedSnack,
        _ => l10n.approvedSnack,
      });
      if (result.warnings.isNotEmpty) {
        final names = {for (final i in result.items) i.poItemId: i.name};
        await showDialog<void>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(l10n.wasteCapApplied),
            content: Text(
              [for (final w in result.warnings) '${names[w.poItemId] ?? ''}: ${w.message}']
                  .join('\n\n'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialog).pop(),
                child: Text(MaterialLocalizations.of(dialog).okButtonLabel),
              ),
            ],
          ),
        );
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.code == 'PO_NOT_DRAFT') {
        ref
          ..invalidate(purchaseOrderProvider(po.summary.poId))
          ..invalidate(purchaseOrdersProvider);
        context.showSnack(l10n.alreadyDecided);
      } else if (error.code == 'OVERRIDE_REASON_REQUIRED') {
        context.showSnack(l10n.reasonRequired);
      } else {
        context.showSnack(error.message);
      }
    } on NetworkException catch (error) {
      if (mounted) context.showSnack(errorText(l10n, error));
    } finally {
      if (mounted) setState(() => _deciding = false);
    }
  }

  Future<void> _approve(PurchaseOrderDetail po) =>
      _decide(po, const DecisionRequest(decision: 'approve'));

  Future<void> _reject(PurchaseOrderDetail po) async {
    final reason = await showReasonSheet(context, ReasonMode.reject);
    if (reason != null && mounted) {
      await _decide(po, DecisionRequest(decision: 'reject', overrideReason: reason));
    }
  }

  Future<void> _modify(PurchaseOrderDetail po) async {
    final changes = _changes(po);
    final reason = await showReasonSheet(context, ReasonMode.modify, changes: changes.length);
    if (reason != null && mounted) {
      await _decide(
        po,
        DecisionRequest(
          decision: 'modify',
          overrideReason: reason,
          items: [
            for (final MapEntry(key: id, value: qty) in changes.entries)
              DecisionItemChange(poItemId: id, approvedQty: qty),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detail = ref.watch(purchaseOrderProvider(widget.poId));
    final online = ref.watch(isOnlineProvider);
    final names = {
      for (final b in ref.watch(branchesProvider).value?.data.items ?? const <BranchSummary>[])
        b.branchId: b.name,
    };
    final cached = detail.value;
    if (cached == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.poTitle('${widget.poId}'))),
        body: detail.hasError
            ? ErrorState(
                error: detail.error!,
                onRetry: () => ref.invalidate(purchaseOrderProvider(widget.poId)),
              )
            : const SkeletonList(rowHeight: 96),
      );
    }
    final po = cached.data;
    final summary = po.summary;
    final isDraft = summary.status == PoStatus.draft;
    final changes = isDraft ? _changes(po) : const <int, int>{};
    final invalid = isDraft && _hasInvalid(po);
    final fmt = context.fmt;
    final (tone, statusLabel) = poStatusBadge(l10n, summary.status);
    final canDecide = online && !_deciding && !invalid;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.poTitle('${summary.poId}'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Space.s6),
        children: [
          if (cached.fromCache)
            StaleDataBanner(
              fetchedAt: cached.fetchedAt,
              onRetry: () => ref.invalidate(purchaseOrderProvider(widget.poId)),
            ),
          AppCard(
            margin: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const IconTile(icon: Icons.storefront_outlined, size: 44),
                    const SizedBox(width: Space.s3),
                    Expanded(
                      child: Text(
                        l10n.poHeader(
                          names[summary.branchId] ?? summary.branchId,
                          '${summary.horizonDays}',
                          fmt.decimal(summary.serviceLevel, digits: 2),
                        ),
                        style: context.text.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s3),
                Text(
                  l10n.createdBy(summary.createdBy, fmt.dateTime(summary.createdAt)),
                  style: context.text.bodyMedium?.copyWith(color: AppColors.textSecondary),
                ),
                if (summary.decidedBy != null && summary.decidedAt != null)
                  Text(
                    l10n.decidedBy(summary.decidedBy!, fmt.dateTime(summary.decidedAt!)),
                    style: context.text.bodyMedium?.copyWith(color: AppColors.textSecondary),
                  ),
                if (po.decisionReason != null)
                  Text(l10n.decisionReason(po.decisionReason!), style: context.text.bodyMedium),
                const SizedBox(height: Space.s3),
                const Divider(height: 1),
                const SizedBox(height: Space.s3),
                Wrap(
                  spacing: Space.s2,
                  runSpacing: Space.s1,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(tone: tone, label: statusLabel),
                    Text(
                      [
                        l10n.poItems(summary.itemCount),
                        l10n.poValue(fmt.idrCompact(summary.totalRecommendedValueIdr)),
                      ].join(' · '),
                      style: context.text.labelMedium?.copyWith(fontFeatures: tabularFigures),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SectionHeader(title: l10n.poItems(summary.itemCount)),
          for (final item in po.items)
            AppCard(
              margin: const EdgeInsets.fromLTRB(Space.s4, 0, Space.s4, Space.s3),
              child: _LineItem(
                item: item,
                editable: isDraft,
                controller: isDraft ? _controller(item) : null,
                onChanged: () => setState(() {}),
              ),
            ),
        ],
      ),
      bottomNavigationBar: isDraft
          ? BottomActionBar(
              message: online ? null : Text(l10n.decisionsOffline, style: context.text.bodyMedium),
              children: changes.isEmpty
                  ? [
                      FilledButton(
                        onPressed: canDecide ? () => _approve(po) : null,
                        child: Text(l10n.approveOrder),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: AppColors.dangerSolid),
                        onPressed: canDecide ? () => _reject(po) : null,
                        child: Text(l10n.reject),
                      ),
                    ]
                  : [
                      FilledButton(
                        onPressed: canDecide ? () => _modify(po) : null,
                        child: Text(l10n.saveChanges(changes.length)),
                      ),
                      TextButton(
                        onPressed: _deciding ? null : () => _discard(po),
                        child: Text(l10n.discard),
                      ),
                    ],
            )
          : null,
    );
  }
}

class _LineItem extends StatelessWidget {
  const _LineItem({
    required this.item,
    required this.editable,
    required this.controller,
    required this.onChanged,
  });

  final PurchaseOrderItem item;
  final bool editable;
  final TextEditingController? controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final qty = controller == null ? null : parseQty(controller!.text);
    final changed = editable && qty != null && qty != item.recommendedQty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.name, style: context.text.titleSmall),
        Text(
          [
            item.skuId,
            l10n.likelyRange(
              fmt.decimal(item.demand.p10, digits: 0),
              fmt.decimal(item.demand.p90, digits: 0),
            ),
            '${l10n.onHand} ${fmt.qty(item.onHandAtDraft)}',
          ].join(' · '),
          style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
        ),
        if (item.wasteCapApplied || changed)
          Padding(
            padding: const EdgeInsets.only(top: Space.s1),
            child: Wrap(
              spacing: Space.s2,
              runSpacing: Space.s1,
              children: [
                if (item.wasteCapApplied)
                  StatusBadge(tone: Tone.expiry, label: l10n.wasteCapApplied),
                if (changed)
                  StatusBadge(
                    tone: Tone.conflict,
                    label: l10n.changedFrom(fmt.qty(item.recommendedQty)),
                  ),
              ],
            ),
          ),
        const SizedBox(height: Space.s2),
        if (editable)
          QtyInput(
            controller: controller!,
            compact: true,
            label: l10n.recommendedOrder,
            errorText: qty == null ? l10n.qtyInvalid : null,
            onChanged: (_) => onChanged(),
          )
        else
          Text(
            item.approvedQty == null
                ? '${l10n.recommendedOrder}: ${fmt.qty(item.recommendedQty)}'
                : l10n.approvedQtyLine(fmt.qty(item.approvedQty!), fmt.qty(item.recommendedQty)),
            style: NumericStyles.md,
          ),
        if (item.overrideReason != null)
          Text(
            l10n.decisionReason(item.overrideReason!),
            style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
          ),
      ],
    );
  }
}
