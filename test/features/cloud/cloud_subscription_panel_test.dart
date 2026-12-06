import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_offer.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_status_service.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';
import 'package:tahir_showroom/app/features/cloud/domain/phone_pairing.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/cloud_subscription_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/cloud_banner.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/cloud_subscription_panel.dart';

import '../../helpers/pump.dart';

/// Screen 5, Cloud & Subscription (plan §4.6, W4), and the banner.
void main() {
  late CloudStatusService status;
  late int exports, turnOffs, turnedOff, pays, pairs, againOnline, signIns;
  late List<PairedPhone> phones;
  late List<String> revoked;
  late List<(String, BillingPeriod)> upgrades;
  final offer = CloudOffer.from({
    'basic': {
      'name': 'Basic',
      'order': 1,
      'prices': {'monthly': 1500, 'yearly': 14000},
      'active': true
    },
    'pro': {
      'name': 'Pro',
      'order': 2,
      'prices': {'monthly': 3000, 'yearly': 28000},
      'active': true
    },
    'max': {
      'name': 'Max',
      'order': 3,
      'prices': {'monthly': 5000, 'yearly': 48000},
      'active': true
    },
  }, null);

  CloudSubscription sub({String paidUntil = '', bool lifetime = false, String trialEnds = '2026-12-21'}) =>
      CloudSubscription.fromDoc({
        'trialEndsAt': trialEnds,
        'deleteAt': '2026-12-26',
        'paidUntil': paidUntil,
        'planName': paidUntil.isEmpty ? '' : 'Monthly',
        'lifetime': lifetime,
      });

  var limit = 1;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    status = Get.put(CloudStatusService(read: (_) async => null, every: null, clock: () => DateTime(2026, 12, 6)));
    exports = turnOffs = turnedOff = pays = pairs = againOnline = signIns = 0;
    phones = [];
    revoked = [];
    limit = 1;
    upgrades = [];
  });
  tearDown(Get.reset);

  CloudSubscriptionController controller({bool payable = false}) => Get.put(CloudSubscriptionController(
        status: status,
        backUp: () async {
          exports++;
          return r'C:\Users\me\Documents\ShowroomPulse\Backups\Backup_2026-12-06.showroompulse';
        },
        onGoOnlineAgain: () => againOnline++,
        onSignIn: () => signIns++,
        turnOff: () async => turnOffs++,
        onTurnedOff: () => turnedOff++,
        onPay: payable ? () => pays++ : null,
        listPhones: () async => phones,
        revokePhone: (uid) async => revoked.add(uid),
        onPairPhone: () => pairs++,
        phoneLimit: () async => limit,
        loadOffer: () async => offer,
        isLifetime: () => false,
        onUpgrade: (id, period) => upgrades.add((id, period)),
        clock: () => DateTime(2026, 12, 20),
      ));

  CloudSubscription paidOn(String planId, String name, {String period = 'yearly', int price = 28000}) =>
      CloudSubscription.fromDoc({
        'trialEndsAt': '2026-11-20',
        'deleteAt': '2026-11-25',
        'paidFrom': '2026-12-05',
        'paidUntil': '2027-12-05',
        'planId': planId,
        'planName': name,
        'period': period,
        'pricePaidPkr': price,
        'phones': 3,
        'branches': 2,
        'staff': 5,
        'support': 'normal',
      });

  testWidgets('trial: title, until, days left, the banner and the Lifetime note', (tester) async {
    status.subscription.value = sub(lifetime: true);
    controller();
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    expect(find.text('Cloud & Subscription'), findsOneWidget);
    expect(find.text('Free trial'), findsOneWidget);
    expect(find.textContaining('Free until 20 Dec 2026'), findsOneWidget);
    expect(find.text('Trial: 15 days left'), findsOneWidget);
    expect(find.textContaining('Lifetime'), findsOneWidget);
    expect(find.textContaining('No phones paired yet'), findsOneWidget);
  });

  testWidgets('signed out: says so (not offline), Sign in again opens the sign-in; no Renew or upgrades',
      (tester) async {
    status.subscription.value = paidOn('pro', 'Pro');
    status.signedOut.value = true;
    controller(payable: true);
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    await tester.pumpAndSettle();
    expect(find.textContaining('signed out of its online account'), findsOneWidget);
    expect(find.textContaining('You are offline'), findsNothing);
    expect(find.byKey(const Key('cloud.pay')), findsNothing);
    expect(find.byKey(const Key('cloud.upgrades')), findsNothing);
    await tester.tap(find.byKey(const Key('cloud.signIn')));
    expect(signIns, 1);
  });

  testWidgets('Pay / Renew calls the payment screen when there is one', (tester) async {
    status.subscription.value = sub();
    controller(payable: true);
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    await tester.tap(find.byKey(const Key('cloud.pay')));
    expect(pays, 1);
  });

  testWidgets('Back up this PC saves a backup that Settings → Database can restore, and says where', (tester) async {
    status.subscription.value = sub();
    final c = controller();
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    expect(find.text('Back up this PC'), findsOneWidget);
    expect(find.text('Export data'), findsNothing);
    await tester.tap(find.byKey(const Key('cloud.backup')));
    await tester.pump();
    expect(exports, 1);
    expect(c.message.value, contains('Backup_2026-12-06.showroompulse'));
    expect(find.textContaining('Settings → Database'), findsOneWidget);
  });

  testWidgets('the online copy was deleted: Go Online again', (tester) async {
    status.subscription.value =
        CloudSubscription.fromDoc({'trialEndsAt': '2026-11-16', 'deleteAt': '2026-11-21', 'deletedAt': '2026-11-21'});
    controller();
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    expect(find.textContaining('deleted'), findsWidgets);
    await tester.tap(find.byKey(const Key('cloud.goOnlineAgain')));
    expect(againOnline, 1);
  });

  testWidgets('a running plan: no Go Online again', (tester) async {
    status.subscription.value = sub();
    controller();
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    expect(find.byKey(const Key('cloud.goOnlineAgain')), findsNothing);
  });

  testWidgets('Turn off Cloud explains what happens and needs a confirm', (tester) async {
    status.subscription.value = sub();
    controller();
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    await tester.tap(find.byKey(const Key('cloud.turnOff')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('keeps all its data'), findsOneWidget);
    expect(find.textContaining('keeps working offline'), findsOneWidget);
    expect(find.textContaining('Your plan is not cancelled'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(turnOffs, 0);
    await tester.tap(find.byKey(const Key('cloud.turnOff')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('cloud.turnOffConfirm')));
    await tester.pump(const Duration(milliseconds: 400));
    expect((turnOffs, turnedOff), (1, 1));
  });

  testWidgets('offline: the last known plan with when it was checked', (tester) async {
    status.subscription.value = sub();
    status.offline.value = true;
    controller();
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    expect(find.textContaining('offline'), findsWidgets);
  });

  testWidgets('Phones: used of the plan limit; full, Pair a phone is off with a plain reason', (tester) async {
    status.subscription.value = sub();
    final c = controller();
    await tester.runAsync(c.loadPhones);
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    expect(find.text('0 / 1'), findsOneWidget);
    expect(tester.widget<AppButton>(find.byKey(const Key('cloud.pairPhone'))).onPressed, isNotNull);

    phones = [PairedPhone(uid: 'p1', name: 'Pixel 7', active: true, pairedAt: DateTime(2026, 12, 6))];
    await tester.runAsync(c.loadPhones);
    await tester.pump();
    expect(find.text('1 / 1'), findsOneWidget);
    expect(tester.widget<AppButton>(find.byKey(const Key('cloud.pairPhone'))).onPressed, isNull);
    expect(find.textContaining('Your plan includes 1 phone'), findsOneWidget);

    limit = 2;
    await tester.runAsync(c.loadPhones);
    await tester.pump();
    expect(find.text('1 / 2'), findsOneWidget);
    expect(tester.widget<AppButton>(find.byKey(const Key('cloud.pairPhone'))).onPressed, isNotNull);
  });

  testWidgets('Phones: none yet, Pair a phone opens the pairing screen', (tester) async {
    status.subscription.value = sub();
    final c = controller();
    await tester.runAsync(c.loadPhones);
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    expect(find.textContaining('No phones paired yet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cloud.pairPhone')));
    expect(pairs, 1);
  });

  testWidgets('Phones: the paired ones with Revoke after a confirm; revoked ones are not listed', (tester) async {
    phones = [
      PairedPhone(uid: 'p1', name: 'Pixel 7', active: true, pairedAt: DateTime(2026, 12, 6)),
      const PairedPhone(uid: 'p0', name: 'Old phone', active: false),
    ];
    status.subscription.value = sub();
    final c = controller();
    await tester.runAsync(c.loadPhones);
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    expect(find.text('Pixel 7'), findsOneWidget);
    expect(find.text('Old phone'), findsNothing);
    await tester.tap(find.byKey(const Key('cloud.revoke.p1')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('stops seeing'), findsOneWidget);
    phones = [const PairedPhone(uid: 'p1', name: 'Pixel 7', active: false)];
    await tester.tap(find.byKey(const Key('cloud.revokeConfirm')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(revoked, ['p1']);
    expect(find.text('Pixel 7'), findsNothing);
  });

  group('Your plan', () {
    testWidgets('the category, period, paid until with days left, and what it includes', (tester) async {
      status.subscription.value = paidOn('pro', 'Pro');
      final c = controller(payable: true);
      await tester.runAsync(c.loadPlans);
      await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
      expect(find.byKey(const Key('cloud.planBadge')), findsOneWidget);
      expect(find.text('Pro · Yearly'), findsOneWidget);
      expect(find.textContaining('Paid until 5 Dec 2027'), findsWidgets);
      expect(find.text('3 owner phones'), findsOneWidget);
      expect(find.textContaining('2 branches'), findsOneWidget);
      expect(find.textContaining('5 staff logins'), findsOneWidget);
      expect(find.text('Renew'), findsOneWidget);
    });

    testWidgets('only higher categories are offered, with what is due today and the credit', (tester) async {
      status.subscription.value = paidOn('pro', 'Pro');
      final c = controller(payable: true);
      await tester.runAsync(c.loadPlans);
      await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
      expect(find.byKey(const Key('cloud.upgrade.basic')), findsNothing);
      expect(find.byKey(const Key('cloud.upgrade.pro')), findsNothing);
      // 350 of 365 days left of Rs 28,000: Rs 26,849 credit.
      expect(
          find.descendant(
              of: find.byKey(const Key('cloud.upgrade.max')), matching: find.textContaining('Rs. 21,151 today')),
          findsOneWidget);
      await tester.tap(find.byKey(const Key('cloud.upgrade.max')));
      expect(upgrades, [('max', BillingPeriod.yearly)]);
    });

    testWidgets('on the top plan: no upgrades, it says so', (tester) async {
      status.subscription.value = paidOn('max', 'Max', price: 48000);
      final c = controller(payable: true);
      await tester.runAsync(c.loadPlans);
      await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
      expect(find.textContaining("You're on the top plan"), findsOneWidget);
      expect(find.byKey(const Key('cloud.upgrade.max')), findsNothing);
    });

    testWidgets('on the free trial: no upgrade list (Pay / Renew chooses the plan)', (tester) async {
      status.subscription.value = sub();
      final c = controller(payable: true);
      await tester.runAsync(c.loadPlans);
      await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
      expect(find.byKey(const Key('cloud.upgrades')), findsNothing);
    });
  });

  group('banner', () {
    testWidgets('nothing when the PC is not online', (tester) async {
      await pumpWidgetInApp(tester, const CloudBanner());
      expect(find.byType(Icon), findsNothing);
    });

    testWidgets('unpaid: sync stopped, the PC data is safe, Pay now', (tester) async {
      status.subscription.value = sub(trialEnds: '2026-12-01');
      controller(payable: true);
      await pumpWidgetInApp(tester, const CloudBanner());
      expect(find.textContaining('Sync stopped. Pay within 20 days'), findsOneWidget);
      expect(find.textContaining('safe'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cloud.bannerPay')));
      expect(pays, 1);
    });

    testWidgets('paid with weeks left: no banner', (tester) async {
      status.subscription.value = sub(paidUntil: '2027-03-01');
      await pumpWidgetInApp(tester, const CloudBanner());
      expect(find.byType(Icon), findsNothing);
    });
  });

  for (final dark in [false, true]) {
    testWidgets('the panel fits a narrow settings area, ${dark ? 'dark' : 'light'}', (tester) async {
      status.subscription.value = sub(trialEnds: '2026-12-01', lifetime: true);
      controller(payable: true);
      await pumpWidgetInApp(tester, const CloudSubscriptionPanel(), dark: dark, size: const Size(560, 900));
      expect(tester.takeException(), isNull);
    });
  }
}
// Authored by: Moazzam Samoo
