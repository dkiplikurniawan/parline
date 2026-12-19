import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';

/// App-bar pill: conflicts first, then failures, pending, syncing, synced. Tap → outbox.
class SyncStatusPill extends ConsumerWidget {
  const SyncStatusPill({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final counts = ref.watch(outboxCountsProvider);
    final syncing = ref.watch(syncControllerProvider.select((s) => s.syncing));
    final (tone, label) = switch (counts) {
      OutboxCounts(conflict: > 0) => (Tone.conflict, l10n.pillConflict(counts.conflict)),
      OutboxCounts(failed: > 0) => (Tone.failed, l10n.pillFailed(counts.failed)),
      _ when syncing => (Tone.pending, l10n.statusSyncing),
      OutboxCounts(pending: > 0) => (Tone.pending, l10n.pillPending(counts.pending)),
      _ => (Tone.synced, l10n.statusSynced),
    };
    final style = StatusTones.of(tone);
    return Padding(
      padding: const EdgeInsets.only(right: Space.s2),
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Radii.full),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: minTouchTarget, maxWidth: 168),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: Space.s1),
                decoration: BoxDecoration(
                  color: style.background,
                  border: Border.all(color: style.border),
                  borderRadius: BorderRadius.circular(Radii.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(style.icon, size: 16, color: style.foreground),
                    const SizedBox(width: Space.s1),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelSmall?.copyWith(color: style.foreground),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
