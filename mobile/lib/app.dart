import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/features/auth/login_screen.dart';
import 'package:parline/features/shell/manager_shell.dart';
import 'package:parline/features/shell/staff_shell.dart';
import 'package:parline/l10n/app_localizations.dart';

class ParLineApp extends ConsumerWidget {
  const ParLineApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(settingsProvider.select((s) => s.language));
    final user = ref.watch(currentUserProvider);
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: Locale(language),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: switch (user) {
        null => const LoginScreen(),
        final u when u.isManager => ManagerShell(key: ValueKey('manager:${u.username}')),
        final u => StaffShell(key: ValueKey('staff:${u.username}')),
      },
    );
  }
}
