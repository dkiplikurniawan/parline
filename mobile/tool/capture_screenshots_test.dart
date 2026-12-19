// Renders the demo app (mock mode, simulated data) at iPhone size and writes PNG screenshots
// for the README and the case study:
//
//   cd mobile && flutter test tool/capture_screenshots_test.dart
//
// Screens go to docs/screenshots/raw/, the frames of the offline + conflict flow to
// docs/screenshots/flow/. The file lives outside test/, so `flutter test` and CI never run it.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:parline/core/network/mock_backend.dart';

import '../test/helpers.dart';

const _screensDir = '../docs/screenshots/raw';
const _flowDir = '../docs/screenshots/flow';
final _boundaryKey = GlobalKey();

/// Test runs draw text with a placeholder font; load the bundled fonts (Plus Jakarta Sans and
/// Material Icons) so the screenshots look like the app.
Future<void> _loadAppFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// iPhone-sized view (393 × 852 pt at 3×) with the notch and home-indicator safe areas.
Future<TestApp> _launch(WidgetTester tester, {String language = 'en'}) async {
  const insets = FakeViewPadding(top: 177, bottom: 102);
  tester.view
    ..physicalSize = const Size(1179, 2556)
    ..devicePixelRatio = 3
    ..padding = insets
    ..viewPadding = insets;
  addTearDown(tester.view.reset);
  final app = TestApp(language: language);
  await tester.pumpWidget(RepaintBoundary(key: _boundaryKey, child: app.widget()));
  await tester.pumpAndSettle();
  return app;
}

Future<void> _close(WidgetTester tester, TestApp app) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
  await app.db.close();
}

