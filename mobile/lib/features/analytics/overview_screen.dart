import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/models/branch.dart';
import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/core/widgets/status_badge.dart';
import 'package:parline/core/widgets/surfaces.dart';
import 'package:parline/features/forecasts/branch_detail_screen.dart';

/// S12: branches ordered by money at risk (server order), with per-status counts.
class OverviewScreen extends ConsumerWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final branches = ref.watch(branchesProvider);
    final cached = branches.value;
    if (cached == null) {
      return branches.hasError
          ? ErrorState(error: branches.error!, onRetry: () => ref.invalidate(branchesProvider))
          : const SkeletonList(rows: 5, rowHeight: 120);
    }
    final items = cached.data.items;
    final total = items.fold<int>(0, (sum, b) => sum + b.moneyAtRisk);
    final drafts = items.fold<int>(0, (sum, b) => sum + b.openPoDrafts);
    final critical = items.fold<int>(0, (sum, b) => sum + b.critical);
    final hasExceptions = items.any((b) => b.critical + b.low + b.overstock > 0);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(branchesProvider);
        await ref.read(branchesProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: Space.s6),
        children: [
          const DisclosureBanner(),
          if (cached.fromCache)
            StaleDataBanner(
              fetchedAt: cached.fetchedAt,
              onRetry: () => ref.invalidate(branchesProvider),
            ),
          HeroCard(
            margin: const EdgeInsets.fromLTRB(Space.s4, Space.s3, Space.s4, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HeroHeader(
                  title: l10n.moneyAtRisk,
                  chip: HeroChip(
                    icon: Icons.event_outlined,
                    label: l10n.asOfDate(fmt.date(cached.data.asOf)),
                  ),
                ),
                const SizedBox(height: Space.s3),
                Semantics(
                  label: l10n.overviewSummary(fmt.idr(total), items.length),
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fmt.idrCompact(total), style: NumericStyles.hero),
                      Text(
                        l10n.riskAcrossBranches(items.length),
                        style: context.text.bodyMedium?.copyWith(color: AppColors.textOnBrand),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.s4),
                Wrap(
                  spacing: Space.s2,
                  runSpacing: Space.s2,
                  children: [
                    HeroChip(icon: Icons.receipt_long_outlined, label: l10n.draftsToReview(drafts)),
                    HeroChip(icon: Icons.error_outline, label: l10n.criticalItems(critical)),
                  ],
                ),
              ],
            ),
          ),
          SectionHeader(title: l10n.branchesTitle),
          if (!hasExceptions)
            AppCard(
              margin: const EdgeInsets.symmetric(horizontal: Space.s4),
              child: EmptyState(icon: Icons.check_circle_outline, title: l10n.overviewEmpty),
            )
          else
            for (final branch in items)
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.s4, 0, Space.s4, Space.s3),
                child: _BranchCard(branch: branch),
              ),
        ],
      ),
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({required this.branch});

  final BranchSummary branch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final (tone, risk) = switch (branch.primaryRisk) {
      PrimaryRisk.stockout => (Tone.critical, l10n.riskStockout),
      PrimaryRisk.expiry => (Tone.expiry, l10n.statusExpiry),
      PrimaryRisk.none => (Tone.healthy, l10n.riskNone),
    };
    final secondary = context.text.labelSmall?.copyWith(color: AppColors.textSecondary);
    Widget count(Tone tone, int value, String label) {
      final style = StatusTones.of(tone);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.bgSecondary,
          borderRadius: BorderRadius.circular(Radii.sm),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(style.icon, size: 16, color: style.foreground),
            const SizedBox(width: Space.s1),
            Flexible(
              child: Text(
                '${fmt.qty(value)} $label',
                style: context.text.labelMedium?.copyWith(fontFeatures: tabularFigures),
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => BranchDetailScreen(branch: branch))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconTile(icon: Icons.storefront_outlined, size: 44),
              const SizedBox(width: Space.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(branch.name, style: context.text.titleMedium),
                    Text('${branch.branchId} · ${branch.cityLabel}', style: secondary),
                  ],
                ),
              ),
              const SizedBox(width: Space.s2),
              StatusBadge(tone: tone, label: risk),
            ],
          ),
          const SizedBox(height: Space.s4),
          Text(l10n.moneyAtRisk, style: secondary),
          Semantics(
            label: fmt.idr(branch.moneyAtRisk),
            excludeSemantics: true,
            child: Text(fmt.idrCompact(branch.moneyAtRisk), style: NumericStyles.lg),
          ),
          const SizedBox(height: Space.s3),
          Wrap(
            spacing: Space.s2,
            runSpacing: Space.s2,
            children: [
              count(Tone.critical, branch.critical, l10n.statusCritical),
              count(Tone.low, branch.low, l10n.statusLow),
              count(Tone.overstock, branch.overstock, l10n.statusOverstock),
              count(Tone.expiry, branch.expiringSoonSkus, l10n.kpiExpiring),
            ],
          ),
          const SizedBox(height: Space.s3),
          const Divider(height: 1),
          const SizedBox(height: Space.s3),
          Row(
            children: [
              const Icon(Icons.receipt_long_outlined, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: Space.s1),
              Expanded(
                child: Text(
                  [
                    l10n.openDrafts(branch.openPoDrafts),
                    if (branch.lastCountAt != null)
                      l10n.lastCount(fmt.dateTime(branch.lastCountAt!))
                    else
                      l10n.noCountYet,
                  ].join(' · '),
                  style: secondary,
                ),
              ),
              const Icon(Icons.chevron_right, size: 20, color: AppColors.textTertiary),
            ],
          ),
        ],
      ),
    );
  }
}
