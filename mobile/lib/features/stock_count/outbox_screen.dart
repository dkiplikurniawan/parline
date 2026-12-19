import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/db/database.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/core/widgets/status_badge.dart';
import 'package:parline/core/widgets/surfaces.dart';
import 'package:parline/features/stock_count/conflict_sheet.dart';

/// S10: queue with per-item state, "Sync now" and retry information.
class OutboxScreen extends ConsumerWidget {
  const OutboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final outbox = ref.watch(outboxProvider);
    final online = ref.watch(isOnlineProvider);
    final status = ref.watch(syncControllerProvider);
    final user = ref.watch(currentUserProvider)!;
    final entries = outbox.value;
    if (entries == null) {
      return outbox.hasError
          ? ErrorState(error: outbox.error!, onRetry: () => ref.invalidate(outboxProvider))
          : const SkeletonList(rows: 3);
    }
    final counts = OutboxCounts.of(entries);
    final sorted = [...entries]
      ..sort((a, b) {
        int rank(OutboxEntry e) => switch (e.state) {
          OutboxState.conflict => 0,
          OutboxState.failed => 1,
          OutboxState.pending => 2,
          _ => 3,
        };
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : b.countedAt.compareTo(a.countedAt);
      });
    final lastSync = status.lastSyncAt;

    Future<void> syncNow() async {
      if (!online) {
        context.showSnack(l10n.offlineWillSync);
        return;
      }
      await ref.read(syncServiceProvider).retryFailed(user.username);
      await ref.read(syncControllerProvider.notifier).syncNow(SyncTrigger.manual, force: true);
    }

    return Column(
      children: [
        AppCard(
          margin: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, Space.s2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconTile(
                    icon: counts.conflict > 0
                        ? Icons.sync_problem_outlined
                        : Icons.cloud_upload_outlined,
                    size: 44,
                  ),
                  const SizedBox(width: Space.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.outboxSummary(counts.pending + counts.failed, counts.conflict),
                          style: context.text.titleMedium,
                        ),
                        Text(
                          lastSync == null ? l10n.neverSynced : l10n.lastSync(fmt.time(lastSync)),
                          style: context.text.bodyMedium?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!online)
                Padding(
                  padding: const EdgeInsets.only(top: Space.s2),
                  child: Text(
                    l10n.offlineWillSync,
                    style: context.text.bodyMedium?.copyWith(color: AppColors.textSecondary),
                  ),
                ),
              const SizedBox(height: Space.s4),
              FilledButton.icon(
                onPressed: status.syncing ? null : () => unawaited(syncNow()),
                icon: status.syncing
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync),
                label: Text(
                  status.syncing
                      ? l10n.statusSyncing
                      : online
                      ? l10n.syncNow
                      : l10n.syncWhenOnline,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: sorted.isEmpty
              ? EmptyState(icon: Icons.cloud_done_outlined, title: l10n.outboxEmpty)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, Space.s6),
                  itemCount: sorted.length,
                  separatorBuilder: (_, _) => const SizedBox(height: Space.s2),
                  itemBuilder: (context, index) => _OutboxTile(entry: sorted[index]),
                ),
        ),
      ],
    );
  }
}

class _OutboxTile extends ConsumerWidget {
  const _OutboxTile({required this.entry});

  final OutboxEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final retrying = entry.state == OutboxState.pending && entry.lastError != null;
    final (tone, label) = switch (entry.state) {
      OutboxState.conflict => (Tone.conflict, l10n.statusConflict),
      OutboxState.failed => (Tone.failed, l10n.statusFailed),
      OutboxState.pending when retrying => (Tone.failed, l10n.statusFailed),
      OutboxState.pending => (Tone.pending, l10n.statusPending),
      OutboxState.synced => (Tone.synced, l10n.statusSynced),
      OutboxState.keptMine || OutboxState.usedServer => (Tone.synced, l10n.statusResolved),
    };
    final next = entry.nextAttemptAt;
    final seconds = next?.difference(DateTime.now()).inSeconds;
    final details = [
      l10n.countedAt(fmt.qty(entry.countedQty), fmt.dateTime(entry.countedAt)),
      if (entry.attempts > 0) l10n.attempts(entry.attempts),
      if (retrying && seconds != null && seconds > 0) l10n.retryIn('$seconds'),
    ].join(' · ');
    return AppCard(
      radius: Radii.lg,
      padding: const EdgeInsets.symmetric(vertical: Space.s1),
      child: ListTile(
        onTap: entry.state == OutboxState.conflict
            ? () => showConflictSheet(context, ref, entry)
            : null,
        leading: IconTile.tone(tone),
        title: Text(entry.skuName, style: context.text.titleSmall),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(details),
            if (entry.lastError != null && entry.state != OutboxState.synced)
              Text(
                entry.lastError!,
                style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
              ),
            const SizedBox(height: Space.s1),
            StatusBadge(tone: tone, label: label),
          ],
        ),
        trailing: entry.state == OutboxState.conflict
            ? TextButton(
                onPressed: () => showConflictSheet(context, ref, entry),
                child: Text(l10n.review),
              )
            : entry.state == OutboxState.failed
            ? TextButton(
                onPressed: () async {
                  await ref.read(syncServiceProvider).retryFailed(entry.username);
                  await ref
                      .read(syncControllerProvider.notifier)
                      .syncNow(SyncTrigger.manual, force: true);
                },
                child: Text(l10n.retryNow),
              )
            : null,
      ),
    );
  }
}
