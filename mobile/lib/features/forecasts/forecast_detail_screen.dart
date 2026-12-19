import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/models/recommendation.dart';
import 'package:parline/core/network/api_exception.dart';
import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/pill_segmented.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/core/widgets/status_badge.dart';
import 'package:parline/core/widgets/surfaces.dart';
import 'package:parline/features/forecasts/forecast_band_chart.dart';

/// S14: recommendation, band chart with a text summary and list view, and "Why this number?".
class ForecastDetailScreen extends ConsumerStatefulWidget {
  const ForecastDetailScreen({
    required this.branchId,
    required this.branchName,
    required this.skuId,
    required this.unit,
    required this.categoryLabel,
    super.key,
  });

  final String branchId;
  final String branchName;
  final String skuId;
  final String unit;
  final String categoryLabel;

  @override
  ConsumerState<ForecastDetailScreen> createState() => _ForecastDetailScreenState();
}

class _ForecastDetailScreenState extends ConsumerState<ForecastDetailScreen> {
  ForecastView _view = ForecastView.daily;
  bool _asList = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final key = (widget.branchId, widget.skuId);
    final detail = ref.watch(forecastDetailProvider(key));
    final cached = detail.value;
    final Widget body;
    if (cached == null) {
      final error = detail.error;
      body = error == null
          ? const SkeletonList(rows: 4, rowHeight: 120)
          : error is ApiException && error.code == 'FORECASTS_UNAVAILABLE'
          ? EmptyState(
              icon: Icons.hourglass_empty,
              title: l10n.forecastsNotReady,
              actionLabel: l10n.tryAgain,
              onAction: () => ref.invalidate(forecastDetailProvider(key)),
            )
          : ErrorState(error: error, onRetry: () => ref.invalidate(forecastDetailProvider(key)));
    } else {
      final response = cached.data;
      final rec = response.items.first;
      body = ListView(
        padding: const EdgeInsets.only(bottom: Space.s8),
        children: [
          if (cached.fromCache)
            StaleDataBanner(
              fetchedAt: cached.fetchedAt,
              onRetry: () => ref.invalidate(forecastDetailProvider(key)),
            ),
          _Header(rec: rec, branchName: widget.branchName, category: widget.categoryLabel),
          _RecommendationBlock(rec: rec, unit: widget.unit, horizon: response.horizonDays),
          AppCard(
            margin: const EdgeInsets.fromLTRB(Space.s4, Space.s4, Space.s4, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_summary(context, rec, response.horizonDays), style: context.text.bodyMedium),
                const SizedBox(height: Space.s3),
                PillSegmented<ForecastView>(
                  trackColor: AppColors.bgTertiary,
                  segments: [
                    PillSegment(value: ForecastView.daily, label: l10n.viewDaily),
                    PillSegment(value: ForecastView.cover, label: l10n.viewCover),
                  ],
                  selected: _view,
                  onChanged: (view) => setState(() => _view = view),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _asList = !_asList),
                    icon: Icon(_asList ? Icons.show_chart : Icons.list),
                    label: Text(_asList ? l10n.showChart : l10n.showAsList),
                  ),
                ),
                if (_asList)
                  _ForecastList(rec: rec, view: _view)
                else ...[
                  ForecastLegend(view: _view),
                  Semantics(
                    label: _summary(context, rec, response.horizonDays),
                    excludeSemantics: true,
                    child: Padding(
                      padding: const EdgeInsets.only(top: Space.s3),
                      child: SizedBox(
                        height: 240,
                        child: ForecastBandChart(rec: rec, view: _view),
                      ),
                    ),
                  ),
                  if (_view == ForecastView.cover)
                    Padding(
                      padding: const EdgeInsets.only(top: Space.s2),
                      child: Text(
                        l10n.coverBandNote,
                        style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
                      ),
                    ),
                ],
              ],
            ),
          ),
          _ExplainabilityCard(rec: rec, model: response.model),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.whyThisNumber)),
      body: body,
    );
  }

  String _summary(BuildContext context, Recommendation rec, int horizon) {
    final fmt = context.fmt;
    final daily = rec.daily ?? const <DailyQuantile>[];
    final firstWeek = daily.take(7).toList();
    final avg = firstWeek.isEmpty
        ? 0.0
        : firstWeek.fold<double>(0, (sum, d) => sum + d.quantiles.p50) / firstWeek.length;
    final cover = rec.onHandQty / (avg > 0.1 ? avg : 0.1);
    return context.l10n.chartSummary(
      '$horizon',
      fmt.decimal(rec.demand.p50, digits: 0),
      fmt.decimal(rec.demand.p10, digits: 0),
      fmt.decimal(rec.demand.p90, digits: 0),
      fmt.qty(rec.onHandQty),
      fmt.decimal(cover),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.rec, required this.branchName, required this.category});

  final Recommendation rec;
  final String branchName;
  final String category;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tone = statusTone(rec.inventoryStatus);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rec.name, style: context.text.headlineSmall),
          Text(
            [l10n.branchAndSku(branchName, rec.skuId), category].join(' · '),
            style: context.text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: Space.s2),
          Wrap(
            spacing: Space.s2,
            runSpacing: Space.s1,
            children: [
              StatusBadge(tone: tone, label: toneLabel(l10n, tone)),
              if (rec.explainability.wasteCapApplied)
                StatusBadge(tone: Tone.expiry, label: l10n.wasteCapApplied),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecommendationBlock extends StatelessWidget {
  const _RecommendationBlock({required this.rec, required this.unit, required this.horizon});

  final Recommendation rec;
  final String unit;
  final int horizon;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final covered = rec.recommendedOrderQty == 0;
    final white = context.text.bodyMedium?.copyWith(color: AppColors.textOnBrand);
    return HeroCard(
      margin: const EdgeInsets.fromLTRB(Space.s4, Space.s4, Space.s4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HeroHeader(title: l10n.recommendedOrder),
          const SizedBox(height: Space.s2),
          Text(
            covered ? l10n.noOrderNeeded : l10n.orderQty(fmt.qty(rec.recommendedOrderQty), unit),
            style: covered
                ? context.text.titleLarge?.copyWith(color: AppColors.textOnBrand)
                : NumericStyles.hero,
          ),
          const SizedBox(height: Space.s1),
          Text(
            l10n.likelyNeed(
              fmt.decimal(rec.demand.p10, digits: 0),
              fmt.decimal(rec.demand.p90, digits: 0),
              '$horizon',
            ),
            style: white,
          ),
          const SizedBox(height: Space.s3),
          const Divider(height: 1, color: Color(0x4DFFFFFF)),
          const SizedBox(height: Space.s3),
          Semantics(
            label: l10n.costLine(
              fmt.idr(rec.expectedStockoutCostIdr),
              fmt.idr(rec.expectedWasteCostIdr),
            ),
            excludeSemantics: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.payments_outlined, size: 18, color: AppColors.textOnBrand),
                const SizedBox(width: Space.s2),
                Expanded(
                  child: Text(
                    l10n.costLine(
                      fmt.idrCompact(rec.expectedStockoutCostIdr),
                      fmt.idrCompact(rec.expectedWasteCostIdr),
                    ),
                    style: context.text.labelMedium?.copyWith(
                      color: AppColors.textOnBrand,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ForecastList extends StatelessWidget {
  const _ForecastList({required this.rec, required this.view});

  final Recommendation rec;
  final ForecastView view;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final points = view == ForecastView.daily ? dailyPoints(rec) : coverPoints(rec);
    return Column(
      children: [
        for (final p in points.reversed)
          ListTile(
            dense: true,
            title: Text(fmt.date(p.date)),
            subtitle: p.p50 == null
                ? Text(
                    [
                      '${l10n.legendActual}: ${fmt.qty(p.actual ?? 0)}',
                      if (p.soldOut) l10n.legendSoldOut,
                    ].join(' · '),
                  )
                : Text(
                    '${l10n.legendP50}: ${fmt.decimal(p.p50!)} · '
                    '${l10n.legendRange}: ${fmt.decimal(p.p10!)}–${fmt.decimal(p.p90!)}',
                  ),
          ),
      ],
    );
  }
}

class _ExplainabilityCard extends StatelessWidget {
  const _ExplainabilityCard({required this.rec, required this.model});

  final Recommendation rec;
  final ModelInfo model;

  IconData _icon(String code) => switch (code) {
    'WASTE_CAP' => Icons.hourglass_bottom_outlined,
    'MOQ_ROUNDING' || 'MOQ_ROUNDING_UP' || 'MOQ_ROUNDING_DOWN' => Icons.straighten,
    'ON_HAND_COVERS' => Icons.inventory_2_outlined,
    'PAYDAY_WINDOW' || 'HOLIDAY_WINDOW' => Icons.event_outlined,
    'RECENT_STOCKOUTS' => Icons.remove_shopping_cart_outlined,
    'TREND_UP' => Icons.trending_up,
    'TREND_DOWN' => Icons.trending_down,
    _ => Icons.insights_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final coverage = model.backtestCoverageP90Pct;
    return AppCard(
      margin: const EdgeInsets.fromLTRB(Space.s4, Space.s4, Space.s4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(l10n.whyThisNumber, style: context.text.titleMedium)),
          const SizedBox(height: Space.s3),
          for (final reason in rec.explainability.topReasons.take(3))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s1 + 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconTile(icon: _icon(reason.code), size: 36),
                  const SizedBox(width: Space.s3),
                  Expanded(child: Text(reason.message, style: context.text.bodyMedium)),
                ],
              ),
            ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(l10n.howCalculated),
            expandedAlignment: Alignment.topLeft,
            children: [Text(l10n.howCalculatedBody, style: context.text.bodyMedium)],
          ),
          Text(
            coverage == null
                ? l10n.coverageUnavailable
                : l10n.coverageFootnote(context.fmt.pct(coverage)),
            style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
