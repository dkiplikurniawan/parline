import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/l10n/app_localizations.dart';

/// EN / ID toggle that applies instantly and announces the change in the new language.
class LanguageSwitch extends ConsumerWidget {
  const LanguageSwitch({this.onBrand = false, super.key});

  /// On the brand gradient: an opaque white pill, so the brand label keeps 5.8:1.
  final bool onBrand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(settingsProvider.select((s) => s.language));
    final next = language == 'en' ? 'id' : 'en';
    return TextButton.icon(
      style: onBrand
          ? TextButton.styleFrom(
              backgroundColor: AppColors.bgPrimary,
              minimumSize: const Size(minTouchTarget, 40),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: Space.s4),
            )
          : null,
      onPressed: () => changeLanguage(context, ref, next),
      icon: const Icon(Icons.translate, size: 18),
      label: Text(next.toUpperCase()),
    );
  }
}

Future<void> changeLanguage(BuildContext context, WidgetRef ref, String language) async {
  final view = View.of(context);
  await ref.read(settingsProvider.notifier).setLanguage(language);
  final strings = await AppLocalizations.delegate.load(Locale(language));
  await SemanticsService.sendAnnouncement(view, strings.languageChanged, TextDirection.ltr);
}
