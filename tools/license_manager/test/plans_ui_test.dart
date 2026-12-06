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
    'add a plan: it is saved in Firebase and listed with its Lifetime price',
    (tester) async {
      await pumpPlans(tester);
      expect(find.text('No plans yet. Add the first one.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('addPlan')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('plan-name')), 'Monthly');
      await tester.enterText(find.byKey(const Key('plan-days')), '30');
      await tester.enterText(find.byKey(const Key('plan-price')), '3,000');
      await tester.enterText(find.byKey(const Key('plan-phones')), '2');
      await tapAndWait(tester, find.byKey(const Key('plan-save')));

      final saved = await tester.runAsync(plans.list);
      expect(saved!.single.name, 'Monthly');
      expect(
        (saved.single.days, saved.single.pricePkr, saved.single.phones),
        (30, 3000, 2),
      );
      expect(inRow('Monthly', find.text('30 days')), findsOneWidget);
      expect(inRow('Monthly', find.text('Rs 3,000')), findsOneWidget);
      expect(
        inRow('Monthly', find.text('Rs 2,400')),
        findsOneWidget,
        reason: '20% Lifetime discount',
      );
    },
  );

  testWidgets('a duration chip fills the days', (tester) async {
    await pumpPlans(tester);
    await tester.tap(find.byKey(const Key('addPlan')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('days-365')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('plan-days')))
          .controller!
          .text,
      '365',
    );
  });

  testWidgets('a wrong entry shows the error and saves nothing', (
    tester,
  ) async {
    await pumpPlans(tester);
    await tester.tap(find.byKey(const Key('addPlan')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('plan-name')), 'Monthly');
    await tester.enterText(find.byKey(const Key('plan-days')), '30');
    await tester.enterText(find.byKey(const Key('plan-price')), '0');
    await tapAndWait(tester, find.byKey(const Key('plan-save')));

    expect(find.text('Enter a price above 0.'), findsOneWidget);
    expect(await tester.runAsync(plans.list), isEmpty);
  });

  testWidgets('edit a price, hide a plan, move it', (tester) async {
    await tester.runAsync(() async {
      await plans.add(
        const PlanInput(name: 'Monthly', days: 30, pricePkr: 3000),
      );
      await plans.add(
        const PlanInput(name: 'Yearly', days: 365, pricePkr: 30000),
      );
    });
    await pumpPlans(tester);

    await tester.tap(inRow('Monthly', find.byTooltip('Edit')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('plan-price')))
          .controller!
          .text,
      '3000',
    );
    await tester.enterText(find.byKey(const Key('plan-price')), '3500');
    await tapAndWait(tester, find.byKey(const Key('plan-save')));
    expect(inRow('Monthly', find.text('Rs 3,500')), findsOneWidget);

    await tapAndWait(tester, inRow('Monthly', find.byType(Switch)));
    expect(
      (await tester.runAsync(
        () => plans.list(activeOnly: true),
      ))!.map((p) => p.name),
      ['Yearly'],
    );
    expect(inRow('Monthly', find.text('Hidden')), findsOneWidget);

    await tapAndWait(tester, inRow('Yearly', find.byTooltip('Move up')));
    expect((await tester.runAsync(plans.list))!.map((p) => p.name), [
      'Yearly',
      'Monthly',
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
