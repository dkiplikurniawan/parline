import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/core/widgets/surfaces.dart';

/// S04: what is simulated, the data window, model provenance and licences.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final user = ref.watch(currentUserProvider);
    final branchId = user != null && !user.isManager ? user.branchId : null;
    final kpis = ref.watch(kpisProvider(branchId));
    final cached = kpis.value;

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: context.text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
          ),
          Expanded(flex: 3, child: Text(value, style: context.text.bodyMedium)),
        ],
      ),
    );
    Widget card(String title, List<Widget> children) => AppCard(
      margin: const EdgeInsets.fromLTRB(Space.s4, Space.s3, Space.s4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: context.text.titleMedium)),
          const SizedBox(height: Space.s2),
          ...children,
        ],
      ),
    );

    final List<Widget> provenance;
    if (cached == null) {
      provenance = [
        if (kpis.hasError)
          SizedBox(
            height: 280,
            child: ErrorState(error: kpis.error!, onRetry: () => ref.invalidate(kpisProvider)),
          )
        else
          const SizedBox(height: 160, child: SkeletonList(rows: 2)),
      ];
    } else {
      final p = cached.data.provenance;
      final accuracy = cached.data.modelAccuracy;
      provenance = [
        card(l10n.aboutDataTitle, [
          Text(p.disclaimer, style: context.text.bodyMedium),
          const SizedBox(height: Space.s2),
          row(l10n.datasetId, p.datasetId),
          row(l10n.dataWindow, '${fmt.date(p.historyStartDate)} – ${fmt.date(p.historyEndDate)}'),
          row(l10n.businessDate, fmt.date(p.businessAsOfDate)),
          row(l10n.randomSeed, '${p.randomSeed}'),
          row(l10n.generator, p.generator),
        ]),
        card(l10n.modelTitle, [
          Text(l10n.metricsSource, style: context.text.bodyMedium),
          if (accuracy != null) ...[
            const SizedBox(height: Space.s2),
            row(l10n.sourceLabel, accuracy.source),
            Text(l10n.generatedAt(accuracy.generatedAt), style: context.text.bodyMedium),
          ] else
            Text(l10n.metricsUnavailable, style: context.text.bodyMedium),
        ]),
      ];
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.about)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Space.s6),
        children: [
          const DisclosureBanner(),
          ...provenance,
          card(l10n.usabilityTitle, [Text(l10n.usabilityStatus)]),
          Padding(
            padding: const EdgeInsets.all(Space.s4),
            child: OutlinedButton(
              onPressed: () => showLicensePage(context: context, applicationName: l10n.appTitle),
              child: Text(l10n.licenses),
            ),
          ),
        ],
      ),
    );
  }
}
