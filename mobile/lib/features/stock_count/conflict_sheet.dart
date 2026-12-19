import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/db/database.dart';
import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';

enum _Choice { keepMine, useServer }

Future<void> showConflictSheet(BuildContext context, WidgetRef ref, OutboxEntry entry) async {
  final messenger = ScaffoldMessenger.of(context);
  final message = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => ConflictSheet(entry: entry),
  );
  if (message == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// S11: keep my count vs. use the server count. Neither option is pre-selected.
class ConflictSheet extends ConsumerStatefulWidget {
  const ConflictSheet({required this.entry, super.key});

  final OutboxEntry entry;

  @override
  ConsumerState<ConflictSheet> createState() => _ConflictSheetState();
}

class _ConflictSheetState extends ConsumerState<ConflictSheet> {
  _Choice? _busy;

  Future<void> _resolve(_Choice choice) async {
    final l10n = context.l10n;
    final view = View.of(context);
    final direction = Directionality.of(context);
    setState(() => _busy = choice);
    final service = ref.read(syncServiceProvider);
    final String message;
    if (choice == _Choice.keepMine) {
      await service.keepMine(widget.entry.clientEventId);
      message = l10n.resolvedKeepMine;
    } else {
      await service.useServer(widget.entry.clientEventId);
      message = l10n.resolvedUseServer;
    }
    await SemanticsService.sendAnnouncement(view, message, direction);
    if (choice == _Choice.keepMine) {
      unawaited(ref.read(syncControllerProvider.notifier).syncNow(SyncTrigger.manual, force: true));
    }
    if (mounted) Navigator.of(context).pop(message);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final entry = widget.entry;
    final mine = fmt.qty(entry.countedQty);
    final server = fmt.qty(entry.serverQty ?? 0);
    Widget tile(String title, String value, String detail) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Space.s4),
      decoration: BoxDecoration(
        color: AppColors.bgSecondary,
        border: Border.all(color: AppColors.borderSubtle),
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.text.labelMedium?.copyWith(color: AppColors.textSecondary)),
          Text(value, style: NumericStyles.lg),
          Text(detail, style: context.text.bodyMedium),
        ],
      ),
    );
    Widget progress() =>
        const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(Space.s4, 0, Space.s4, Space.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.conflictTitle, style: context.text.titleLarge),
          const SizedBox(height: Space.s1),
          Text(entry.skuName, style: context.text.bodyLarge),
          const SizedBox(height: Space.s4),
          tile(l10n.yourCount, mine, l10n.yourCountDetail(mine, fmt.dateTime(entry.countedAt))),
          const SizedBox(height: Space.s2),
          tile(
            l10n.serverCount,
            server,
            l10n.serverCountDetail(server, entry.serverUpdatedBy ?? '—'),
          ),
          const SizedBox(height: Space.s4),
          Text(l10n.conflictHelp, style: context.text.bodyMedium),
          const SizedBox(height: Space.s4),
          FilledButton(
            onPressed: _busy == null ? () => _resolve(_Choice.keepMine) : null,
            child: _busy == _Choice.keepMine ? progress() : Text(l10n.keepMine(mine)),
          ),
          const SizedBox(height: Space.s2),
          OutlinedButton(
            onPressed: _busy == null ? () => _resolve(_Choice.useServer) : null,
            child: _busy == _Choice.useServer ? progress() : Text(l10n.useServer(server)),
          ),
        ],
      ),
    );
  }
}
