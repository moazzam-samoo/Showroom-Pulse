import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:license_admin/license_admin.dart';
import 'package:license_admin/license_request_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:license_manager/src/app.dart';
import 'package:license_manager/src/manager_controller.dart';
import 'package:showroom_license/showroom_license.dart';

/// LM01 · Requests tab: the website's trial, extension and Lifetime requests.
void main() {
  const pc = 'E5B8A756-64CE-40C9-9846-745D225D9E8C';
  final keys = LicenseKeys.generate();
  final today = DateTime.utc(2026, 12, 9);
  late MemoryDocStore store;
  late ManagerController controller;

  setUp(() {
    store = MemoryDocStore();
    final showrooms = ShowroomRepository(store, privateKey: keys.privateKey, clock: () => today);
    controller = ManagerController(
      repository: showrooms,
      planRepository: PlanRepository(store, clock: () => today),
      licenseRequestRepository: LicenseRequestRepository(store, showrooms, clock: () => today),
      publicKey: keys.publicKey,
    );
  });

  void ask(String id, {String kind = 'trial', String source = 'app', String pcId = pc}) {
    store.docs['license_requests/$id'] = {
      'uid': 'anon-1', 'kind': kind, 'pcId': pcId, 'pcSource': source, 'name': 'Bilal',
      'showroom': 'Bilal Autos', 'phone': '923211234567', 'city': 'Hyderabad',
      'status': 'pending', 'createdAt': DateTime.utc(2026, 12, 9, 5),
    };
    store.docs['license_request_locks/$pcId'] = {'requestId': id, 'uid': 'anon-1'};
  }

  Future<void> pumpRequests(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1500, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(controller.refresh);
    await tester.pumpWidget(LicenseManagerApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-requests')));
    await tester.pumpAndSettle();
  }

  Future<void> tapAndWait(WidgetTester tester, Finder f) async {
    await tester.runAsync(() async {
      await tester.tap(f);
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pumpAndSettle();
  }

  testWidgets('the tab shows how many requests wait, with the PC and where its ID came from', (tester) async {
    ask('r-1', source: 'typed');
    await pumpRequests(tester);
    expect(find.text('Requests (1)'), findsOneWidget);
    expect(find.text('Bilal Autos'), findsOneWidget);
    expect(find.textContaining(pc), findsWidgets);
    expect(find.byKey(const Key('typedPc')), findsOneWidget);
    expect(find.text('Approve trial'), findsOneWidget);
  });

  testWidgets('Approve trial issues the 15-day trial and moves the request to Done', (tester) async {
    ask('r-1');
    await pumpRequests(tester);
    await tester.tap(find.byKey(const Key('approveLicenseRequest')));
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.byKey(const Key('confirmApprove')));
    expect(find.textContaining('free trial until'), findsOneWidget);
    expect(store.docs['license_requests/r-1']!['status'], 'approved');
    final lic = LicenseToken.verify(store.docs['licenses/$pc']!['token'] as String, keys.publicKey);
    expect(lic.trial, isTrue);
    expect(find.text('Requests'), findsOneWidget, reason: 'nothing left to decide');
  });

  testWidgets('a Lifetime payment needs the TID; with it the license is Lifetime and the payment is logged', (tester) async {
    ask('r-1', kind: 'lifetime');
    await pumpRequests(tester);
    expect(find.text('Payment OK, approve'), findsOneWidget);
    await tester.tap(find.byKey(const Key('approveLicenseRequest')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('approveAmount')), '15000');
    await tapAndWait(tester, find.byKey(const Key('confirmApprove')));
    expect(find.byKey(const Key('approveError')), findsOneWidget, reason: 'no TID yet');
    expect(store.docs['licenses/$pc'], isNull);
    await tester.enterText(find.byKey(const Key('approveTid')), 'JC-778899');
    await tapAndWait(tester, find.byKey(const Key('confirmApprove')));
    final lic = LicenseToken.verify(store.docs['licenses/$pc']!['token'] as String, keys.publicKey);
    expect(lic.isLifetime, isTrue);
    final log = store.docs.entries.where((e) => e.key.startsWith('billing_log/')).single.value;
    expect((log['amountPkr'], log['tid'], log['method']), (15000, 'JC-778899', 'jazzcash'));
  });

  testWidgets('Reject asks for a reason and issues nothing', (tester) async {
    ask('r-1');
    await pumpRequests(tester);
    await tester.tap(find.byKey(const Key('rejectLicenseRequest')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('licenseRejectReason')), 'PC ID not confirmed');
    await tester.pump();
    await tapAndWait(tester, find.byKey(const Key('confirmLicenseReject')));
    expect(store.docs['license_requests/r-1']!['status'], 'rejected');
    expect(store.docs['licenses/$pc'], isNull);
    await tester.tap(find.byKey(const Key('requests-done')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rejected: PC ID not confirmed'), findsOneWidget);
  });

  testWidgets('Follow up lists trials ending in 3 days, with WhatsApp and Open showroom', (tester) async {
    await tester.runAsync(() async {
      await controller.repo.create(
          const ShowroomInput(name: 'Soon Autos', owner: 'Ali', phone: '0321-1234567', devices: ['PC-S']),
          period: '+2d', trial: true);
      await controller.repo.create(const ShowroomInput(name: 'Later Autos', devices: ['PC-L']),
          period: '+10d', trial: true);
    });
    await pumpRequests(tester);
    expect(find.text('Follow up (1)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('requests-followup')));
    await tester.pumpAndSettle();
    expect(find.text('Soon Autos'), findsOneWidget);
    expect(find.text('Later Autos'), findsNothing);
    expect(find.textContaining('2 days left'), findsOneWidget);
    final id = controller.followUps.single.id;
    expect(tester.widget<ButtonStyleButton>(find.byKey(Key('followup-whatsapp-$id'))).onPressed, isNotNull);
    await tapAndWait(tester, find.byKey(Key('followup-open-$id')));
    expect(controller.tab, 0);
    expect(controller.selectedId, id);
  });

  test('a new request after the first load is reported once; the first load is not', () async {
    final seen = <String>[];
    controller.onNewRequests = (fresh) => seen.addAll(fresh.map((r) => r.id));
    ask('r-1');
    await controller.refresh();
    expect(seen, isEmpty, reason: 'requests already there when the app opens');
    ask('r-2', pcId: 'PC-2');
    await controller.checkNewRequests();
    expect(seen, ['r-2']);
    expect(controller.openLicenseRequests, 2);
    await controller.checkNewRequests();
    expect(seen, ['r-2'], reason: 'told once');
  });
}

// Authored by: Moazzam Samoo
