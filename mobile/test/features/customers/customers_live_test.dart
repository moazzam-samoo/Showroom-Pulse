import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/fixtures/fixture_ledger_builder.dart';
import 'package:showroom_pulse_mobile/data/pin_store.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/features/customers/customer_profile_screen.dart';
import 'package:showroom_pulse_mobile/features/customers/customers_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';
import 'package:showroom_sync/showroom_sync.dart';

import '../../data/record_samples.dart';
import '../../helpers/pump_app.dart';

void main() {
  final beat = Heartbeat(pcSeenAt: AppClock.fixture.now());
  final customer = RecordSamples.customer('customer-1',
      phone: '+92 (300) 123-4567', cnic: '35202-1234567-1');
  final cashBuyer = RecordSamples.customer('customer-2',
      name: 'Sara Khan',
      phone: '0321-9876543',
      cnic: '42101-1111111-3',
      registered: '2026-12-08');
  final contract = RecordSamples.contract('contract-1', paid: 7500000);
  final cash = RecordSamples.sale('cash', bikeUid: 'bike-2', total: 30000000);
  final terms = RecordSamples.sale('terms',
      type: 'installment', contractUid: 'contract-1', total: 20000000);
  final records = [
    customer,
    cashBuyer,
    contract,
    cash,
    terms,
    RecordSamples.bike('bike-1'),
    RecordSamples.bike('bike-2', variant: 'CD70')
  ];

  WorkspaceDataset map(Iterable<SyncRecord> records) => RecordMapper.toDataset([
        RecordSamples.settings(),
        for (final row in records)
          SyncRecord(
              type: row.type,
              uid: row.uid,
              branchId: row.branchId,
              data: RecordMapper.slim(row)!,
              deleted: row.deleted),
      ], workspace: 'ws-1', heartbeat: beat);

  late _Source source;
  Future<MockAppController> owner(
      WidgetTester tester, WorkspaceDataset? cache) async {
    late MockAppController controller;
    await tester.runAsync(() async {
      source = _Source(cache);
      final sessions = SessionStore.memory();
      await sessions.setSession(const SavedSession(
          ws: 'ws-1', showroom: 'Parity Motors', phoneName: 'Test phone'));
      controller = MockAppController(
          sessions: sessions,
          pin: PinStore.memory(),
          ownerSourceFor: (_) => source);
      await controller.resumeAtStart();
    });
    addTearDown(controller.dispose);
    return controller;
  }

  testWidgets(
      'directory shows masked records newest first and finds name, full phone digits and CNIC prefix',
      (tester) async {
    final controller = await owner(tester, map(records));
    await pumpMobileWidget(tester,
        controller: controller, child: const CustomersScreen());

    expect(find.text('Main branch · 2 customers'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Sara Khan')).dy,
        lessThan(tester.getTopLeft(find.text('Ali Raza Khan')).dy));
    expect(find.textContaining('9230-•••4567'), findsOneWidget);
    expect(find.textContaining('35202-•••••••-1'), findsOneWidget);
    expect(find.textContaining('1234567'), findsNothing);
    expect(find.text('Cash buyer'), findsOneWidget);
    expect(find.textContaining('Rs 1,25,000'), findsOneWidget);
    expect(find.text('2 bikes'), findsOneWidget);

    for (final query in ['ali raza', '+92 300-1234567', '35202']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump();
      expect(find.text('Ali Raza Khan'), findsOneWidget);
      expect(find.text('Sara Khan'), findsNothing);
    }
  });

  testWidgets(
      'profile shows business and active EMI totals with sale and contract history',
      (tester) async {
    final controller = await owner(tester, map(records));
    await pumpMobileWidget(tester,
        controller: controller,
        child: const CustomerProfileScreen(customerUid: 'customer-1'));
    expect(find.text('Total business value'), findsOneWidget);
    expect(find.text('Rs 5,00,000'), findsOneWidget);
    expect(find.text('Active EMI remaining'), findsOneWidget);
    expect(find.text('Rs 1,25,000'), findsOneWidget);
    expect(find.text('Cash Purchase · Honda CD70'), findsOneWidget);
    expect(find.textContaining('Overdue'), findsOneWidget);
  });

  testWidgets(
      'offline shows a saved profile, and a refreshed tombstone removes it',
      (tester) async {
    final dataset = map(records);
    final controller = await owner(tester, dataset);
    source.next = Offline(dataset);
    await tester.runAsync(controller.refreshOwner);
    await pumpMobileWidget(tester,
        controller: controller,
        child: const CustomerProfileScreen(customerUid: 'customer-1'));
    expect(find.textContaining('Offline. Showing saved customer profile'),
        findsOneWidget);
    expect(find.text('Ali Raza Khan'), findsOneWidget);

    final tombstone =
        RecordSamples.rec('customer', customer.uid, const {}, deleted: true);
    source.next = Loaded(map([...records, tombstone]), beat, null);
    await tester.drag(find.byType(ListView), const Offset(0, 390));
    await tester.pumpAndSettle();
    expect(find.text('Customer not found'), findsOneWidget);
    expect(find.text('Ali Raza Khan'), findsNothing);
  });

  testWidgets(
      'Call sends the full international number to the dialer while the profile stays masked',
      (tester) async {
    final controller = await owner(tester, map(records));
    Uri? dialed;
    await pumpMobileWidget(tester,
        controller: controller,
        child: CustomerProfileScreen(
          customerUid: customer.uid,
          launchPhone: (uri) async {
            dialed = uri;
            return true;
          },
        ));

    await tester.tap(find.widgetWithText(OutlinedButton, 'Call'));
    await tester.pump();
    expect(dialed, Uri.parse('tel:+923001234567'));
    expect(find.textContaining('923001234567'), findsNothing);
    expect(find.textContaining('9230-•••4567'), findsOneWidget);
  });
}

class _Source implements WorkspaceSource {
  _Source(this.cache);

  final WorkspaceDataset? cache;
  late WorkspaceLoad next;

  @override
  Future<WorkspaceDataset?> cached() async => cache;

  @override
  Future<bool> hasNews() async => false;

  @override
  Future<WorkspaceLoad> refresh() async => next;
}
// Authored by: Moazzam Samoo
