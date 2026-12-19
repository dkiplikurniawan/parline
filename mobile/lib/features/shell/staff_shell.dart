import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/db/database.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/app_bottom_nav.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/sync_status_pill.dart';
import 'package:parline/features/inventory/home_screen.dart';
import 'package:parline/features/inventory/inventory_screen.dart';
import 'package:parline/features/settings/settings_screen.dart';
import 'package:parline/features/shell/shell_header.dart';
import 'package:parline/features/stock_count/outbox_screen.dart';
import 'package:parline/features/stock_count/scanner_screen.dart';

enum StaffTab { home, inventory, scan, outbox, settings }

/// Selected staff tab; other screens switch tabs through it (e.g. Home KPI → filtered list).
class StaffTabController extends Notifier<StaffTab> {
  @override
  StaffTab build() => StaffTab.home;

  void select(StaffTab tab) => state = tab;
}

final staffTabProvider = NotifierProvider<StaffTabController, StaffTab>(StaffTabController.new);

/// Opens the scanner; a scan or "Search instead" lands on the inventory tab.
Future<void> openScanner(BuildContext context, WidgetRef ref) async {
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const ScannerScreen(), fullscreenDialog: true));
}

/// Staff shell: Home · Inventory · Scan · Outbox · Settings (UX_SPEC §6).
class StaffShell extends ConsumerStatefulWidget {
  const StaffShell({super.key});

  @override
  ConsumerState<StaffShell> createState() => _StaffShellState();
}

class _StaffShellState extends ConsumerState<StaffShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(syncControllerProvider.notifier).syncNow(SyncTrigger.automatic));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.watch(syncControllerProvider);
    final tab = ref.watch(staffTabProvider);
    final online = ref.watch(isOnlineProvider);
    final counts = ref.watch(outboxCountsProvider);
    final user = ref.watch(currentUserProvider);
    final branchId = user?.branchId;
    final branchName = ref
        .watch(branchesProvider)
        .value
        ?.data
        .items
        .where((b) => b.branchId == branchId)
        .firstOrNull
        ?.name;
    final titles = {
      StaffTab.home: l10n.navHome,
      StaffTab.inventory: l10n.navInventory,
      StaffTab.scan: l10n.navScan,
      StaffTab.outbox: l10n.navOutbox,
      StaffTab.settings: l10n.navSettings,
    };
    final pages = {
      StaffTab.home: const HomeScreen(),
      StaffTab.inventory: const InventoryScreen(),
      StaffTab.outbox: const OutboxScreen(),
      StaffTab.settings: const SettingsScreen(),
    };
    final visible = pages.keys.toList();
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        titleSpacing: Space.s4,
        title: tab == StaffTab.home
            ? ShellGreeting(
                avatarName: user?.displayName ?? '',
                title: branchName ?? branchId ?? '',
              )
            : ShellTitle(titles[tab]!),
        actions: [
          SyncStatusPill(onTap: () => ref.read(staffTabProvider.notifier).select(StaffTab.outbox)),
          const SizedBox(width: Space.s2),
        ],
      ),
      body: Column(
        children: [
          if (!online) OfflineBanner(queued: counts.pending),
          Expanded(
            child: IndexedStack(
              index: visible.indexOf(tab),
              children: [for (final key in visible) pages[key]!],
            ),
          ),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
        selectedIndex: StaffTab.values.indexOf(tab),
        onSelected: (index) {
          final selected = StaffTab.values[index];
          if (selected == StaffTab.scan) {
            unawaited(openScanner(context, ref));
          } else {
            ref.read(staffTabProvider.notifier).select(selected);
          }
        },
        items: [
          NavItem(icon: Icons.home_outlined, selectedIcon: Icons.home, label: l10n.navHome),
          NavItem(
            icon: Icons.inventory_2_outlined,
            selectedIcon: Icons.inventory_2,
            label: l10n.navInventory,
          ),
          NavItem(icon: Icons.qr_code_scanner, label: l10n.navScan, emphasized: true),
          NavItem(
            icon: Icons.outbox_outlined,
            selectedIcon: Icons.outbox,
            label: l10n.navOutbox,
            badge: counts.open,
          ),
          NavItem(
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings,
            label: l10n.navSettings,
          ),
        ],
      ),
    );
  }
}
