import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:parline/app.dart';
import 'package:parline/core/app_state.dart';
import 'package:parline/core/db/database.dart';
import 'package:parline/core/network/mock_backend.dart';

/// Reads the exported fixtures straight from disk (unit tests without a Flutter binding).
class FileFixtureSource implements FixtureSource {
  const FileFixtureSource();

  @override
  Future<Object?> load(String file) async =>
      jsonDecode(await File('assets/fixtures/$file').readAsString());
}

Object? readFixture(String file) => jsonDecode(File('assets/fixtures/$file').readAsStringSync());

Future<void> initFormatting() async {
  await initializeDateFormatting('en');
  await initializeDateFormatting('id');
}

AppDatabase memoryDatabase() => AppDatabase(NativeDatabase.memory());

/// A fully wired app in mock mode with an in-memory database and no artificial latency.
class TestApp {
  TestApp({String language = 'en', bool simulateOffline = false})
    : db = memoryDatabase(),
      backend = MockBackend(const AssetFixtureSource()),
      settings = AppSettingsState(
        language: language,
        mockMode: true,
        simulateOffline: simulateOffline,
        deviceId: 'device-test',
      );

  final AppDatabase db;
  final MockBackend backend;
  final AppSettingsState settings;
  final sessions = MemorySessionStore();

  Widget widget() => ProviderScope(
    retry: (_, _) => null,
    overrides: [
      databaseProvider.overrideWithValue(db),
      initialSettingsProvider.overrideWithValue(settings),
      sessionStoreProvider.overrideWithValue(sessions),
      mockBackendProvider.overrideWithValue(backend),
      mockLatencyProvider.overrideWithValue(Duration.zero),
    ],
    child: const ParLineApp(),
  );
}