Future<void> _shot(WidgetTester tester, String dir, String name) async {
  await tester.pump(const Duration(milliseconds: 400));
  final boundary = _boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _tapOn(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _typeInto(WidgetTester tester, Finder finder, String text) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.enterText(finder, text);
  await tester.pumpAndSettle();
}

/// Lets async chains that wait on timers (Dio, Drift) finish inside the fake clock.
Future<void> _drain(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Saving a count shows a 5 s snackbar with Undo; the upload starts when it closes.
Future<void> _waitForUpload(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await _drain(tester);
}

Future<void> _signIn(WidgetTester tester, {required bool manager}) async {
  if (manager) await _tapOn(tester, find.text('Area manager'));
  await _tapOn(tester, find.widgetWithText(FilledButton, 'Sign in'));
  await _drain(tester);
}

/// Scrolls [finder] into view and places it at [alignment] of the list's height
/// (0 = top, 1 = bottom), so the content around it shows too.
Future<void> _scrollTo(WidgetTester tester, Finder finder, {required double alignment}) async {
  await tester.scrollUntilVisible(finder, 300, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(finder), alignment: alignment);
  await tester.pumpAndSettle();
}

/// Shadows are drawn flat in tests by default; screenshots need the real ones.
void _shotTest(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

void main() {
  setUpAll(() async {
    await initFormatting();
    await _loadAppFonts();
  });

  _shotTest('login', (tester) async {
    final app = await _launch(tester);
    await _shot(tester, _screensDir, '01_login');
    await _close(tester, app);
  });

  _shotTest('staff: home, inventory, count sheet', (tester) async {
    final app = await _launch(tester);
    await _signIn(tester, manager: false);
    await _shot(tester, _screensDir, '02_staff_home');
    await _tapOn(tester, find.text('Inventory').last);
    await _shot(tester, _screensDir, '03_inventory');
    await _typeInto(tester, find.byType(TextField).first, 'Butter Croissant');
    await _tapOn(tester, find.widgetWithText(TextButton, 'Count').first);
    await _typeInto(tester, find.widgetWithText(TextField, 'Counted quantity'), '10');
    await _shot(tester, _screensDir, '04_count_sheet');
    await _close(tester, app);
  });

  _shotTest('staff: offline count, then a conflict resolved with keep my count', (tester) async {
    final app = await _launch(tester);
    await _signIn(tester, manager: false);
    await _tapOn(tester, find.text('Settings').last);
    await _tapOn(tester, find.text('Simulate offline'));
    await _shot(tester, _flowDir, 'f01_offline_on');

    await _tapOn(tester, find.text('Inventory').last);
    await _typeInto(tester, find.byType(TextField).first, mockConflictSkuId);
    await _shot(tester, _flowDir, 'f02_search');
    await _tapOn(tester, find.widgetWithText(TextButton, 'Count').first);
    await _typeInto(tester, find.widgetWithText(TextField, 'Counted quantity'), '9');
    await _shot(tester, _flowDir, 'f03_count');
    await tester.tap(find.widgetWithText(FilledButton, 'Save count'));
    await tester.pump(const Duration(milliseconds: 800));
    await _shot(tester, _flowDir, 'f04_saved_offline');
    await _waitForUpload(tester);
    await _shot(tester, _screensDir, '05_offline_queue');

    await _tapOn(tester, find.text('Settings').last);
    await _tapOn(tester, find.text('Simulate offline'));
    await _drain(tester);
    await _shot(tester, _flowDir, 'f05_back_online');
    await _tapOn(tester, find.text('Outbox').last);
    await _shot(tester, _flowDir, 'f06_needs_review');
    await _shot(tester, _screensDir, '06_outbox_conflict');
    await _tapOn(tester, find.widgetWithText(TextButton, 'Review'));
    await _shot(tester, _flowDir, 'f07_conflict_sheet');
    await _shot(tester, _screensDir, '07_conflict_sheet');
    await tester.tap(find.text('Keep my count (9)'));
    await tester.pump(const Duration(milliseconds: 800));
    await _shot(tester, _flowDir, 'f08_kept_mine');
    await _drain(tester);
    await tester.pump(const Duration(seconds: 5));
    await _drain(tester);
    await _shot(tester, _flowDir, 'f09_synced');
    await _close(tester, app);
  });

  _shotTest('manager: overview, branch, forecast and why this number', (tester) async {
    final app = await _launch(tester);
    await _signIn(tester, manager: true);
    await _shot(tester, _screensDir, '08_manager_overview');
    await _tapOn(tester, find.text('Central Plaza'));
    await _shot(tester, _screensDir, '09_branch_detail');
    await tester.scrollUntilVisible(
      find.text('Butter Croissant'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tapOn(tester, find.text('Butter Croissant'));
    await _shot(tester, _screensDir, '10_forecast_detail');
    // "Why this number?" is also the screen title: scroll to the card's last row instead.
    await _scrollTo(tester, find.text("How it's calculated"), alignment: 0.75);
    await _shot(tester, _screensDir, '11_why_this_number');
    await _close(tester, app);
  });

  _shotTest('manager: purchase order review and reason sheet', (tester) async {
    final app = await _launch(tester);
    await _signIn(tester, manager: true);
    await _tapOn(tester, find.text('Orders').last);
    await _tapOn(tester, find.textContaining('PO-1001'));
    await _shot(tester, _screensDir, '12_po_review');
    await _tapOn(tester, find.byTooltip('Increase').first);
    await _tapOn(tester, find.text('Save changes (1)'));
    await _tapOn(tester, find.text('Planned promotion'));
    await _shot(tester, _screensDir, '13_reason_sheet');
    await _close(tester, app);
  });

  _shotTest('manager: forecast accuracy', (tester) async {
    final app = await _launch(tester);
    await _signIn(tester, manager: true);
    await _tapOn(tester, find.text('Accuracy').last);
    await _shot(tester, _screensDir, '14_accuracy');
    await _close(tester, app);
  });

  _shotTest('manager overview in Indonesian', (tester) async {
    final app = await _launch(tester, language: 'id');
    await _tapOn(tester, find.text('Manajer area'));
    await _tapOn(tester, find.widgetWithText(FilledButton, 'Masuk'));
    await _drain(tester);
    await _shot(tester, _screensDir, '15_overview_id');
    await _close(tester, app);
  });
}
