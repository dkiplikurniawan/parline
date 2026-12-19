import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:parline/core/format.dart';
import 'package:parline/core/models/recommendation.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';

enum ForecastView { daily, cover }

/// One row of the chart's data, shared by the chart, its tooltip and the list view.
class ForecastPoint {
  const ForecastPoint({
    required this.date,
    this.actual,
    this.soldOut = false,
    this.p10,
    this.p50,
    this.p90,
  });

  final DateTime date;
  final int? actual;
  final bool soldOut;
  final double? p10;
  final double? p50;
  final double? p90;
}

/// History (actual sales) followed by the daily forecast from the business date.
List<ForecastPoint> dailyPoints(Recommendation rec) => [
  for (final h in rec.history ?? const <HistoryPoint>[])
    ForecastPoint(date: h.date, actual: h.observedSalesQty, soldOut: h.stockout),
  for (final d in rec.daily ?? const <DailyQuantile>[])
    ForecastPoint(date: d.date, p10: d.quantiles.p10, p50: d.quantiles.p50, p90: d.quantiles.p90),
];

/// Cumulative demand from today. Summed daily p10/p90 are wider than the window range the
/// order uses (`demand`), so this view illustrates timing, not the order quantity.
List<ForecastPoint> coverPoints(Recommendation rec) {
  var p10 = 0.0;
  var p50 = 0.0;
  var p90 = 0.0;
  return [
    for (final d in rec.daily ?? const <DailyQuantile>[])
      ForecastPoint(
        date: d.date,
        p10: p10 += d.quantiles.p10,
        p50: p50 += d.quantiles.p50,
        p90: p90 += d.quantiles.p90,
      ),
  ];
}

/// First day the cumulative p50 reaches the stock on hand, or null if it lasts the horizon.
DateTime? runOutDate(Recommendation rec) {
  for (final point in coverPoints(rec)) {
    if (point.p50! >= rec.onHandQty) return point.date;
  }
  return null;
}

/// UX_SPEC §10.1 ForecastBandChart: daily demand or stock cover; never mixed units on one axis.
class ForecastBandChart extends StatelessWidget {
  const ForecastBandChart({required this.rec, required this.view, super.key});

