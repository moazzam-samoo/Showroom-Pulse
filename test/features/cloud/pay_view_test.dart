import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_offer.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/pay_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/views/pay_view.dart';

import '../../helpers/pump.dart';
import 'pay_controller_test.dart' show MemoryProofs, testOffer;

/// Screen 3, Pay / Renew, on screen.
void main() {
  late MemoryProofs proofs;
  late PayController c;
  late bool lifetime;
  late CloudOffer offer;

  setUp(() {
    proofs = MemoryProofs();
    lifetime = false;
    offer = testOffer();
  });
  tearDown(Get.reset);

  Future<void> show(WidgetTester tester, {bool dark = false, Size size = const Size(1400, 900), String? planId}) async {
    c = Get.put(PayController(
      initialPlanId: planId,
      loadOffer: () async => offer,
      store: proofs,
      workspace: () async => 'ws-1',
      isLifetime: () => lifetime,
      pickImage: () async => null,
      shrink: (b) async => null,
    ));
    await c.load();
    await pumpWidgetInApp(tester, const PayPanel(), dark: dark, size: size);
  }

  testWidgets('the plans with their prices; the chosen way shows where to pay', (tester) async {
    await show(tester);
    expect(find.byKey(const Key('pay.plan.m')), findsOneWidget);
    expect(find.byKey(const Key('pay.plan.y')), findsOneWidget);
    expect(find.textContaining('3,000'), findsWidgets);
    expect(find.text('JazzCash number'), findsOneWidget);
    expect(find.text('0300-1234567'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pay.method.bank')));
    await tester.pump();
    expect(find.text('Account number'), findsOneWidget);
    expect(find.text('PK00MEZN0000'), findsOneWidget);
    expect(find.text('Meezan Bank'), findsWidgets);
  });

  testWidgets('where to pay: the amount stands out, each detail has a Copy button', (tester) async {
    await show(tester);
    expect(find.byKey(const Key('pay.sendAmount')), findsOneWidget);
    expect(find.byKey(const Key('pay.copy.JazzCash number')), findsOneWidget);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    await tester.tap(find.byKey(const Key('pay.copy.JazzCash number')));
    await tester.pump();
    expect(copied, '0300-1234567');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('each way to pay is a tile with its icon; a tap chooses it', (tester) async {
    await show(tester);
    for (final m in ['jazzCash', 'easyPaisa', 'bank']) {
      expect(find.descendant(of: find.byKey(Key('pay.method.$m')), matching: find.byType(Icon)), findsWidgets);
    }
    await tester.tap(find.byKey(const Key('pay.method.easyPaisa')));
    await tester.pump();
    expect(c.method.value?.name, 'easyPaisa');
  });

  testWidgets('each way shows its logo (JazzCash, EasyPaisa, Meezan Bank)', (tester) async {
    await show(tester);
    Finder logo(String m, String file) => find.descendant(
        of: find.byKey(Key('pay.method.$m')),
        matching: find.byWidgetPredicate(
            (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == 'assets/pay/$file'));
    expect(logo('jazzCash', 'jazzcash-com-pk-logo.png'), findsOneWidget);
    expect(logo('easyPaisa', 'easypaisa-com-pk-logo.png'), findsOneWidget);
    expect(logo('bank', 'meezan-bank-logo.png'), findsOneWidget);
  });

  testWidgets('another bank: the plain bank icon, not the Meezan logo', (tester) async {
    offer = CloudOffer.from({
      'm': {'name': 'Monthly', 'prices': {'monthly': 3000}, 'active': true},
    }, {'accountNumber': 'PK00HABB0000', 'bankName': 'HBL'});
    await show(tester);
    expect(find.descendant(of: find.byKey(const Key('pay.method.bank')), matching: find.byType(Image)), findsNothing);
    expect(find.descendant(of: find.byKey(const Key('pay.method.bank')), matching: find.byIcon(Icons.account_balance)),
        findsOneWidget);
  });

  testWidgets('opened from Go Online: the plan chosen there is already chosen here', (tester) async {
    await show(tester, planId: 'y');
    expect(c.plan.value?.id, 'y');
  });

  testWidgets('mid-plan: the own category says Renew, a higher one what is due today and the credit', (tester) async {
    offer = CloudOffer.from({
      'pro': {
        'name': 'Pro',
        'order': 2,
        'prices': {'monthly': 3000},
        'active': true
      },
      'max': {
        'name': 'Max',
        'order': 3,
        'prices': {'monthly': 5000},
        'active': true
      },
      'basic': {
        'name': 'Basic',
        'order': 1,
        'prices': {'monthly': 1500},
        'active': true
      },
    }, {
      'jazzCash': '0300-1234567'
    });
    c = Get.put(PayController(
      loadOffer: () async => offer,
      store: proofs,
      workspace: () async => 'ws-1',
      isLifetime: () => false,
      pickImage: () async => null,
      subscription: () => CloudSubscription.fromDoc({
        'trialEndsAt': '2026-11-20',
        'deleteAt': '2026-11-25',
        'paidFrom': '2026-12-05',
        'paidUntil': '2027-01-04',
        'planId': 'pro',
        'planName': 'Pro',
        'period': 'monthly',
        'pricePaidPkr': 3000,
      }),
      clock: () => DateTime(2026, 12, 20),
    ));
    await c.load();
    await pumpWidgetInApp(tester, const PayPanel());
    expect(find.byKey(const Key('pay.plan.basic')), findsNothing, reason: 'a lower plan waits for the renewal');
    expect(find.descendant(of: find.byKey(const Key('pay.plan.pro')), matching: find.text('Renew')), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('pay.plan.max')), matching: find.text('Rs. 3,500 today, Rs. 1,500 credit')),
        findsOneWidget);
  });

  testWidgets('a Lifetime PC sees the full and the discounted price', (tester) async {
    lifetime = true;
    await show(tester);
    expect(find.textContaining('2,400'), findsWidgets);
    expect(find.textContaining('Lifetime discount 20%'), findsWidgets);
  });

  testWidgets('send with the TID: the screen says the payment is being checked', (tester) async {
    await show(tester);
    await tester.tap(find.byKey(const Key('pay.plan.y')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('pay.tid')), 'TX-1');
    await tester.ensureVisible(find.byKey(const Key('pay.send')));
    await tester.tap(find.byKey(const Key('pay.send')));
    await tester.pump();
    expect(proofs.docs['ws-1']!['planId'], 'y');
    expect(find.byKey(const Key('pay.waiting')), findsOneWidget);
    expect(find.byKey(const Key('cloud.doneTick')), findsOneWidget);
    expect(find.text('Payment request sent'), findsOneWidget);
    expect(find.textContaining('When we approve it'), findsOneWidget);
    expect(find.textContaining('TX-1'), findsOneWidget);
    expect(find.byKey(const Key('pay.send')), findsNothing);
  });

  testWidgets('without the TID: the message, nothing sent', (tester) async {
    await show(tester);
    await tester.tap(find.byKey(const Key('pay.send')));
    await tester.pump();
    expect(find.textContaining('transaction ID'), findsWidgets);
    expect(proofs.docs, isEmpty);
  });

  testWidgets('a rejected payment shows the reason above the form', (tester) async {
    proofs.docs['ws-1'] = {'status': 'rejected', 'reason': 'TID not found', 'tid': 'T0'};
    await show(tester);
    expect(find.byKey(const Key('pay.rejected')), findsOneWidget);
    expect(find.textContaining('TID not found'), findsOneWidget);
    expect(find.byKey(const Key('pay.send')), findsOneWidget);
  });

  testWidgets('no way to pay set yet: says so', (tester) async {
    offer = testOffer(accounts: false);
    await show(tester);
    expect(find.byKey(const Key('pay.noAccounts')), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('fits the smallest window, ${dark ? 'dark' : 'light'}', (tester) async {
      lifetime = true;
      proofs.docs['ws-1'] = {'status': 'rejected', 'reason': 'TID not found', 'tid': 'T0'};
      await show(tester, dark: dark, size: const Size(800, 600));
      expect(tester.takeException(), isNull);
    });
  }
}
// Authored by: Moazzam Samoo
