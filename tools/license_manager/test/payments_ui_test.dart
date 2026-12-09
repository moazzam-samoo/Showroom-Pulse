import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:license_admin/license_admin.dart';
import 'package:license_admin/payment_ledger.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:license_manager/src/app.dart';
import 'package:license_manager/src/manager_controller.dart';
import 'package:showroom_license/showroom_license.dart';

/// LM02 (move license, a showroom's payments) and LM03 (Payments tab).
void main() {
  final keys = LicenseKeys.generate();
  late MemoryDocStore store;
  late ShowroomRepository repo;
  late ManagerController controller;

  ShowroomInput input(String name, String pc) =>
      ShowroomInput(name: name, owner: 'Owner $name', phone: '0300-1234567', devices: [pc]);

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(controller.refresh);
    await tester.pumpWidget(LicenseManagerApp(controller: controller));
    await tester.pumpAndSettle();
  }

  Future<void> tapAndWait(WidgetTester tester, Finder f) async {
    await tester.runAsync(() async {
      await tester.tap(f);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
  }

  setUp(() {
    store = MemoryDocStore();
    repo = ShowroomRepository(store, privateKey: keys.privateKey, clock: () => DateTime(2026, 12, 10));
    controller = ManagerController(repository: repo, paymentLedger: PaymentLedger(store), publicKey: keys.publicKey);
  });

  testWidgets('renew with method and TID: in the showroom\'s payments and the Payments tab', (tester) async {
    await tester.runAsync(() => repo.create(input('Far Motors', 'PC-A'), period: '+1m', amount: 2000, method: 'cash'));
    await pumpApp(tester);
    await tester.tap(find.text('Far Motors').first);
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('detail-payments')), matching: find.text('New license')),
        findsOneWidget);

    await tester.tap(find.byKey(const Key('renew')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('r-amount')), '12000');
    await tester.tap(find.byKey(const Key('r-method')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('JazzCash').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('r-tid')), 'T-555');
    await tapAndWait(tester, find.byKey(const Key('r-confirm')));

    final payments = find.byKey(const Key('detail-payments'));
    expect(find.descendant(of: payments, matching: find.text('Renewal')), findsOneWidget);
    expect(find.descendant(of: payments, matching: find.text('JazzCash · TID T-555')), findsOneWidget);
    expect(find.descendant(of: payments, matching: find.text('Total paid: Rs 14,000')), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab-payments')));
    await tester.pumpAndSettle();
    final dec = find.byKey(const Key('month-2026-12'));
    expect(find.descendant(of: dec, matching: find.text('Rs 14,000')), findsOneWidget);
    expect(find.descendant(of: dec, matching: find.text('2 payments')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('ledger')), matching: find.text('T-555')), findsOneWidget);
  });

  testWidgets('Payments tab: a month card filters the list', (tester) async {
    store.docs['billing_log/c1'] = {
      'at': DateTime.utc(2026, 11, 5), 'action': 'paid', 'target': 'ws-1',
      'detail': 'Rana Motors: Pro Yearly, Rs 24,000, until 2027-11-05',
    };
    await tester.runAsync(() => repo.create(input('Far Motors', 'PC-A'), period: '+1m', amount: 2000));
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('tab-payments')));
    await tester.pumpAndSettle();
    expect(find.text('All payments (2)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('month-2026-11')));
    await tester.pumpAndSettle();
    expect(find.text('Nov 2026 (1)'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('ledger')), matching: find.text('Rana Motors')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('ledger')), matching: find.text('Far Motors')), findsNothing);
  });

  testWidgets('Payments tab is empty without payments', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('tab-payments')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('payments-empty')), findsOneWidget);
  });

  testWidgets('Move license: new PC published, old PC suspended, counted', (tester) async {
    await tester.runAsync(() => repo.create(input('Far Motors', 'PC-A'), period: '+1m'));
    await pumpApp(tester);
    await tester.tap(find.text('Far Motors').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('moveLicense')));
    await tester.pumpAndSettle();
    expect(find.text('Not moved in the last 12 months.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('m-to')), 'pc-b');
    await tester.enterText(find.byKey(const Key('m-note')), 'new motherboard');
    await tapAndWait(tester, find.byKey(const Key('m-confirm')));

    LicenseData lic(String pc) => LicenseToken.verify(store.docs['licenses/$pc']!['token'] as String, keys.publicKey);
    expect(lic('PC-B').suspended, isFalse);
    expect(lic('PC-A').suspended, isTrue);
    expect(find.text('Moved'), findsWidgets);
    expect(find.text('1 time in the last 12 months'), findsOneWidget);
    expect(find.textContaining('PC PC-A → PC-B. new motherboard'), findsOneWidget);

    await tester.tap(find.byKey(const Key('moveLicense')));
    await tester.pumpAndSettle();
    expect(find.text('Moved 1 time in the last 12 months.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('m-to')), 'PC-B');
    await tapAndWait(tester, find.byKey(const Key('m-confirm')));
    expect(find.byKey(const Key('m-error')), findsOneWidget);
  });
}
// Authored by: Moazzam Samoo
