import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_totals.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_upload.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/go_online_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/views/go_online_view.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import '../../helpers/pump.dart';
import 'cloud_fakes.dart';

/// Screen 2 on screen: the left stepper and each step's content.
void main() {
  late FakeCloudAuth auth;
  late MemoryTrialRequests requests;
  late CloudAccount account;
  late List<CloudUploadResult> uploads;
  late GoOnlineController c;

  const owner = OwnerDetails(showroom: 'Ali Motors', owner: 'Ali', phone: '0300-1234567', email: 'ali@x.pk');
  const synced = PublishRun(published: 5, deleted: 0, status: PublishStatus.synced);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    auth = FakeCloudAuth();
    requests = MemoryTrialRequests();
    account = CloudAccount(auth, requests, pcId: 'PC-1', branchId: 'b', clock: () => auth.now);
    uploads = [];
    c = Get.put(GoOnlineController(
      account: account,
      upload: (_) async => uploads.removeAt(0),
      fallbackDetails: const OwnerDetails(showroom: 'Ali Motors', owner: 'Ali', phone: '0300', email: ''),
      pollEvery: null,
    ));
  });
  tearDown(Get.reset);

  Future<void> pump(WidgetTester tester, {bool dark = false, Size size = const Size(1400, 900)}) async {
    await pumpWidgetInApp(tester, const GoOnlinePanel(), dark: dark, size: size);
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Approved and on the upload step, without the UI.
  Future<void> toUpload(WidgetTester tester) async {
    await tester.runAsync(() async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial();
      requests.docs['u1']!
        ..['status'] = 'approved'
        ..['workspace'] = 'ws-1';
      auth.claims = {'ws': 'ws-1', 'branch': 'b', 'role': 'authority', 'device': 'PC-1'};
      await c.refreshStatus();
    });
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('the stepper names the five steps', (tester) async {
    await pump(tester);
    for (final s in ['Account', 'Verify email', 'Free trial', 'Upload & check', 'Connected']) {
      expect(find.text(s), findsWidgets);
    }
  });

  testWidgets('Create account: the form signs up and shows where the link went', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('goOnline.showroom')), findsOneWidget);
    expect(
        tester.widget<TextField>(find.descendant(
            of: find.byKey(const Key('goOnline.showroom')), matching: find.byType(TextField))).controller!.text,
        'Ali Motors',
        reason: 'filled from the settings');
    await tester.enterText(find.byKey(const Key('goOnline.email')), 'ali@x.pk');
    await tester.enterText(find.byKey(const Key('goOnline.password')), 'secret123');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('goOnline.createAccount')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('ali@x.pk'), findsWidgets);
    expect(find.byKey(const Key('goOnline.sendAgain')), findsOneWidget);
  });

  testWidgets('a form problem is shown', (tester) async {
    await pump(tester);
    await tester.enterText(find.byKey(const Key('goOnline.email')), 'ali@x.pk');
    await tester.enterText(find.byKey(const Key('goOnline.password')), 'short');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('goOnline.createAccount')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Use a password of at least 8'), findsOneWidget);
  });

  testWidgets('"Sign in instead" asks only for email and password', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('goOnline.toSignIn')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('goOnline.showroom')), findsNothing);
    expect(find.byKey(const Key('goOnline.signIn')), findsOneWidget);
  });

  testWidgets('waiting for approval and a rejection with its reason', (tester) async {
    await tester.runAsync(() async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial();
      await c.refreshStatus();
    });
    await pump(tester);
    expect(find.textContaining('Waiting for approval'), findsOneWidget);
    requests.docs['u1']!
      ..['status'] = 'rejected'
      ..['reason'] = 'Please call us first';
    await tester.runAsync(c.refreshStatus);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Please call us first'), findsOneWidget);
    expect(find.byKey(const Key('goOnline.requestTrial')), findsOneWidget);
  });

  testWidgets('upload: the totals table, Approve only when everything matches', (tester) async {
    await pump(tester);
    await toUpload(tester);
    uploads.add(const CloudUploadResult(synced, [
      TotalsRow('Bikes in stock', 3, 2, money: false),
      TotalsRow('Cash: Personal', 500000, 500000),
    ]));
    await tester.runAsync(c.startUpload);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Bikes in stock'), findsOneWidget);
    expect(find.text('Rs. 5,000'), findsNWidgets(2));
    expect(find.textContaining('do not match'), findsOneWidget);
    final approve = tester.widget<ElevatedButton>(find.descendant(
        of: find.byKey(const Key('goOnline.approve')), matching: find.byType(ElevatedButton)));
    expect(approve.onPressed, isNull);
    expect(find.byKey(const Key('goOnline.retry')), findsOneWidget);
  });

  testWidgets('connected: Pair a phone is shown', (tester) async {
    await pump(tester);
    await toUpload(tester);
    uploads.add(const CloudUploadResult(synced, [TotalsRow('Bikes in stock', 3, 3, money: false)]));
    await tester.runAsync(() async {
      await c.startUpload();
      await c.approveTotals();
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('online'), findsWidgets);
    expect(find.byKey(const Key('goOnline.pairPhone')), findsOneWidget);
  });

  testWidgets('offline: a banner says the step may be old', (tester) async {
    await tester.runAsync(() async {
      await account.signUp(owner, 'secret123');
      auth.offline = true;
      await c.refreshStatus();
    });
    await pump(tester);
    expect(find.byKey(const Key('goOnline.offline')), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('fits the smallest window (800 wide), ${dark ? 'dark' : 'light'}', (tester) async {
      await pump(tester, dark: dark, size: const Size(800, 600));
      await toUpload(tester);
      uploads.add(const CloudUploadResult(synced, [TotalsRow('Outstanding installments', 13500025, 13500025)]));
      await tester.runAsync(c.startUpload);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });
  }
}
// Authored by: Moazzam Samoo
