import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/models/home_kpi.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/features/home/owner_home_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';
import 'package:showroom_sync/showroom_sync.dart';

import '../../data/record_samples.dart';
import '../../helpers/pump_app.dart';

void main() {
  Future<void> replace(WidgetTester tester, String current, String next) async {
    await tester.tap(find.byTooltip('Customize KPI cards'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Replace $current'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(next));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Home shows four KPI cards and saves replacements across launches',
      (tester) async {
    final sessions = SessionStore.memory();
    final controller = MockAppController(sessions: sessions)
      ..startOwnerSession();
    await pumpMobileWidget(tester,
        controller: controller, child: const OwnerHomeScreen());

    expect(find.byType(LongPressDraggable<HomeKpi>), findsNWidgets(4));
    expect(find.text('Installment Value'), findsNothing);
    final customize = tester.getCenter(find.text('Customize cards'));
    final showroom = tester.getCenter(find.text('Showroom'));
    expect(customize.dy, closeTo(showroom.dy, 2));
    expect(customize.dx, greaterThan(showroom.dx));
    expect(
        customize.dy, greaterThan(tester.getCenter(find.text('Due EMIs')).dy));
    await replace(tester, 'Monthly Sales', 'Total Profit');
    expect(find.text('Total Profit'), findsOneWidget);
    expect(find.text('Monthly Sales'), findsNothing);
    expect(find.byType(LongPressDraggable<HomeKpi>), findsNWidgets(4));

    final reopened = MockAppController(sessions: sessions)..startOwnerSession();
    await pumpMobileWidget(tester,
        controller: reopened, child: const OwnerHomeScreen());
    expect(find.text('Total Profit'), findsOneWidget);
    expect(find.text('Monthly Sales'), findsNothing);
  });

  testWidgets(
      'drag swaps Cash with Monthly Sales and applies the destination themes',
      (tester) async {
    final controller = MockAppController()..startOwnerSession();
    await pumpMobileWidget(tester,
        controller: controller, child: const OwnerHomeScreen());
    final cash = find.text('Available Cash');
    final sales = find.text('Monthly Sales');
    final cashColor = tester.widget<Text>(cash).style!.color;
    final salesColor = tester.widget<Text>(sales).style!.color;

    final gesture = await tester.startGesture(tester.getCenter(cash));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveTo(tester.getCenter(sales));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(cash).dy, lessThan(tester.getTopLeft(sales).dy));
    expect(tester.widget<Text>(cash).style!.color, salesColor);
    expect(tester.widget<Text>(sales).style!.color, cashColor);
  });

  testWidgets(
      'financial cards show the Windows ledger totals and open their detail sheets',
      (tester) async {
    final revenue = RecordSamples.investment('sale-profit', type: 'bikeSale');
    final records = [
      RecordSamples.rec('investment', revenue.uid,
          {...revenue.data, 'profitAmountPaisa': 125000}),
      RecordSamples.investment('maintenance',
          type: 'withdrawal', category: 'maintenance', amount: 35000),
      RecordSamples.investment('expense',
          type: 'withdrawal', category: 'expense', amount: 25000),
      RecordSamples.investment('personal',
          type: 'withdrawal', category: 'personalUse', amount: 10000),
      RecordSamples.investment('capital',
          type: 'withdrawal', category: 'partnership', amount: 90000),
    ];
    final controller = MockAppController()..startOwnerSession();
    controller.currentWorkspace.updateSnapshot(RecordMapper.toDataset([
      RecordSamples.settings(),
      for (final record in records)
        SyncRecord(
            type: record.type,
            uid: record.uid,
            branchId: record.branchId,
            data: RecordMapper.slim(record)!),
    ],
        workspace: 'ws-1',
        heartbeat: Heartbeat(pcSeenAt: AppClock.fixture.now())));
    await pumpMobileWidget(tester,
        controller: controller, child: const OwnerHomeScreen());

    for (final (current, card, detail, amount, row) in [
      (
        'Monthly Sales',
        'Total Profit',
        'Profit details',
        'Rs 1,250',
        'Cash sale'
      ),
      (
        'Total Profit',
        'Total Expenses',
        'Expense details',
        'Rs 700',
        'Personal use'
      ),
      (
        'Total Expenses',
        'Maintenance Spend',
        'Maintenance details',
        'Rs 350',
        'Maintenance'
      ),
    ]) {
      await replace(tester, current, card);
      expect(find.text(amount), findsWidgets);
      await tester.tap(find.text(card));
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: find.text(detail)),
          findsOneWidget);
      expect(
          find.descendant(of: sheet, matching: find.text(row)), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text('01 Sep 2026')),
          findsWidgets);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    }
  });
}
// Authored by: Moazzam Samoo
