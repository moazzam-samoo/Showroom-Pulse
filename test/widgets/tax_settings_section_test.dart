import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/features/auth/data/auth_service.dart';
import 'package:tahir_showroom/app/features/reports/presentation/widgets/tax_report_view.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_tax_service.dart';
import 'package:tahir_showroom/app/features/settings/presentation/widgets/tax_settings_section.dart';

import '../helpers/test_env.dart';

void main() {
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var attempt = 0;
        attempt < 200 && finder.evaluate().isEmpty;
        attempt++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(finder, findsWidgets);
  }

  Future<TestEnv> signedIn(WidgetTester tester) async {
    final env = (await tester.runAsync(() async {
      final env = await TestEnv.create();
      final auth = Get.put(await AuthService().init());
      await auth.createUser(
          username: 'owner', password: 'demo-pass', displayName: 'Owner');
      await auth.login(
          username: 'owner', password: 'demo-pass', keepLoggedIn: false);
      return env;
    }))!;
    addTearDown(env.dispose);
    return env;
  }

  Future<void> enterPassword(WidgetTester tester) async {
    final dialog = find.widgetWithText(AlertDialog, 'Confirm account password');
    await waitFor(tester, dialog);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(of: dialog, matching: find.byType(TextField)),
        'demo-pass');
    await tester
        .tap(find.descendant(of: dialog, matching: find.text('Confirm')));
  }

  testWidgets('Financial tax settings show the Off toggle and editable rules',
      (tester) async {
    final env = await tester.runAsync(TestEnv.create);
    addTearDown(() => env!.dispose());
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: TaxSettingsSection())),
    ));
    for (var attempt = 0;
        attempt < 15 && find.text('Apply Taxes').evaluate().isEmpty;
        attempt++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump();
    }
    final toggle = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(toggle.value, isFalse);
    expect(find.text('Add Tax'), findsOneWidget);
    expect(find.text('Tax options'), findsOneWidget);
    expect(find.text('Showroom STRN'), findsNothing);
    expect(find.text('Federal Sales Tax'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('turning taxes on prepares the 18% default with no setup form',
      (tester) async {
    final env = await signedIn(tester);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: TaxSettingsSection())),
    ));
    await waitFor(tester, find.text('Apply Taxes'));
    await tester.tap(find.text('Apply Taxes'));
    await waitFor(
        tester,
        find.byWidgetPredicate(
            (widget) => widget is SwitchListTile && widget.value));
    final config =
        await tester.runAsync(() => SalesTaxService(env.isar).config());
    expect(config!.rules.singleWhere((rule) => rule.enabled).value, 1800);
    expect(config.strn, isEmpty);
    expect(find.text('Confirm account password'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'saving pricing and a demo rule refreshes Settings and enables taxes',
      (tester) async {
    final env = await signedIn(tester);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: TaxSettingsSection())),
    ));
    await waitFor(tester, find.text('Tax options'));
    await tester.tap(find.text('Tax options'));
    await enterPassword(tester);
    await waitFor(tester, find.text('Tax pricing and registration'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    final addButton = find.byWidgetPredicate((widget) =>
        widget is FilledButton &&
        widget.onPressed != null &&
        widget.child is Text &&
        (widget.child as Text).data == 'Add Tax');
    await waitFor(tester, addButton);
    await tester.pumpAndSettle();
    expect(
        find.textContaining('setState() callback argument returned a Future'),
        findsNothing);

    await tester.tap(find.text('Tax options'));
    await enterPassword(tester);
    await waitFor(tester, find.text('Tax pricing and registration'));
    await tester.pumpAndSettle();
    final pricingDialog =
        find.widgetWithText(AlertDialog, 'Tax pricing and registration');
    final strn = find.descendant(
        of: pricingDialog, matching: find.byType(TextFormField));
    await tester.enterText(strn, 'Demo Tax');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(
        find.text('Enter a 13-digit STRN or leave it blank.'), findsOneWidget);
    await tester.enterText(strn, '');
    await tester.tap(find.text('Save'));
    await waitFor(tester, addButton);
    await tester.pumpAndSettle();

    await tester.tap(addButton);
    await waitFor(tester, find.text('Add tax'));
    await tester.pumpAndSettle();
    expect(find.text('Federal sales tax'), findsNothing);
    final dialog = find.widgetWithText(AlertDialog, 'Add tax');
    final fields =
        find.descendant(of: dialog, matching: find.byType(TextFormField));
    await tester.enterText(fields.at(0), 'Demo Tax');
    await tester.enterText(fields.at(1), '18');
    await tester.tap(find.text('Save'));
    await waitFor(tester, find.widgetWithText(ListTile, 'Demo Tax'));
    await waitFor(tester, addButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply Taxes'));
    final on = find.byWidgetPredicate(
        (widget) => widget is SwitchListTile && widget.value);
    await waitFor(tester, on);
    expect(
        find.textContaining('setState() callback argument returned a Future'),
        findsNothing);
    final saved =
        await tester.runAsync(() => SalesTaxService(env.isar).config());
    expect(saved!.enabled, isTrue);
    expect(saved.strn, isEmpty);
    expect(saved.rules.where((rule) => rule.enabled).map((rule) => rule.name),
        unorderedEquals(['Federal Sales Tax', 'Demo Tax']));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('saving a remittance refreshes the tax report totals',
      (tester) async {
    await signedIn(tester);
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: TaxReportView())));
    await waitFor(tester, find.text('Record remittance'));
    await tester.tap(find.text('Record remittance'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
        of: find.widgetWithText(AlertDialog, 'Record tax remittance'),
        matching: find.byType(TextField));
    await tester.enterText(fields.at(0), '50');
    await tester.enterText(fields.at(1), 'Demo reference');
    await tester.tap(find.text('Continue'));
    await enterPassword(tester);
    await waitFor(tester, find.text('Record anyway'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record anyway'));
    await waitFor(tester, find.textContaining('Demo reference'));
    expect(find.text('Rs -50.00'), findsWidgets);
    expect(find.textContaining('Could not record remittance'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

// Authored by: Moazzam Samoo
