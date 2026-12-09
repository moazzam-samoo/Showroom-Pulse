import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/license_admin.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:license_manager/src/app.dart';
import 'package:license_manager/src/manager_controller.dart';
import 'package:showroom_license/showroom_license.dart';

/// The "Plans" tab: the owner adds and edits Cloud plans and trial settings
/// in Firebase (plan §4.6).
void main() {
  final keys = LicenseKeys.generate();
  late MemoryDocStore store;
  late PlanRepository plans;
  late ManagerController controller;

  setUp(() {
    store = MemoryDocStore();
    plans = PlanRepository(store, clock: () => DateTime.utc(2026, 12, 5));
    controller = ManagerController(
      repository: ShowroomRepository(store, privateKey: keys.privateKey),
      planRepository: plans,
      publicKey: keys.publicKey,
    );
  });

  Future<void> pumpPlans(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1500, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(controller.refresh);
    await tester.pumpWidget(LicenseManagerApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-plans')));
    await tester.pumpAndSettle();
  }

  Future<void> tapAndWait(WidgetTester tester, Finder f) async {
    await tester.runAsync(() async {
      await tester.tap(f);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
  }

  Finder inRow(String plan, Finder f) =>
      find.descendant(of: find.byKey(Key('plan-$plan')), matching: f);

  testWidgets(
    'add a category: three prices and what it includes, saved in Firebase and listed with Lifetime prices',
    (tester) async {
      await pumpPlans(tester);
      expect(find.text('No plans yet. Add the first one.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('addPlan')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('plan-name')), 'Pro');
      await tester.enterText(find.byKey(const Key('plan-price-monthly')), '3,000');
      await tester.enterText(find.byKey(const Key('plan-price-sixMonths')), '15000');
      await tester.enterText(find.byKey(const Key('plan-price-yearly')), '28000');
      await tester.enterText(find.byKey(const Key('plan-phones')), '3');
      await tester.enterText(find.byKey(const Key('plan-branches')), '2');
      await tester.enterText(find.byKey(const Key('plan-staff')), '5');
      await tapAndWait(tester, find.byKey(const Key('plan-save')));

      final p = (await tester.runAsync(plans.list))!.single;
      expect(p.name, 'Pro');
      expect(
        (p.priceFor(BillingPeriod.monthly), p.priceFor(BillingPeriod.sixMonths), p.priceFor(BillingPeriod.yearly)),
        (3000, 15000, 28000),
      );
      expect((p.phones, p.branches, p.staff, p.prioritySupport), (3, 2, 5, false));
      expect(inRow('Pro', find.text('Monthly Rs 3,000')), findsOneWidget);
      expect(inRow('Pro', find.text('Yearly Rs 28,000')), findsOneWidget);
      expect(inRow('Pro', find.textContaining('Lifetime: Rs 2,400')), findsOneWidget, reason: '20% Lifetime discount');
      expect(inRow('Pro', find.text('3 phones · 2 branches · 5 staff · normal support')), findsOneWidget);
    },
  );

  testWidgets('priority support is a switch', (tester) async {
    await pumpPlans(tester);
    await tester.tap(find.byKey(const Key('addPlan')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('plan-name')), 'Max');
    await tester.enterText(find.byKey(const Key('plan-price-monthly')), '5000');
    await tester.tap(find.byKey(const Key('plan-priority')));
    await tapAndWait(tester, find.byKey(const Key('plan-save')));
    expect((await tester.runAsync(plans.list))!.single.prioritySupport, isTrue);
    expect(inRow('Max', find.textContaining('priority support')), findsOneWidget);
  });

  testWidgets('a wrong entry shows the error and saves nothing', (
    tester,
  ) async {
    await pumpPlans(tester);
    await tester.tap(find.byKey(const Key('addPlan')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('plan-name')), 'Basic');
    await tapAndWait(tester, find.byKey(const Key('plan-save')));

    expect(find.textContaining('Enter a price above 0 for at least one period'), findsOneWidget);
    expect(await tester.runAsync(plans.list), isEmpty);
  });

  testWidgets('edit a price, hide a plan, move it', (tester) async {
    await tester.runAsync(() async {
      await plans.add(
        const PlanInput(name: 'Basic', prices: {BillingPeriod.monthly: 1500}),
      );
      await plans.add(
        const PlanInput(name: 'Pro', prices: {BillingPeriod.monthly: 3000}),
      );
    });
    await pumpPlans(tester);

    await tester.tap(inRow('Basic', find.byTooltip('Edit')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('plan-price-monthly')))
          .controller!
          .text,
      '1500',
    );
    await tester.enterText(find.byKey(const Key('plan-price-monthly')), '1800');
    await tapAndWait(tester, find.byKey(const Key('plan-save')));
    expect(inRow('Basic', find.text('Monthly Rs 1,800')), findsOneWidget);

    await tapAndWait(tester, inRow('Basic', find.byType(Switch)));
    expect(
      (await tester.runAsync(
        () => plans.list(activeOnly: true),
      ))!.map((p) => p.name),
      ['Pro'],
    );
    expect(inRow('Basic', find.text('Hidden')), findsOneWidget);

    await tapAndWait(tester, inRow('Pro', find.byTooltip('Move up')));
    expect((await tester.runAsync(plans.list))!.map((p) => p.name), [
      'Pro',
      'Basic',
    ]);
  });

  testWidgets(
    'trial settings: 15 / 5 / 20% by default, saved to billing/config',
    (tester) async {
      await pumpPlans(tester);
      String text(String key) =>
          tester.widget<TextField>(find.byKey(Key(key))).controller!.text;
      expect(
        (text('trialDays'), text('deleteAfterDays'), text('lifetimeDiscount')),
        ('15', '5', '20'),
      );

      await tester.enterText(find.byKey(const Key('trialDays')), '30');
      await tester.enterText(find.byKey(const Key('lifetimeDiscount')), '25');
      await tester.ensureVisible(find.byKey(const Key('saveBilling')));
      await tapAndWait(tester, find.byKey(const Key('saveBilling')));

      final c = await tester.runAsync(plans.config);
      expect(
        (c!.trialDays, c.deleteAfterDays, c.lifetimeDiscountPercent),
        (30, 5, 25),
      );
      expect(find.text('Trial settings saved.'), findsOneWidget);
    },
  );

  testWidgets('where owners pay: saved with the trial settings', (tester) async {
    await pumpPlans(tester);
    await tester.enterText(find.byKey(const Key('payJazzCash')), '0300-1234567');
    expect(find.byKey(const Key('payEasyPaisa')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('payBankName')), 'Meezan Bank');
    await tester.enterText(find.byKey(const Key('payAccountTitle')), 'Moazzam Samoo');
    await tester.enterText(find.byKey(const Key('payAccountNumber')), 'PK00MEZN0000000000000000');
    await tester.ensureVisible(find.byKey(const Key('saveBilling')));
    await tapAndWait(tester, find.byKey(const Key('saveBilling')));
    final c = await tester.runAsync(plans.config);
    expect((c!.jazzCash, c.easyPaisa, c.bankName, c.accountTitle, c.accountNumber),
        ('0300-1234567', '', 'Meezan Bank', 'Moazzam Samoo', 'PK00MEZN0000000000000000'));
    expect(c.trialDays, 15, reason: 'the other settings are kept');
  });

  testWidgets('where owners pay: account titles for JazzCash and EasyPaisa, and the bank IBAN', (tester) async {
    await pumpPlans(tester);
    await tester.enterText(find.byKey(const Key('payJazzCash')), '0300-1234567');
    await tester.enterText(find.byKey(const Key('payJazzCashTitle')), 'Moazzam Samoo');
    await tester.enterText(find.byKey(const Key('payEasyPaisaTitle')), 'M. Samoo');
    await tester.enterText(find.byKey(const Key('payBankName')), 'Meezan Bank');
    await tester.enterText(find.byKey(const Key('payIban')), 'PK36MEZN0001010123456789');
    await tester.ensureVisible(find.byKey(const Key('saveBilling')));
    await tapAndWait(tester, find.byKey(const Key('saveBilling')));
    final c = await tester.runAsync(plans.config);
    expect((c!.jazzCashTitle, c.easyPaisaTitle, c.iban), ('Moazzam Samoo', 'M. Samoo', 'PK36MEZN0001010123456789'));
  });

  testWidgets('Windows license sales: Lifetime price, extension prices and WhatsApp saved', (tester) async {
    await pumpPlans(tester);
    String text(String key) => tester.widget<TextField>(find.byKey(Key(key))).controller!.text;
    expect((text('lifetimePrice'), text('whatsapp')), ('0', '0323-2224008'));

    await tester.enterText(find.byKey(const Key('lifetimePrice')), '15000');
    await tester.enterText(find.byKey(const Key('extendMonthly')), '1500');
    await tester.enterText(find.byKey(const Key('extendYearly')), '9000');
    await tester.enterText(find.byKey(const Key('whatsapp')), '03001234567');
    await tester.ensureVisible(find.byKey(const Key('saveBilling')));
    await tapAndWait(tester, find.byKey(const Key('saveBilling')));

    final c = await tester.runAsync(plans.config);
    expect((c!.lifetimePricePkr, c.extensionMonthly, c.extensionSixMonths, c.extensionYearly), (15000, 1500, 0, 9000));
    expect(c.whatsapp, '0300-1234567');
    expect(c.trialDays, 15, reason: 'the other settings are kept');
  });

  testWidgets('a wrong WhatsApp number is refused with a message', (tester) async {
    await pumpPlans(tester);
    await tester.enterText(find.byKey(const Key('whatsapp')), '12345');
    await tester.ensureVisible(find.byKey(const Key('saveBilling')));
    await tapAndWait(tester, find.byKey(const Key('saveBilling')));
    expect(find.text('Enter the WhatsApp number as 03XX-XXXXXXX.'), findsOneWidget);
    expect((await tester.runAsync(plans.config))!.whatsapp, '0323-2224008');
  });

  testWidgets('the Showrooms tab is still the first screen', (tester) async {
    tester.view.physicalSize = const Size(1500, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(controller.refresh);
    await tester.pumpWidget(LicenseManagerApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('newShowroom')), findsOneWidget);
    expect(find.byKey(const Key('addPlan')), findsNothing);
  });
}

// Authored by: Moazzam Samoo