  final Recommendation rec;
  final ForecastView view;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final points = view == ForecastView.daily ? dailyPoints(rec) : coverPoints(rec);
    if (points.isEmpty) return const SizedBox.shrink();
    final todayIndex = points.indexWhere((p) => p.p50 != null);
    final band = AppColors.chartSeries1.withValues(alpha: 0.12);
    FlSpot spot(int i, double? y) => y == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), y);
    LineChartBarData line(
      List<FlSpot> spots, {
      Color color = Colors.transparent,
      double width = 0,
      List<int>? dash,
      FlDotData dots = const FlDotData(show: false),
    }) => LineChartBarData(
      spots: spots,
      color: color,
      barWidth: width,
      dashArray: dash,
      dotData: dots,
    );

    final p10 = [for (var i = 0; i < points.length; i++) spot(i, points[i].p10)];
    final p90 = [for (var i = 0; i < points.length; i++) spot(i, points[i].p90)];
    final p50 = [for (var i = 0; i < points.length; i++) spot(i, points[i].p50)];
    final actual = [for (var i = 0; i < points.length; i++) spot(i, points[i].actual?.toDouble())];
    final maxValue = [
      for (final p in points) ...[p.p90 ?? 0, (p.actual ?? 0).toDouble()],
      if (view == ForecastView.cover) (rec.onHandQty + rec.onOrderQty).toDouble(),
    ].reduce(math.max);
    final maxY = math.max(1, maxValue * 1.15).toDouble();
    final runOut = view == ForecastView.cover ? runOutDate(rec) : null;
    final runOutIndex = runOut == null ? -1 : points.indexWhere((p) => p.date == runOut);
    final axisStyle = context.text.labelSmall?.copyWith(
      color: AppColors.textSecondary,
      fontFeatures: tabularFigures,
    );
    final labelStyle = context.text.labelSmall?.copyWith(color: AppColors.textSecondary);
    final step = math.max(1, (points.length / 4).ceil());

    final bars = [
      line(p10),
      line(p90),
      line(p50, color: AppColors.chartSeries1, width: 2),
      if (view == ForecastView.daily)
        line(
          actual,
          color: AppColors.chartActual,
          width: 2,
          dots: FlDotData(
            checkToShowDot: (spot, _) => points[spot.x.toInt()].soldOut,
            getDotPainter: (_, _, _, _) => FlDotCirclePainter(
              radius: 4,
              color: AppColors.bgPrimary,
              strokeWidth: 2,
              strokeColor: AppColors.chartActual,
            ),
          ),
        ),
    ];

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxY,
        minX: 0,
        maxX: (points.length - 1).toDouble(),
        lineBarsData: bars,
        betweenBarsData: [BetweenBarsData(fromIndex: 0, toIndex: 1, color: band)],
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.chartGrid, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                child: Text(fmt.qty(value), style: axisStyle),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: step.toDouble(),
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index < 0 || index >= points.length || value != index.toDouble()) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  child: Text(fmt.shortDate(points[index].date), style: axisStyle),
                );
              },
            ),
          ),
        ),
        extraLinesData: ExtraLinesData(
          verticalLines: [
            if (view == ForecastView.daily && todayIndex > 0)
              VerticalLine(
                x: todayIndex.toDouble(),
                color: AppColors.chartReference,
                strokeWidth: 1,
                label: VerticalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  style: labelStyle,
                  labelResolver: (_) => l10n.today,
                ),
              ),
            if (runOutIndex >= 0)
              VerticalLine(
                x: runOutIndex.toDouble(),
                color: AppColors.chartReference,
                strokeWidth: 1,
                dashArray: const [2, 3],
                label: VerticalLineLabel(
                  show: true,
                  alignment: Alignment.topLeft,
                  style: labelStyle,
                  labelResolver: (_) => l10n.runsOut(fmt.date(runOut!)),
                ),
              ),
          ],
          horizontalLines: [
            if (view == ForecastView.cover) ...[
              HorizontalLine(
                y: rec.onHandQty.toDouble(),
                color: AppColors.chartReference,
                strokeWidth: 1.5,
                dashArray: const [6, 4],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  style: labelStyle,
                  labelResolver: (_) => l10n.onHandLine(fmt.qty(rec.onHandQty)),
                ),
              ),
              if (rec.onOrderQty > 0)
                HorizontalLine(
                  y: (rec.onHandQty + rec.onOrderQty).toDouble(),
                  color: AppColors.borderStrong,
                  strokeWidth: 1,
                  dashArray: const [3, 4],
                  label: HorizontalLineLabel(
                    show: true,
                    alignment: Alignment.topRight,
                    style: labelStyle,
                    labelResolver: (_) =>
                        l10n.onHandPlusOrder(fmt.qty(rec.onHandQty + rec.onOrderQty)),
                  ),
                ),
            ],
          ],
        ),
        lineTouchData: LineTouchData(
          touchSpotThreshold: 24,
          getTouchedSpotIndicator: (bar, indexes) => [
            for (final _ in indexes)
              const TouchedSpotIndicatorData(
                FlLine(color: AppColors.chartReference, strokeWidth: 1),
                FlDotData(show: false),
              ),
          ],
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            maxContentWidth: 200,
            getTooltipColor: (_) => AppColors.textPrimary,
            getTooltipItems: (spots) {
              final shown = <int>{};
              return [
                for (final s in spots)
                  if (shown.add(s.x.toInt())) _tooltip(context, fmt, points[s.x.toInt()]) else null,
              ];
            },
          ),
        ),
      ),
    );
  }

  LineTooltipItem _tooltip(BuildContext context, Formats fmt, ForecastPoint p) {
    final l10n = context.l10n;
    final lines = [
      fmt.date(p.date),
      if (p.actual != null) '${l10n.legendActual}: ${fmt.qty(p.actual!)}',
      if (p.soldOut) l10n.legendSoldOut,
      if (p.p50 != null) '${l10n.legendP50}: ${fmt.decimal(p.p50!)}',
      if (p.p10 != null && p.p90 != null)
        '${l10n.legendRange}: ${fmt.decimal(p.p10!)}–${fmt.decimal(p.p90!)}',
    ];
    return LineTooltipItem(
      lines.join('\n'),
      const TextStyle(color: AppColors.textOnBrand, fontSize: 12, fontFeatures: tabularFigures),
      textAlign: TextAlign.left,
    );
  }
}

/// Legend above the plot (≥ 2 series); swatches are shapes, labels use text tokens.
class ForecastLegend extends StatelessWidget {
  const ForecastLegend({required this.view, super.key});

  final ForecastView view;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget entry(Widget swatch, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        swatch,
        const SizedBox(width: Space.s1),
        Flexible(
          child: Text(
            label,
            style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
    Widget lineSwatch(Color color) => Container(width: 16, height: 2, color: color);
    final rangeSwatch = Container(
      width: 16,
      height: 10,
      color: AppColors.chartSeries1.withValues(alpha: 0.12),
    );
    return Wrap(
      spacing: Space.s3,
      runSpacing: Space.s1,
      children: view == ForecastView.daily
          ? [
              entry(lineSwatch(AppColors.chartActual), l10n.legendActual),
              entry(
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.chartActual, width: 2),
                  ),
                ),
                l10n.legendSoldOut,
              ),
              entry(lineSwatch(AppColors.chartSeries1), l10n.legendP50),
              entry(rangeSwatch, l10n.legendRange),
            ]
          : [
              entry(lineSwatch(AppColors.chartSeries1), l10n.cumulativeDemand),
              entry(rangeSwatch, l10n.legendRange),
              entry(lineSwatch(AppColors.chartReference), l10n.onHand),
            ],
    );
  }
}
