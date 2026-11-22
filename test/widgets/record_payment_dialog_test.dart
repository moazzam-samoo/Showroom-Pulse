import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/installments/presentation/widgets/record_payment_dialog.dart';

import '../helpers/pump.dart';

void main() {
  Future<List<double>> pumpDialog(WidgetTester tester, {double? defaultAmount, double? maxAmount}) async {
    final submitted = <double>[];
    await pumpWidgetInApp(
      tester,
      RecordPaymentDialog(
        defaultAmount: defaultAmount,
        maxAmount: maxAmount,
        onSubmit: (amount, method, collector, notes) => submitted.add(amount),
      ),
    );
    return submitted;
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save Payment'));
    await tester.pump();
  }

  testWidgets('a default above the remaining balance is capped to the balance', (tester) async {
    final submitted = await pumpDialog(tester, defaultAmount: 8400, maxAmount: 7600);
    await submit(tester);
    expect(submitted, [7600]);
  });

  testWidgets('an amount above the remaining balance is rejected in the dialog', (tester) async {
    final submitted = await pumpDialog(tester, maxAmount: 7600);
    await tester.enterText(find.byType(TextFormField).first, '9000');
    await submit(tester);
    expect(submitted, isEmpty);
    expect(find.textContaining('more than the remaining'), findsOneWidget);
  });

  testWidgets('zero is rejected', (tester) async {
    final submitted = await pumpDialog(tester, maxAmount: 7600);
    await tester.enterText(find.byType(TextFormField).first, '0');
    await submit(tester);
    expect(submitted, isEmpty);
  });

  testWidgets('a valid amount is submitted', (tester) async {
    final submitted = await pumpDialog(tester, defaultAmount: 5000, maxAmount: 7600);
    await submit(tester);
    expect(submitted, [5000]);
  });
}
