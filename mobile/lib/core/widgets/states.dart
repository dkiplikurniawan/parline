import 'package:flutter/material.dart';

import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(Space.s6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(color: AppColors.brandSubtle, shape: BoxShape.circle),
            child: Icon(icon, size: 32, color: AppColors.brandSolid),
          ),
          const SizedBox(height: Space.s4),
          Text(title, textAlign: TextAlign.center, style: context.text.titleMedium),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: Space.s4),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    ),
  );
}

class ErrorState extends StatelessWidget {
  const ErrorState({required this.error, required this.onRetry, super.key});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(Space.s6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(color: AppColors.bgPrimary, shape: BoxShape.circle),
            child: const Icon(Icons.cloud_off_outlined, size: 32, color: AppColors.textSecondary),
          ),
          const SizedBox(height: Space.s4),
          Text(
            context.l10n.loadFailedTitle,
            textAlign: TextAlign.center,
            style: context.text.titleMedium,
          ),
          const SizedBox(height: Space.s2),
          Text(
            errorText(context.l10n, error),
            textAlign: TextAlign.center,
            style: context.text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: Space.s4),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(context.l10n.tryAgain),
          ),
        ],
      ),
    ),
  );
}

/// Static placeholder cards shaped like the content (no shimmer, so it respects reduce-motion).
class SkeletonList extends StatelessWidget {
  const SkeletonList({this.rows = 6, this.rowHeight = 72, super.key});

  final int rows;
  final double rowHeight;

  @override
  Widget build(BuildContext context) => Semantics(
    label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
    child: ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(Space.s4, Space.s3, Space.s4, 0),
      itemCount: rows,
      itemBuilder: (context, index) => Container(
        margin: const EdgeInsets.only(bottom: Space.s2),
        padding: const EdgeInsets.all(Space.s3),
        decoration: BoxDecoration(
          color: AppColors.bgPrimary,
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
        child: Row(
          children: [
            _block(width: 40, height: 40, radius: Radii.md),
            const SizedBox(width: Space.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _block(width: 160, height: 14),
                  const SizedBox(height: Space.s2),
                  _block(width: 100, height: 10),
                ],
              ),
            ),
            _block(width: 48, height: rowHeight / 3),
          ],
        ),
      ),
    ),
  );

  Widget _block({required double width, required double height, double radius = Radii.xs}) =>
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.skeleton,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
}
