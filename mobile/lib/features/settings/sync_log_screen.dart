import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/db/database.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/core/widgets/status_badge.dart';
import 'package:parline/core/widgets/surfaces.dart';

/// S03: reverse-chronological sync attempts with counts and error text.
class SyncLogScreen extends ConsumerWidget {
  const SyncLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final log = ref.watch(syncLogProvider);
    final entries = log.value;
    final Widget body;
    if (entries == null) {
      body = log.hasError
          ? ErrorState(error: log.error!, onRetry: () => ref.invalidate(syncLogProvider))
          : const SkeletonList(rows: 4);
    } else if (entries.isEmpty) {
      body = EmptyState(icon: Icons.history, title: l10n.syncLogEmpty);
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, Space.s6),
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(height: Space.s2),
        itemBuilder: (context, index) {
          final entry = entries[index];
          final trigger = switch (entry.trigger) {
            SyncTrigger.manual => l10n.triggerManual,
            SyncTrigger.automatic => l10n.triggerAuto,
            SyncTrigger.reconnect => l10n.triggerReconnect,
          };
          final failed = entry.error != null;
          return AppCard(
            radius: Radii.lg,
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              title: Text('${fmt.dateTime(entry.at)} · $trigger', style: context.text.titleSmall),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: Space.s1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.syncLogEntry(
                        entry.sent,
                        entry.accepted,
                        entry.duplicate,
                        entry.conflict,
                      ),
                    ),
                    const SizedBox(height: Space.s1),
                    StatusBadge(
                      tone: failed
                          ? Tone.failed
                          : entry.conflict > 0
                          ? Tone.conflict
                          : Tone.synced,
                      label: failed
                          ? l10n.statusFailed
                          : entry.conflict > 0
                          ? l10n.statusConflict
                          : l10n.statusSynced,
                    ),
                  ],
                ),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(Space.s4, 0, Space.s4, Space.s3),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (entry.error != null) Text(entry.error!),
                if (entry.requestId != null) SelectableText('X-Request-ID: ${entry.requestId}'),
                if (entry.error == null && entry.requestId == null) Text(l10n.statusSynced),
              ],
            ),
          );
        },
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.syncLog)),
      body: body,
    );
  }
}
