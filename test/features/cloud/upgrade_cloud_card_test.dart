import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_offer.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/upgrade_cloud_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/upgrade_cloud_card.dart';

import '../../helpers/pump.dart';

class _Plans implements PlanSource {
  _Plans(this.docs, [this.cfg]);
  Map<String, Map<String, Object?>> docs;
  Map<String, Object?>? cfg;
  bool offline = false;

  @override
  Future<Map<String, Map<String, Object?>>> plans() async {
    if (offline) throw Exception('unavailable');
    return docs;
  }

  @override
  Future<Map<String, Object?>?> config() async {
    if (offline) throw Exception('unavailable');
    return cfg;
  }
}

/// Screen 1, the Upgrade to Cloud card in Settings (plan §4.6, W1).
void main() {
  late _Plans source;
  late bool lifetime;
  late int opened;

  Map<String, Object?> plan(String name, int monthly, int yearly, int order, {int phones = 1}) => {
        'name': name,
        'prices': {'monthly': monthly, 'sixMonths': monthly * 5, 'yearly': yearly},
        'phones': phones,
        'branches': 1,
        'staff': 2,
        'support': 'normal',
        'active': true,
        'order': order,
      };

  UpgradeCloudController make() => UpgradeCloudController(
        source: source,
        isLifetime: () => lifetime,
        onGoOnline: () => opened++,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    source = _Plans({'b': plan('Basic', 1500, 14000, 0), 'p': plan('Pro', 3000, 28000, 1, phones: 3)},
        {'trialDays': 15, 'lifetimeDiscountPercent': 20});
    lifetime = false;
    opened = 0;
  });
  tearDown(Get.reset);

  group('controller', () {
    test('loads the plans; a new PC has not started', () async {
      final c = make();
      await c.load();
      expect(c.offer.value!.plans.map((p) => p.name), ['Basic', 'Pro']);
      expect((c.offline.value, c.stage.value), (false, CloudStage.notStarted));
    });

    test('Turn off Cloud remembers a paid plan (not a trial); going online again forgets it', () async {
      final prefs = await SharedPreferences.getInstance();
      await UpgradeCloudController.rememberPlan(
          CloudSubscription.fromDoc({'trialEndsAt': '2026-12-21', 'deleteAt': '2026-12-26'}));
      expect(prefs.getString(UpgradeCloudController.rememberedPlanKey), isNull, reason: 'a trial is not kept');
      await UpgradeCloudController.rememberPlan(CloudSubscription.fromDoc({
        'trialEndsAt': '2026-11-20',
        'deleteAt': '2026-11-25',
        'paidUntil': '2027-12-05',
        'planName': 'Pro',
        'period': 'yearly',
        'phones': 3,
        'branches': 2,
        'staff': 5,
        'support': 'priority',
      }), email: 'ali@x.pk');
      final c = make();
      await c.load();
      final r = c.remembered.value!;
      expect((r.plan, r.name, r.phones, r.branches, r.staff, r.prioritySupport, r.email),
          ('Pro · Yearly', 'Pro', 3, 2, 5, true, 'ali@x.pk'));
      await prefs.setString(CloudAccount.workspaceKey, 'ws-1');
      await prefs.setString(CloudAccount.uploadApprovedKey, 'ws-1');
      await c.load();
      expect(prefs.getString(UpgradeCloudController.rememberedPlanKey), isNull);
    });

    test('no internet: offline, and Retry loads them later', () async {
      source.offline = true;
      final c = make();
      await c.load();
      expect((c.offline.value, c.offer.value), (true, null));
      source.offline = false;
      await c.load();
      expect(c.offline.value, isFalse);
      expect(c.offer.value, isNotNull);
    });

    test('half way, but the online login was deleted: the card starts over with the plans', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(CloudAccount.lastStepKey, GoOnlineStep.waitingApproval.name);
      final c = UpgradeCloudController(
        source: source,
        isLifetime: () => lifetime,
        onGoOnline: () {},
        checkStatus: () async {
          await prefs.remove(CloudAccount.lastStepKey); // what CloudAccount.status does then
          return GoOnlineStep.account;
        },
      );
      await c.load();
      expect(c.stage.value, CloudStage.notStarted);
    });

    test('opening Cloud while Go Online is half way goes straight back into it; Back to Cloud stays', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(CloudAccount.lastStepKey, GoOnlineStep.waitingApproval.name);
      final c = make();
      await c.load(open: true);
      expect(opened, 1);
      await c.load(); // Back to Cloud
      expect(opened, 1);
    });

    test('a wizard left half way is "in progress"; online is "connected"', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(CloudAccount.lastStepKey, GoOnlineStep.waitingApproval.name);
      final c = make();
      await c.load();
      expect(c.stage.value, CloudStage.inProgress);
      await prefs.setString(CloudAccount.workspaceKey, 'ws-1');
      await prefs.setString(CloudAccount.uploadApprovedKey, 'ws-1');
      await c.load();
      expect(c.stage.value, CloudStage.connected);
    });
  });

  test('a PC that is online shows its panel at once: no online check, no Upgrade card first (N12)', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(CloudAccount.lastStepKey, GoOnlineStep.connected.name);
    await prefs.setString(CloudAccount.workspaceKey, 'ws-1');
    await prefs.setString(CloudAccount.uploadApprovedKey, 'ws-1');
    var asked = 0;
    final c = UpgradeCloudController(
      source: source,
      isLifetime: () => lifetime,
      onGoOnline: () {},
      checkStatus: () {
        asked++;
        return Completer<GoOnlineStep>().future; // the internet is slow
      },
    );
    expect(c.known.value, isFalse, reason: 'nothing is shown before the stage is known');
    unawaited(c.load());
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect((c.known.value, c.stage.value), (true, CloudStage.connected));
    expect(asked, 0);
  });

  test('half way: the stage is shown from this PC first, then checked online', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(CloudAccount.lastStepKey, GoOnlineStep.waitingApproval.name);
    final c = UpgradeCloudController(
      source: source,
      isLifetime: () => lifetime,
      onGoOnline: () {},
      checkStatus: () => Completer<GoOnlineStep>().future,
    );
    unawaited(c.load());
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect((c.known.value, c.stage.value), (true, CloudStage.inProgress));
  });

  group('card', () {
    Future<UpgradeCloudController> pump(WidgetTester tester, {bool dark = false, Size? size}) async {
      final c = Get.put(make());
      await tester.runAsync(c.load);
      await pumpWidgetInApp(tester, const UpgradeCloudCard(), dark: dark, size: size ?? const Size(1400, 900));
      return c;
    }

    testWidgets('benefits, the free trial, categories with their monthly prices and Go Online', (tester) async {
      await pump(tester);
      expect(find.textContaining('phone'), findsWidgets);
      expect(find.textContaining('keeps working'), findsOneWidget);
      expect(find.textContaining('15 days free'), findsWidgets);
      expect(find.text('Basic'), findsOneWidget);
      expect(find.text('Rs. 1,500'), findsOneWidget);
      expect(find.text('Rs. 3,000'), findsOneWidget);
      expect(find.text('3 owner phones'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cloud.goOnline')));
      expect(opened, 1);
    });

    testWidgets('the period switch shows the 6 Months and Yearly prices, kept for Go Online', (tester) async {
      final c = await pump(tester);
      expect(find.byKey(const Key('cloud.period.monthly')), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('cloud.period.yearly')));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump(const Duration(milliseconds: 300));
      expect(c.period.value, BillingPeriod.yearly);
      expect(find.text('Rs. 28,000'), findsOneWidget);
      expect(find.text('Rs. 3,000'), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cloud_chosen_period'), 'yearly');
    });

    testWidgets('after Turn off Cloud with a paid plan: the plan is remembered, no trial is offered', (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(UpgradeCloudController.rememberedPlanKey,
          '{"plan":"Pro · Yearly","paidUntil":"2027-12-05","name":"Pro","phones":3,"branches":2,"staff":5,"priority":false}');
      await pump(tester);
      expect(find.byKey(const Key('cloud.pausedPlan')), findsOneWidget);
      expect(find.text('Upgrade to Cloud'), findsNothing, reason: 'a paid owner is not sold Cloud again');
      expect(find.text('Cloud is off'), findsOneWidget);
      expect(find.text('Pro · Yearly'), findsOneWidget);
      expect(find.textContaining('Paid until 5 Dec 2027'), findsOneWidget);
      expect(find.text('3 owner phones'), findsOneWidget);
      expect(find.textContaining('nothing is set up again'), findsOneWidget);
      expect(find.byKey(const Key('cloud.plan.trial')), findsNothing);
      expect(find.text('Sign in to turn Cloud on'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cloud.goOnline')));
      expect(opened, 1);
    });

    testWidgets('choose a plan here: the free trial first and chosen; a tap picks a plan, kept for Go Online',
        (tester) async {
      final c = await pump(tester);
      expect(find.byKey(const Key('cloud.plan.trial')), findsOneWidget);
      expect(find.text('Start free trial'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('cloud.plan.p')));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump(const Duration(milliseconds: 300));
      expect(c.choice.value, 'p');
      expect(find.text('Continue with Pro · Monthly'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cloud_chosen_plan'), 'p', reason: 'Go Online opens with this plan chosen');

      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('cloud.plan.trial')));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump(const Duration(milliseconds: 300));
      expect(prefs.getString('cloud_chosen_plan'), isNull);
      expect(find.text('Start free trial'), findsOneWidget);
    });

    testWidgets('half way before approval: the plans are still shown, so the plan can be changed', (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(CloudAccount.lastStepKey, GoOnlineStep.waitingApproval.name);
      await pump(tester);
      expect(find.text('Go Online in progress'), findsOneWidget);
      expect(find.byKey(const Key('cloud.plan.trial')), findsOneWidget);
      expect(find.byKey(const Key('cloud.plan.p')), findsOneWidget);
    });

    testWidgets('a Lifetime license sees both prices and the discount', (tester) async {
      lifetime = true;
      await pump(tester);
      expect(find.text('Rs. 3,000'), findsOneWidget, reason: 'the full price, struck through');
      expect(find.text('Rs. 2,400'), findsOneWidget);
      expect(find.textContaining('20% off'), findsOneWidget);
    });

    testWidgets('offline: "Connect to the internet to see plans" with Retry', (tester) async {
      source.offline = true;
      final c = await pump(tester);
      expect(find.textContaining('Connect to the internet to see plans'), findsOneWidget);
      expect(find.byKey(const Key('cloud.goOnline')), findsOneWidget, reason: 'Go Online still works later');
      source.offline = false;
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('cloud.retryPlans')));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(c.offline.value, isFalse);
      expect(find.text('Basic'), findsOneWidget);
    });

    testWidgets('no plans yet: a note instead of an empty row', (tester) async {
      source.docs = {};
      await pump(tester);
      expect(find.textContaining('Prices will be shown here'), findsOneWidget);
    });

    testWidgets('half way: where Go Online stopped and Continue; once approved no plans; online: no offer',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(CloudAccount.lastStepKey, GoOnlineStep.waitingApproval.name);
      final c = await pump(tester);
      expect(find.text('Continue Go Online'), findsOneWidget);
      expect(find.text('Go Online in progress'), findsOneWidget);
      expect(find.textContaining('Waiting for approval'), findsOneWidget);
      await prefs.setString(CloudAccount.lastStepKey, GoOnlineStep.upload.name);
      await tester.runAsync(c.load);
      await tester.pump();
      expect(find.text('Basic'), findsNothing, reason: 'approved: the plan is no longer changed here');
      await prefs.setString(CloudAccount.workspaceKey, 'ws-1');
      await prefs.setString(CloudAccount.uploadApprovedKey, 'ws-1');
      await tester.runAsync(c.load);
      await tester.pump();
      expect(find.text('Your showroom is online'), findsOneWidget);
      expect(find.text('Go Online'), findsNothing);
    });

    for (final dark in [false, true]) {
      testWidgets('fits a narrow settings panel, ${dark ? 'dark' : 'light'}', (tester) async {
        lifetime = true;
        source.docs = {
          for (var i = 0; i < 4; i++) 'p$i': plan('Plan number $i', 3000 * (i + 1), 30000 * (i + 1), i),
        };
        await pump(tester, dark: dark, size: const Size(560, 900));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
// Authored by: Moazzam Samoo
