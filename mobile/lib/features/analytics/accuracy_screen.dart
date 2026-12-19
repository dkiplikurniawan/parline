import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/models/analytics.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/core/widgets/surfaces.dart';

/// Fixed logical order of UX_SPEC §10.2, from simplest baseline to the calibrated model.
const methodOrder = [
  'seasonal_naive',
  'auto_ets',
  'lgbm_quantile_raw',
  'lgbm_error_buffer',
  'lgbm_conformal',
];

String methodLabel(BuildContext context, String model) {
  final l10n = context.l10n;
  return switch (model) {
    'seasonal_naive' => l10n.methodSeasonalNaive,
    'auto_ets' => l10n.methodAutoEts,
    'lgbm_quantile_raw' => l10n.methodLgbmRaw,
    'lgbm_error_buffer' => l10n.methodLgbmBuffer,
    'lgbm_conformal' => l10n.methodLgbmConformal,
    _ => model,
  };
}

List<ModelAccuracy> orderedModels(List<ModelAccuracy> models) {
  int rank(ModelAccuracy m) {
    final index = methodOrder.indexOf(m.modelName);
    return index == -1 ? methodOrder.length : index;
  }

  return [...models]..sort((a, b) => rank(a).compareTo(rank(b)));
}

/// S18: backtest p90 coverage per method against the 90 % target, plus the metrics table.
/// Every number comes from metrics.json via `GET /analytics/kpis`.
class AccuracyScreen extends ConsumerWidget {
  const AccuracyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final kpis = ref.watch(kpisProvider(null));
    final cached = kpis.value;
    if (cached == null) {
      return kpis.hasError
          ? ErrorState(error: kpis.error!, onRetry: () => ref.invalidate(kpisProvider(null)))
          : const SkeletonList(rows: 5);
    }
    final accuracy = cached.data.modelAccuracy;
    if (!cached.data.modelAccuracyAvailable || accuracy == null) {
      return EmptyState(icon: Icons.query_stats_outlined, title: l10n.metricsUnavailable);
    }
    final models = orderedModels(accuracy.models);
    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, Space.s8),
      children: [
        if (cached.fromCache)
          StaleDataBanner(
            fetchedAt: cached.fetchedAt,
            onRetry: () => ref.invalidate(kpisProvider(null)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, 0),
          child: Text(
            l10n.accuracyIntro,
            style: context.text.bodyLarge?.copyWith(color: AppColors.textSecondary),
          ),
        ),
        _Section(
          title: l10n.coverageTitle,
          child: CoverageBars(models: models),
        ),
        _Section(
          title: l10n.metricsTable,
          child: _MetricsTable(models: models),
        ),
        _Section(
          title: l10n.backtestDesign,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.evaluatedOnSimulated, style: context.text.bodyMedium),
              const SizedBox(height: Space.s1),
              Text(l10n.metricsSource, style: context.text.bodyMedium),
              Text(
                '${l10n.sourceLabel}: ${accuracy.source} · ${l10n.generatedAt(accuracy.generatedAt)}',
                style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        _Section(
          title: l10n.whyCalibration,
          child: Text(l10n.whyCalibrationBody, style: context.text.bodyMedium),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
    margin: const EdgeInsets.fromLTRB(Space.s4, Space.s4, Space.s4, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(title, style: context.text.titleMedium)),
        const SizedBox(height: Space.s4),
        child,
      ],
    ),
  );
}

/// Horizontal single-hue bars on a 0–100 % track, the value right after the track (clear of
/// the dashed 90 % target line, which every method sits close to).
class CoverageBars extends StatelessWidget {
  const CoverageBars({required this.models, super.key});

  final List<ModelAccuracy> models;

  static const target = 90.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final labelStyle = context.text.labelMedium;
    final valueStyle = context.text.labelMedium?.copyWith(fontFeatures: tabularFigures);
    return LayoutBuilder(
      builder: (context, constraints) {
        const valueWidth = 64.0;
        final plotWidth = constraints.maxWidth - valueWidth;
        double x(double pct) => plotWidth * (pct.clamp(0, 100) / 100);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final model in models)
              Semantics(
                label:
                    '${methodLabel(context, model.modelName)}: '
                    '${fmt.pct(model.coverageP90Pct)}. ${l10n.target90}',
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: Space.s3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(methodLabel(context, model.modelName), style: labelStyle),
                      const SizedBox(height: Space.s1),
                      SizedBox(
                        height: 20,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: x(100),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.bgTertiary,
                                  borderRadius: BorderRadius.circular(Radii.xs),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: x(model.coverageP90Pct),
                              child: Container(
                                decoration: const BoxDecoration(
                                  color: AppColors.chartSeries1,
                                  borderRadius: BorderRadius.horizontal(
                                    left: Radius.circular(2),
                                    right: Radius.circular(Radii.xs),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: x(100) + Space.s2,
                              top: 0,
                              bottom: 0,
                              child: Center(
                                child: Text(fmt.pct(model.coverageP90Pct), style: valueStyle),
                              ),
                            ),
                            Positioned(
                              left: x(target),
                              top: -4,
                              bottom: -4,
                              child: const _DashedVerticalLine(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.only(left: (x(target) - 40).clamp(0, plotWidth)),
              child: Text(
                l10n.target90,
                style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DashedVerticalLine extends StatelessWidget {
  const _DashedVerticalLine();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(1.5, 28), painter: _DashPainter());
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.chartReference
      ..strokeWidth = 1.5;
    for (var y = 0.0; y < size.height; y += 10) {
      canvas.drawLine(Offset(0, y), Offset(0, (y + 6).clamp(0, size.height)), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => false;
}

class _MetricsTable extends StatelessWidget {
  const _MetricsTable({required this.models});

  final List<ModelAccuracy> models;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final numeric = context.text.bodyMedium?.copyWith(fontFeatures: tabularFigures);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingTextStyle: context.text.labelMedium,
        columnSpacing: Space.s4,
        columns: [
          DataColumn(label: Text(l10n.metricModel)),
          DataColumn(label: Text(l10n.metricMase), numeric: true),
          DataColumn(label: Text(l10n.metricWape), numeric: true),
          DataColumn(label: Text(l10n.metricPinball), numeric: true),
          DataColumn(label: Text(l10n.metricCoverage), numeric: true),
          DataColumn(label: Text(l10n.metricInterval), numeric: true),
          DataColumn(label: Text(l10n.metricCost), numeric: true),
        ],
        rows: [
          for (final m in models)
            DataRow(
              cells: [
                DataCell(Text(methodLabel(context, m.modelName))),
                DataCell(Text(fmt.decimal(m.mase, digits: 3), style: numeric)),
                DataCell(Text(fmt.pct(m.wapePct), style: numeric)),
                DataCell(Text(fmt.decimal(m.pinballP90, digits: 3), style: numeric)),
                DataCell(Text(fmt.pct(m.coverageP90Pct), style: numeric)),
                DataCell(Text(fmt.pct(m.intervalCoverageP10P90Pct), style: numeric)),
                DataCell(Text(fmt.idrCompact(m.totalCostIdr), style: numeric)),
              ],
            ),
        ],
      ),
    );
  }
}
