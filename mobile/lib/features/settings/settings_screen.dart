import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/pill_segmented.dart';
import 'package:parline/core/widgets/status_badge.dart';
import 'package:parline/core/widgets/surfaces.dart';
import 'package:parline/features/settings/about_screen.dart';
import 'package:parline/features/settings/language_switch.dart';
import 'package:parline/features/settings/sync_log_screen.dart';

/// S02: language, data mode, sync log, about, account.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final open = ref.read(outboxCountsProvider).open;
    if (open > 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          content: Text(l10n.signOutUnsynced(open)),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: Text(l10n.cancel)),
            FilledButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: Text(l10n.signOutAnyway),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    await ref.read(sessionProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final user = ref.watch(currentUserProvider);
    final lastSync = ref.watch(syncControllerProvider.select((s) => s.lastSyncAt));
    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(Space.s5, Space.s6, Space.s4, Space.s2),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: context.text.labelMedium?.copyWith(color: AppColors.textSecondary),
        ),
      ),
    );
    Widget group(List<Widget> children) => AppCard(
      margin: const EdgeInsets.symmetric(horizontal: Space.s4),
      padding: const EdgeInsets.symmetric(vertical: Space.s1),
      child: Column(children: children),
    );
    const divider = Divider(height: 1, indent: Space.s4, endIndent: Space.s4);
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.s8),
      children: [
        if (user != null)
          AppCard(
            margin: const EdgeInsets.fromLTRB(Space.s4, Space.s2, Space.s4, 0),
            child: Row(
              children: [
                InitialsAvatar(name: user.displayName, size: 52),
                const SizedBox(width: Space.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.displayName, style: context.text.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        [
                          user.isManager ? l10n.roleManager : l10n.roleStaff,
                          user.branchId ?? user.areaCode,
                        ].join(' · '),
                        style: context.text.bodyMedium?.copyWith(color: AppColors.textSecondary),
                      ),
                      if (user.isDemo) ...[
                        const SizedBox(height: Space.s2),
                        StatusBadge(tone: Tone.info, label: l10n.demoChip),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        const DisclosureBanner(margin: EdgeInsets.fromLTRB(Space.s4, Space.s3, Space.s4, 0)),
        header(l10n.language),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s4),
          child: PillSegmented<String>(
            segments: const [
              PillSegment(value: 'en', label: 'English'),
              PillSegment(value: 'id', label: 'Bahasa Indonesia'),
            ],
            selected: settings.language,
            onChanged: (language) => unawaited(changeLanguage(context, ref, language)),
          ),
        ),
        header(l10n.dataMode),
        group([
          SwitchListTile(
            title: Text(l10n.mockModeLabel, style: context.text.titleSmall),
            subtitle: Text(
              '${settings.mockMode ? l10n.dataModeMock : l10n.dataModeLive} · ${l10n.dataModeHelp}',
            ),
            value: settings.mockMode,
            onChanged: (value) => unawaited(ref.read(settingsProvider.notifier).setMockMode(value)),
          ),
          divider,
          SwitchListTile(
            title: Text(l10n.simulateOffline, style: context.text.titleSmall),
            subtitle: Text(l10n.simulateOfflineHelp),
            value: settings.simulateOffline,
            onChanged: (value) =>
                unawaited(ref.read(settingsProvider.notifier).setSimulateOffline(value)),
          ),
        ]),
        header(l10n.syncLog),
        group([
          ListTile(
            leading: const IconTile(icon: Icons.history),
            title: Text(l10n.syncLog, style: context.text.titleSmall),
            subtitle: Text(
              lastSync == null ? l10n.neverSynced : l10n.lastSync(context.fmt.dateTime(lastSync)),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => const SyncLogScreen())),
          ),
          divider,
          ListTile(
            leading: const IconTile(icon: Icons.info_outline),
            title: Text(l10n.about, style: context.text.titleSmall),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => const AboutScreen())),
          ),
        ]),
        if (user != null) ...[
          header(l10n.account),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s4),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.dangerSolid),
              onPressed: () => unawaited(_signOut(context, ref)),
              icon: const Icon(Icons.logout),
              label: Text(l10n.signOut),
            ),
          ),
        ],
      ],
    );
  }
}
