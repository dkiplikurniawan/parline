import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:parline/app.dart';
import 'package:parline/core/app_state.dart';
import 'package:parline/core/db/database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicense();
  await initializeDateFormatting('en');
  await initializeDateFormatting('id');
  const config = AppConfig.fromEnvironment;
  final db = AppDatabase.open();
  final settings = await AppSettingsState.load(db, config);
  const store = SecureSessionStore();
  final session = await store.read();
  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(db),
        initialSettingsProvider.overrideWithValue(settings),
        sessionStoreProvider.overrideWithValue(store),
        initialSessionProvider.overrideWithValue(session),
      ],
      child: const ParLineApp(),
    ),
  );
}

/// Lists the bundled typeface's SIL Open Font License on the About → Licences page.
void registerFontLicense() {
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Plus Jakarta Sans'], text);
  });
}
