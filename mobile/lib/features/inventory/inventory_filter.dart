import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/db/database.dart';
import 'package:parline/core/models/inventory.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';

enum InventorySort { urgency, name, cover }

class InventoryFilter {
  const InventoryFilter({this.tone, this.query = '', this.sort = InventorySort.urgency});

  /// Status chip; null means "All".
  final Tone? tone;
  final String query;
  final InventorySort sort;
}

class InventoryFilterController extends Notifier<InventoryFilter> {
  @override
  InventoryFilter build() => const InventoryFilter();

  void setTone(Tone? tone) =>
      state = InventoryFilter(tone: tone, query: state.query, sort: state.sort);

  void setQuery(String query) =>
      state = InventoryFilter(tone: state.tone, query: query, sort: state.sort);

  void setSort(InventorySort sort) =>
      state = InventoryFilter(tone: state.tone, query: state.query, sort: sort);

  /// "Search by name" from the scanner: clears chips so the search sees every item.
  void search(String query) => state = InventoryFilter(query: query, sort: state.sort);
}

final inventoryFilterProvider = NotifierProvider<InventoryFilterController, InventoryFilter>(
  InventoryFilterController.new,
);

/// Server order for "Most urgent" (API_CONTRACT §2.1): status precedence, then lowest cover.
int compareUrgency(InventoryItem a, InventoryItem b) {
  final byStatus = statusRank[a.status]!.compareTo(statusRank[b.status]!);
  if (byStatus != 0) return byStatus;
  final byCover = a.daysOfCover.compareTo(b.daysOfCover);
  return byCover != 0 ? byCover : a.skuId.compareTo(b.skuId);
}

List<InventoryItem> applyFilter(List<InventoryItem> items, InventoryFilter filter) {
  final needle = filter.query.trim().toLowerCase();
  final selected = items.where((item) {
    if (filter.tone != null && inventoryTone(item) != filter.tone) return false;
    if (needle.isEmpty) return true;
    return item.name.toLowerCase().contains(needle) ||
        item.skuId.toLowerCase().contains(needle) ||
        item.barcode == needle;
  }).toList();
  switch (filter.sort) {
    case InventorySort.urgency:
      selected.sort(compareUrgency);
    case InventorySort.name:
      selected.sort((a, b) {
        final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return byName != 0 ? byName : a.skuId.compareTo(b.skuId);
      });
    case InventorySort.cover:
      selected.sort((a, b) {
        final byCover = a.daysOfCover.compareTo(b.daysOfCover);
        return byCover != 0 ? byCover : a.skuId.compareTo(b.skuId);
      });
  }
  return selected;
}

/// The newest open (unsynced or conflicted) outbox entry per SKU, for row overlays.
Map<String, OutboxEntry> openEntriesBySku(List<OutboxEntry> entries, String branchId) {
  final result = <String, OutboxEntry>{};
  for (final entry in entries) {
    if (entry.branchId != branchId || !openOutboxStates.contains(entry.state)) continue;
    final current = result[entry.skuId];
    if (current == null || entry.countedAt.isAfter(current.countedAt)) {
      result[entry.skuId] = entry;
    }
  }
  return result;
}
