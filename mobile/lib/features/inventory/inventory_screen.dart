import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/states.dart';
import 'package:parline/features/inventory/inventory_filter.dart';
import 'package:parline/features/inventory/inventory_row.dart';
import 'package:parline/features/shell/staff_shell.dart';
import 'package:parline/features/stock_count/conflict_sheet.dart';
import 'package:parline/features/stock_count/count_sheet.dart';

const _chipTones = [Tone.critical, Tone.low, Tone.expiry, Tone.overstock, Tone.healthy];

/// S06: search, status chips with counts, sort, tap → count.
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: ref.read(inventoryFilterProvider).query);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final branchId = ref.watch(currentUserProvider)!.branchId!;
    final inventory = ref.watch(inventoryProvider(branchId));
    final filter = ref.watch(inventoryFilterProvider);
    final notifier = ref.read(inventoryFilterProvider.notifier);
    ref.listen(inventoryFilterProvider.select((f) => f.query), (_, query) {
      if (_search.text != query) _search.text = query;
    });
    final outbox = ref.watch(outboxProvider).value ?? const [];
    final local = openEntriesBySku(outbox, branchId);

    final cached = inventory.value;
    final Widget body;
    if (cached == null) {
      body = inventory.hasError
          ? ErrorState(
              error: inventory.error!,
              onRetry: () => ref.invalidate(inventoryProvider(branchId)),
            )
          : const SkeletonList(rows: 8);
    } else {
      final items = cached.data.items;
      final counts = {
        for (final tone in _chipTones) tone: items.where((i) => inventoryTone(i) == tone).length,
      };
      final visible = applyFilter(items, filter);
      body = Column(
        children: [
          if (cached.fromCache)
            StaleDataBanner(
              fetchedAt: cached.fetchedAt,
              onRetry: () => ref.invalidate(inventoryProvider(branchId)),
            ),
          SizedBox(
            height: 60,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, Space.s2),
              children: [
                _chip(
                  l10n.filterAll,
                  items.length,
                  filter.tone == null,
                  () => notifier.setTone(null),
                ),
                for (final tone in _chipTones)
                  _chip(
                    toneLabel(l10n, tone),
                    counts[tone]!,
                    filter.tone == tone,
                    () => notifier.setTone(tone),
                    tone: tone,
                  ),
              ],
            ),
          ),
          Expanded(
            child: visible.isEmpty
                ? (filter.query.trim().isNotEmpty
                      ? EmptyState(
                          icon: Icons.search_off,
                          title: l10n.noMatch(filter.query.trim()),
                          actionLabel: l10n.clearSearch,
                          onAction: () => notifier.setQuery(''),
                        )
                      : EmptyState(
                          icon: Icons.filter_alt_off_outlined,
                          title: l10n.noItemsForStatus(
                            toneLabel(l10n, filter.tone ?? Tone.healthy).toLowerCase(),
                          ),
                          actionLabel: l10n.filterAll,
                          onAction: () => notifier.setTone(null),
                        ))
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(inventoryProvider(branchId));
                      await ref.read(inventoryProvider(branchId).future);
                    },
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(Space.s4, Space.s1, Space.s4, Space.s6),
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: Space.s2),
                      itemBuilder: (context, index) {
                        final item = visible[index];
                        final entry = local[item.skuId];
                        return InventoryRow(
                          item: item,
                          local: entry,
                          onCount: () => showCountSheet(context, ref, item),
                          onReview: entry == null
                              ? null
                              : () => showConflictSheet(context, ref, entry),
                        );
                      },
                    ),
                  ),
          ),
        ],
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, 0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: notifier.setQuery,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: l10n.searchHint,
                    prefixIcon: const Icon(Icons.search),
                    // UX_SPEC §7 SearchField: trailing scan button; clear replaces it once typed.
                    suffixIcon: filter.query.isEmpty
                        ? IconButton(
                            tooltip: l10n.scanBarcode,
                            icon: const Icon(Icons.qr_code_scanner_outlined),
                            color: AppColors.brandSolid,
                            onPressed: () => unawaited(openScanner(context, ref)),
                          )
                        : IconButton(
                            tooltip: l10n.clearSearch,
                            icon: const Icon(Icons.close),
                            onPressed: () => notifier.setQuery(''),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: Space.s2),
              _SquareButton(
                child: PopupMenuButton<InventorySort>(
                  tooltip: l10n.sortBy,
                  icon: const Icon(Icons.sort),
                  initialValue: filter.sort,
                  onSelected: notifier.setSort,
                  itemBuilder: (context) => [
                    PopupMenuItem(value: InventorySort.urgency, child: Text(l10n.sortUrgency)),
                    PopupMenuItem(value: InventorySort.name, child: Text(l10n.sortName)),
                    PopupMenuItem(value: InventorySort.cover, child: Text(l10n.sortCover)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }

  Widget _chip(String label, int count, bool selected, VoidCallback onTap, {Tone? tone}) {
    final style = tone == null ? null : StatusTones.of(tone);
    final countColor = selected ? AppColors.textOnBrand : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(right: Space.s2),
      child: FilterChip(
        selected: selected,
        showCheckmark: selected,
        avatar: style == null || selected
            ? null
            : Icon(style.icon, size: 16, color: style.foreground),
        label: Text.rich(
          TextSpan(
            text: label,
            children: [
              TextSpan(
                text: ' ${context.fmt.qty(count)}',
                style: TextStyle(color: countColor, fontFeatures: tabularFigures),
              ),
            ],
          ),
        ),
        onSelected: (_) => onTap(),
      ),
    );
  }
}

/// White 56 dp square behind the sort menu, matching the search field height.
class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: 56,
    height: 56,
    decoration: BoxDecoration(
      color: AppColors.bgPrimary,
      borderRadius: BorderRadius.circular(Radii.md),
      border: Border.all(color: AppColors.borderStrong),
    ),
    child: Center(child: child),
  );
}
