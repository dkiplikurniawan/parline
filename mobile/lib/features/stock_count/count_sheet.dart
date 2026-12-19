import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/db/database.dart';
import 'package:parline/core/models/inventory.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/qty_input.dart';
import 'package:parline/core/widgets/surfaces.dart';
import 'package:parline/features/inventory/inventory_row.dart';
import 'package:parline/features/stock_count/conflict_sheet.dart';

/// Opens S08; after a save, shows "Saved on this phone · will sync" with Undo for 5 s and then
/// uploads, so Undo can still remove the never-sent count. The upload does not depend on the
/// snackbar closing: with accessible navigation on, Flutter keeps snackbars until dismissed.
Future<void> showCountSheet(BuildContext context, WidgetRef ref, InventoryItem item) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final clientEventId = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => CountSheet(item: item),
  );
  if (clientEventId == null) return;
  messenger.hideCurrentSnackBar();
  final snack = messenger.showSnackBar(
    SnackBar(
      content: Text(l10n.savedLocally),
      duration: undoWindow,
      persist: false,
      action: SnackBarAction(
        label: l10n.undo,
        onPressed: () async {
          final removed = await ref.read(syncServiceProvider).undo(clientEventId);
          if (!removed) messenger.showSnackBar(SnackBar(content: Text(l10n.undoTooLate)));
        },
      ),
    ),
  );
  final undone = await Future.any([
    snack.closed.then((reason) => reason == SnackBarClosedReason.action),
    Future<bool>.delayed(undoWindow + const Duration(milliseconds: 500), () => false),
  ]);
  if (!undone) await ref.read(syncControllerProvider.notifier).syncNow(SyncTrigger.automatic);
}

/// How long Undo is offered before the count is uploaded.
const undoWindow = Duration(seconds: 5);

/// S08: one-handed quantity entry saved to the Drift outbox first.
class CountSheet extends ConsumerStatefulWidget {
  const CountSheet({required this.item, super.key});

  final InventoryItem item;

  @override
  ConsumerState<CountSheet> createState() => _CountSheetState();
}

class _CountSheetState extends ConsumerState<CountSheet> {
  late final TextEditingController _qty;
  final _note = TextEditingController();
  bool _saving = false;
  late int _expected;
  late int _baseVersion;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _expected = item.onHandQty;
    _baseVersion = item.version;
    // A count synced after the inventory was cached is newer than the cached row.
    final entries = ref.read(outboxProvider).value ?? const <OutboxEntry>[];
    for (final entry in entries) {
      final version = entry.serverVersion;
      if (entry.branchId == item.branchId(ref) &&
          entry.skuId == item.skuId &&
          entry.state == OutboxState.synced &&
          version != null &&
          version > _baseVersion) {
        _baseVersion = version;
        _expected = entry.serverQty ?? _expected;
      }
    }
    _qty = TextEditingController(text: '$_expected');
  }

  @override
  void dispose() {
    _qty.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final qty = parseQty(_qty.text);
    final user = ref.read(currentUserProvider);
    if (qty == null || user == null) return;
    setState(() => _saving = true);
    final id = await ref
        .read(syncServiceProvider)
        .saveCount(
          username: user.username,
          branchId: widget.item.branchId(ref),
          skuId: widget.item.skuId,
          skuName: widget.item.name,
          unit: widget.item.unit,
          countedQty: qty,
          baseVersion: _baseVersion,
          expectedQty: _expected,
          note: _note.text,
        );
    if (mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fmt = context.fmt;
    final item = widget.item;
    final qty = parseQty(_qty.text);
    String? helper;
    if (qty != null && _expected > 0 && (qty - _expected).abs() > _expected * 0.5) {
      helper = qty < _expected
          ? l10n.qtyMuchLower(fmt.qty(_expected))
          : l10n.qtyMuchHigher(fmt.qty(_expected));
    }
    final conflict = (ref.watch(outboxProvider).value ?? const <OutboxEntry>[])
        .where(
          (e) =>
              e.skuId == item.skuId &&
              e.branchId == item.branchId(ref) &&
              e.state == OutboxState.conflict,
        )
        .firstOrNull;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconTile.neutral(icon: categoryIcon(item.category), size: 48),
                  const SizedBox(width: Space.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name, style: context.text.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          '${item.skuId} · ${item.unit}',
                          style: context.text.bodyMedium?.copyWith(color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: Space.s2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Space.s3,
                            vertical: Space.s1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.bgTertiary,
                            borderRadius: BorderRadius.circular(Radii.full),
                          ),
                          child: Text(
                            l10n.systemQty(fmt.qty(_expected), item.unit, '$_baseVersion'),
                            style: context.text.labelMedium?.copyWith(
                              color: AppColors.textSecondary,
                              fontFeatures: tabularFigures,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (conflict != null)
              InlineBanner(
                tone: Tone.conflict,
                message: l10n.earlierConflict,
                actionLabel: l10n.review,
                onAction: () {
                  Navigator.of(context).pop();
                  unawaited(showConflictSheet(context, ref, conflict));
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.s4, Space.s6, Space.s4, 0),
              child: QtyInput(
                controller: _qty,
                label: l10n.countedQty,
                errorText: qty == null ? l10n.qtyInvalid : null,
                helperText: helper,
                onChanged: (_) => setState(() {}),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s2),
              child: ExpansionTile(
                title: Text(l10n.note),
                childrenPadding: const EdgeInsets.symmetric(horizontal: Space.s2),
                children: [
                  TextField(
                    controller: _note,
                    maxLength: 500,
                    maxLines: 2,
                    decoration: InputDecoration(labelText: l10n.note),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, Space.s4),
              child: FilledButton(
                onPressed: qty == null || _saving ? null : _save,
                child: Text(l10n.saveCount),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension on InventoryItem {
  /// Staff count only in their own branch (the API rejects anything else with 403).
  String branchId(WidgetRef ref) => ref.read(currentUserProvider)!.branchId!;
}
