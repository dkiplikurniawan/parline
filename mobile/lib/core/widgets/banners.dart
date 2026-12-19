import 'package:flutter/material.dart';

import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';

/// Tone-coloured banner: icon + one sentence + optional action (Polaris Banner pattern).
class InlineBanner extends StatelessWidget {
  const InlineBanner({
    required this.tone,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.icon,
    this.margin = const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, 0),
    super.key,
  });

  final Tone tone;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final style = StatusTones.of(tone);
    return Container(
      width: double.infinity,
      margin: margin,
      padding: const EdgeInsets.fromLTRB(Space.s3, Space.s3, Space.s2, Space.s3),
      decoration: BoxDecoration(
        color: style.background,
        border: Border.all(color: style.border),
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.bgPrimary.withValues(alpha: 0.7),
              shape: BoxShape.circle,
            ),
            child: Icon(icon ?? style.icon, size: 18, color: style.foreground),
          ),
          const SizedBox(width: Space.s3),
          Expanded(
            child: Text(
              message,
              style: context.text.bodyMedium?.copyWith(color: AppColors.textPrimary),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: style.foreground),
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

/// Simulated-data disclosure (UX_SPEC S01, S02, S04, S12). Not dismissible.
class DisclosureBanner extends StatelessWidget {
  const DisclosureBanner({
    this.message,
    this.margin = const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, 0),
    super.key,
  });

  final String? message;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) => InlineBanner(
    tone: Tone.info,
    icon: Icons.science_outlined,
    message: message ?? context.l10n.demoDisclosure,
    margin: margin,
  );
}

/// Dark pill under the app bar while offline (UX_SPEC §7 OfflineBanner).
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({required this.queued, super.key});

  final int queued;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(Space.s4, Space.s1, Space.s4, Space.s1),
      padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s3),
      decoration: BoxDecoration(
        color: AppColors.offlineBanner,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 20, color: AppColors.textOnBrand),
          const SizedBox(width: Space.s3),
          Expanded(
            child: Text(
              context.l10n.offlineBanner(queued),
              style: context.text.bodyMedium?.copyWith(color: AppColors.textOnBrand),
            ),
          ),
        ],
      ),
    ),
  );
}

/// "Couldn't refresh. Showing data from 07:42." with a retry action.
class StaleDataBanner extends StatelessWidget {
  const StaleDataBanner({required this.fetchedAt, required this.onRetry, super.key});

  final DateTime fetchedAt;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => InlineBanner(
    tone: Tone.pending,
    icon: Icons.history,
    message: context.l10n.couldNotRefresh(context.fmt.dateTime(fetchedAt)),
    actionLabel: context.l10n.tryAgain,
    onAction: onRetry,
  );
}
