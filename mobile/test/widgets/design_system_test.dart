import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/widgets/kpi_tile.dart';

import '../helpers.dart';

/// Accessibility of the custom navigation, segmented control and metric tiles, which replace
/// Material widgets that used to provide these semantics for free.
void main() {
  setUpAll(initFormatting);

  Future<TestApp> launch(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2340)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final app = TestApp();
    await tester.pumpWidget(app.widget());
    await tester.pumpAndSettle();
    return app;
  }

  Future<void> drain(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> close(WidgetTester tester, TestApp app) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await app.db.close();
  }

  testWidgets('the demo role picker announces each segment as a selectable button', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await launch(tester);
    expect(
      tester.getSemantics(find.text('Branch staff')),
      isSemantics(
        label: 'Branch staff',
        isButton: true,
        isSelected: true,
        isInMutuallyExclusiveGroup: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Area manager')),
      isSemantics(label: 'Area manager', isSelected: false, hasTapAction: true),
    );
    await tester.tap(find.text('Area manager'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.text('Area manager')), isSemantics(isSelected: true));
    handle.dispose();
    await close(tester, app);
  });

  testWidgets('staff navigation marks the current tab and status tiles are tappable', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final app = await launch(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    await drain(tester);

    expect(
      tester.getSemantics(find.text('Home').last),
      isSemantics(label: 'Home', isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text('Scan').last),
      isSemantics(label: 'Scan', isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.byType(KpiTile).first),
      isSemantics(isButton: true, hasTapAction: true),
    );

    await tester.tap(find.text('Inventory').last);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.text('Inventory').last), isSemantics(isSelected: true));
    expect(tester.getSemantics(find.text('Home').last), isSemantics(isSelected: false));
    handle.dispose();
    await close(tester, app);
  });

  testWidgets('the Orders tab badge counts drafts and is part of its label', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await launch(tester);
    await tester.tap(find.text('Area manager'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    await drain(tester);

    final page = readFixture('purchase_orders.json')! as Map<String, Object?>;
    final drafts = (page['items']! as List<Object?>)
        .where((item) => (item! as Map<String, Object?>)['status'] == 'draft')
        .length;
    expect(drafts, greaterThan(0));
    expect(find.bySemanticsLabel('Orders, $drafts waiting'), findsOneWidget);
    handle.dispose();
    await close(tester, app);
  });

  test('the bundled typeface and its licence ship with the app', () {
    expect(buildAppTheme().textTheme.bodyLarge?.fontFamily, appFontFamily);
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      expect(File('assets/fonts/PlusJakartaSans-$weight.ttf').existsSync(), isTrue, reason: weight);
    }
    expect(File('assets/fonts/OFL.txt').readAsStringSync(), contains('SIL Open Font License'));
  });
}
