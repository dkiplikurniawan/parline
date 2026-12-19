import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:parline/core/db/database.dart';
import 'package:parline/core/network/mock_backend.dart';
import 'package:parline/features/inventory/inventory_row.dart';

import '../helpers.dart';

/// End-to-end flows in demo mock mode on a 360 × 780 dp phone. UX_SPEC §12 asks for 1.3×
/// text-scale coverage of S05, S06, S08, S10 and S16/S17; layout overflows fail these tests.
void main() {
  setUpAll(initFormatting);

  Future<TestApp> launch(WidgetTester tester, {double textScale = 1.0}) async {
    tester.view
      ..physicalSize = const Size(1080, 2340)
      ..devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = TestApp();
    await tester.pumpWidget(app.widget());
    await tester.pumpAndSettle();
    return app;
  }

  Future<void> close(WidgetTester tester, TestApp app) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await app.db.close();
  }

  /// Scrolls the target into view first: at 1.3× text many controls start below the fold.
  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> typeInto(WidgetTester tester, Finder finder, String text) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.enterText(finder, text);
    await tester.pumpAndSettle();
  }

  /// Lets async chains that wait on timers (Dio, Drift) finish inside the fake clock.
  Future<void> drain(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Saving a count shows a 5 s snackbar with Undo; the upload starts when it closes.
  Future<void> waitForUpload(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await drain(tester);
  }

  Future<List<SyncLogEntry>> syncLog(TestApp app) async =>
      (await app.db.select(app.db.syncLog).get())..sort((a, b) => b.id.compareTo(a.id));

  Future<void> signIn(WidgetTester tester, {required bool manager}) async {
    if (manager) {
      await tapOn(tester, find.text('Area manager'));
    }
    await tapOn(tester, find.widgetWithText(FilledButton, 'Sign in'));
    await drain(tester);
  }

  testWidgets('S01 shows the demo disclosure and passes tap-target and contrast guidelines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final app = await launch(tester);
    expect(
      find.text('Demo accounts · simulated data for a fictional retail chain.'),
      findsOneWidget,
    );
    expect(find.text('Demo/offline mock mode'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
    await close(tester, app);
  });

  testWidgets('wrong password shows the localized server message', (tester) async {
    final app = await launch(tester);
    await typeInto(tester, find.widgetWithText(TextFormField, 'Password'), 'nope');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Sign in'));
    expect(find.text('Username or password is incorrect.'), findsOneWidget);
    await close(tester, app);
  });

  testWidgets('language switches live between English and Indonesian', (tester) async {
    final app = await launch(tester);
    expect(find.text('Sign in to ParLine'), findsOneWidget);
    await tapOn(tester, find.text('ID'));
    expect(find.text('Masuk ke ParLine'), findsOneWidget);
    expect(await app.db.readSettings(), containsPair('language', 'id'));
    await close(tester, app);
  });

  testWidgets('staff at 1.3×: home, inventory, count sheet, outbox and sync', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await launch(tester, textScale: 1.3);
    await signIn(tester, manager: false);

    // S05 Home: the hero and the 2 × 2 status tiles come first, so at 1.3× the urgent list
    // starts below the fold.
    expect(find.textContaining('Central Plaza'), findsOneWidget);
    expect(find.text('Needs attention'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.scrollUntilVisible(
      find.text('Most urgent now'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Most urgent now'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    // S06 Inventory
    await tapOn(tester, find.text('Inventory').last);
    expect(find.textContaining('All 50'), findsOneWidget);
    await typeInto(tester, find.byType(TextField).first, 'Butter Croissant');
    expect(
      find.descendant(of: find.byType(InventoryRow), matching: find.text('Butter Croissant')),
      findsOneWidget,
    );

    // S08 Count sheet
    await tapOn(tester, find.widgetWithText(TextButton, 'Count').first);
    expect(find.text('System: 12 pcs · v1'), findsOneWidget);
    await typeInto(tester, find.widgetWithText(TextField, 'Counted quantity'), '3');
    expect(find.text('Much lower than expected (~12). Double-check?'), findsOneWidget);
    await tapOn(tester, find.widgetWithText(FilledButton, 'Save count'));
    expect(find.text('Saved on this phone · will sync'), findsOneWidget);
    expect(find.text('Pending sync'), findsWidgets);
    final queued = await app.db.outboxFor('staff.central');
    expect(queued.single.state, OutboxState.pending);

    // The upload starts when the snackbar closes (Undo stays possible until then).
    await waitForUpload(tester);
    final synced = await app.db.outboxFor('staff.central');
    expect(synced.single.state, OutboxState.synced);
    expect(synced.single.serverQty, 3);

    // S10 Outbox
    await tapOn(tester, find.text('Outbox').last);
    expect(find.text('Synced'), findsWidgets);
    expect(
      find.text('Everything\'s synced. Counts you save offline will wait here.'),
      findsNothing,
    );
    handle.dispose();
    await close(tester, app);
  });

  testWidgets('conflict from another device is resolved with "keep my count"', (tester) async {
    final app = await launch(tester);
    await signIn(tester, manager: false);
    await tapOn(tester, find.text('Inventory').last);
    await typeInto(tester, find.byType(TextField).first, mockConflictSkuId);
    await tapOn(tester, find.widgetWithText(TextButton, 'Count').first);
    await typeInto(tester, find.widgetWithText(TextField, 'Counted quantity'), '9');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Save count'));
    await waitForUpload(tester);

    final entries = await app.db.outboxFor('staff.central');
    expect(entries.single.state, OutboxState.conflict);
    await tapOn(tester, find.text('Outbox').last);
    expect(find.text('Needs review'), findsWidgets);
    await tapOn(tester, find.widgetWithText(TextButton, 'Review'));
    expect(find.text('This item changed while you were offline'), findsOneWidget);
    expect(find.text('Keep my count (9)'), findsOneWidget);
    expect(find.text('Use server count ($mockConflictRemoteQty)'), findsOneWidget);
    await tapOn(tester, find.text('Keep my count (9)'));
    expect(find.text('Your count will be sent again.'), findsOneWidget);
    await drain(tester);
    final resolved = await app.db.outboxFor('staff.central');
    expect(resolved.map((e) => e.state), containsAll([OutboxState.keptMine, OutboxState.synced]));
    await close(tester, app);
  });

  testWidgets('offline: counts queue locally and upload when the connection returns', (
    tester,
  ) async {
    final app = await launch(tester);
    await signIn(tester, manager: false);
    await tapOn(tester, find.text('Settings').last);
    await tapOn(tester, find.text('Simulate offline'));
    expect(find.textContaining("You're offline"), findsOneWidget);

    await tapOn(tester, find.text('Inventory').last);
    await tapOn(tester, find.widgetWithText(TextButton, 'Count').first);
    await tapOn(tester, find.widgetWithText(FilledButton, 'Save count'));
    await waitForUpload(tester);
    expect((await app.db.outboxFor('staff.central')).single.state, OutboxState.pending);
    expect(find.textContaining('1 count queued'), findsOneWidget);

    await tapOn(tester, find.text('Settings').last);
    await tapOn(tester, find.text('Simulate offline'));
    await drain(tester);
    expect((await app.db.outboxFor('staff.central')).single.state, OutboxState.synced);
    expect((await syncLog(app)).first.trigger, SyncTrigger.reconnect);
    await close(tester, app);
  });

  testWidgets('manager at 1.3×: overview, PO review and the reason sheet', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await launch(tester, textScale: 1.3);
    await signIn(tester, manager: true);

    // S12 Overview keeps the simulated-data disclosure visible.
    expect(
      find.text('Demo data — simulated for a fictional chain, not real business results.'),
      findsOneWidget,
    );
    expect(find.textContaining('at risk across 5 branches'), findsOneWidget);

    // S15 → S16
    await tapOn(tester, find.text('Orders').last);
    await tapOn(tester, find.textContaining('PO-1001'));
    expect(find.text('Approve order'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    await tapOn(tester, find.byTooltip('Increase').first);
    expect(find.text('Save changes (1)'), findsOneWidget);
    expect(find.textContaining('Changed from'), findsOneWidget);

    // S17 reason sheet: blank reason is refused locally.
    await tapOn(tester, find.text('Save changes (1)'));
    expect(find.text('Why are you changing this order?'), findsOneWidget);
    await tapOn(tester, find.widgetWithText(FilledButton, 'Save changes (1)').last);
    expect(find.text('Add a reason so the team knows why this changed.'), findsOneWidget);
    await tapOn(tester, find.text('Planned promotion'));
    await tapOn(tester, find.widgetWithText(FilledButton, 'Save changes (1)').last);
    expect(find.text('Changes saved and order approved'), findsOneWidget);
    expect(find.text('Reason: Planned promotion'), findsWidgets);
    handle.dispose();
    await close(tester, app);
  });

  testWidgets('manager drills into a forecast with its text summary and explanation', (
    tester,
  ) async {
    final app = await launch(tester);
    await signIn(tester, manager: true);
    await tapOn(tester, find.text('Central Plaza'));
    expect(find.text('Review draft PO-1001'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Butter Croissant'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tapOn(tester, find.text('Butter Croissant'));
    expect(find.textContaining('Next 7 days: about'), findsOneWidget);
    expect(find.text('Why this number?'), findsWidgets);
    await tapOn(tester, find.text('Stock cover'));
    expect(find.textContaining('Band = summed daily'), findsOneWidget);
    await tapOn(tester, find.text('Show as list'));
    expect(find.text('Show chart'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Backtest p90 coverage'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Backtest p90 coverage: 90.7 %'), findsOneWidget);
    await close(tester, app);
  });

  testWidgets('approving a draft puts it on order, so the branch shows lower recommendations', (
    tester,
  ) async {
    final app = await launch(tester);
    await signIn(tester, manager: true);
    await tapOn(tester, find.text('Central Plaza'));
    Finder recommended(String quantity) => find.descendant(
      of: find.ancestor(of: find.text('Butter Croissant'), matching: find.byType(ListTile)),
      matching: find.text(quantity),
    );
    await tester.scrollUntilVisible(
      find.text('Butter Croissant'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(recommended('60 pcs'), findsOneWidget);

    await tapOn(tester, find.text('Review draft PO-1001'));
    await tapOn(tester, find.widgetWithText(FilledButton, 'Approve order'));
    await drain(tester);
    expect(find.text('Order approved'), findsOneWidget);

    // Back on the branch: the 60 croissants are on order now. The server recomputes the next
    // order from that (24 here, from backend/data/reorder.py); mock mode does the same.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await drain(tester);
    await tester.scrollUntilVisible(
      find.text('Butter Croissant'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(recommended('60 pcs'), findsNothing);
    expect(recommended('24 pcs'), findsOneWidget);
    await close(tester, app);
  });

  testWidgets('manager accuracy panel reads metrics in the fixed method order', (tester) async {
    final app = await launch(tester);
    await signIn(tester, manager: true);
    await tapOn(tester, find.text('Accuracy').last);
    expect(find.text('p90 coverage by method'), findsOneWidget);
    final naive = tester.getTopLeft(find.text('Seasonal naive').first).dy;
    final conformal = tester.getTopLeft(find.text('LightGBM + conformal').first).dy;
    expect(naive, lessThan(conformal));
    expect(find.text('90.7 %'), findsWidgets);
    await close(tester, app);
  });
}
