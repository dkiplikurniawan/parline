import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/models/purchase_order.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/app_bottom_nav.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/features/analytics/accuracy_screen.dart';
import 'package:parline/features/analytics/overview_screen.dart';
import 'package:parline/features/purchase_orders/po_list_screen.dart';
import 'package:parline/features/settings/settings_screen.dart';
import 'package:parline/features/shell/shell_header.dart';

/// Manager shell: Overview · Orders · Accuracy · Settings (UX_SPEC §6).
class ManagerShell extends ConsumerStatefulWidget {
  const ManagerShell({super.key});

  @override
  ConsumerState<ManagerShell> createState() => _ManagerShellState();
}

class _ManagerShellState extends ConsumerState<ManagerShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final online = ref.watch(isOnlineProvider);
    final user = ref.watch(currentUserProvider);
    final drafts =
        ref
            .watch(purchaseOrdersProvider)
            .value
            ?.data
            .items
            .where((po) => po.status == PoStatus.draft)
            .length ??
        0;
    final titles = [l10n.navOverview, l10n.navOrders, l10n.navAccuracy, l10n.navSettings];
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        titleSpacing: Space.s4,
        title: _index == 0
            ? ShellGreeting(avatarName: user?.displayName ?? '', title: user?.displayName ?? '')
            : ShellTitle(titles[_index]),
      ),
      body: Column(
        children: [
          if (!online) const OfflineBanner(queued: 0),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: const [
                OverviewScreen(),
                PoListScreen(),
                AccuracyScreen(),
                SettingsScreen(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
        selectedIndex: _index,
        onSelected: (index) => setState(() => _index = index),
        items: [
          NavItem(
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard,
            label: l10n.navOverview,
          ),
          NavItem(
            icon: Icons.receipt_long_outlined,
            selectedIcon: Icons.receipt_long,
            label: l10n.navOrders,
            badge: drafts,
          ),
          NavItem(
            icon: Icons.query_stats_outlined,
            selectedIcon: Icons.query_stats,
            label: l10n.navAccuracy,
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
