import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/features/reports/presentation/widgets/expense_tracker.dart';

import '../helpers/pump.dart';

void main() {
  group('ExpenseTracker.amountError', () {
    test('no amount', () => expect(ExpenseTracker.amountError(null, 1000), isNotNull));
    test('zero and negative', () {
      expect(ExpenseTracker.amountError(0, 1000), contains('greater than zero'));
      expect(ExpenseTracker.amountError(-1, 1000), contains('greater than zero'));
    });
    test('above the cash names the cash', () {
      final e = ExpenseTracker.amountError(8500000, 830000)!;
      expect(e, contains('830,000'));
    });
    test('exactly the cash is fine', () => expect(ExpenseTracker.amountError(830000, 830000), isNull));
    test('with no cash nothing is allowed', () => expect(ExpenseTracker.amountError(1, 0), isNotNull));
  });

  Future<List<Expense>> pumpTracker(
    WidgetTester tester, {
    double cash = 830000,
    Future<String?> Function(Expense)? onAdd,
    Future<String?> Function(Expense)? onUpdate,
    List<Expense> expenses = const [],
  }) async {
    final added = <Expense>[];
    await pumpWidgetInApp(
      tester,
      ExpenseTracker(
        expenses: expenses,
        categories: const ['Rent', 'Tea'],
        availableCash: cash,
        onAdd: onAdd ??
            (e) async {
              added.add(e);
              return null;
            },
        onUpdate: onUpdate ?? (e) async => null,
        onDelete: (_) {},
        totalExpenses: 0,
        totalRevenue: cash,
        netProfit: 0,
      ),
    );
    return added;
  }

  Future<void> openAddDialog(WidgetTester tester) async {
    await tester.tap(find.text('Add Expense'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rent').last);
    await tester.pumpAndSettle();
  }

  Future<void> typeAmountAndSave(WidgetTester tester, String amount) async {
    await tester.enterText(find.widgetWithText(TextField, 'Amount (Rs)'), amount);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  testWidgets('the Add dialog shows how much cash there is', (tester) async {
    await pumpTracker(tester);
    await tester.tap(find.text('Add Expense'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Available cash'), findsOneWidget);
    expect(find.textContaining('830,000'), findsWidgets);
  });

  testWidgets('an amount above the cash is refused, the dialog stays open', (tester) async {
    final added = await pumpTracker(tester);
    await openAddDialog(tester);

    await typeAmountAndSave(tester, '8500000');

    expect(added, isEmpty);
    expect(find.textContaining('Not enough cash'), findsOneWidget);
    expect(find.text('Add New Expense'), findsOneWidget);
  });

  testWidgets('an amount within the cash is saved and the dialog closes', (tester) async {
    final added = await pumpTracker(tester);
    await openAddDialog(tester);

    await typeAmountAndSave(tester, '300000');

    expect(added.single.amount, 300000);
    expect(find.text('Add New Expense'), findsNothing);
  });

  testWidgets('an error from the service keeps the dialog open and shows it', (tester) async {
    await pumpTracker(tester, onAdd: (e) async => 'Not enough cash. Try later.');
    await openAddDialog(tester);

    await typeAmountAndSave(tester, '1000');

    expect(find.text('Not enough cash. Try later.'), findsOneWidget);
    expect(find.text('Add New Expense'), findsOneWidget);
  });

  testWidgets('editing may use the expense\'s own amount plus the free cash', (tester) async {
    final updated = <Expense>[];
    final e = Expense()
      ..id = 1
      ..category = 'Rent'
      ..amount = 40000
      ..date = DateTime(2026, 12, 3);
    await pumpTracker(tester, cash: 60000, expenses: [e], onUpdate: (x) async {
      updated.add(x);
      return null;
    });

    await tester.tap(find.byIcon(LucideIcons.edit3).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Amount (Rs)'), '100000');
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(updated.single.amount, 100000); // 40k own + 60k free = 100k is allowed
  });

  testWidgets('editing above own amount plus free cash is refused', (tester) async {
    final updated = <Expense>[];
    final e = Expense()
      ..id = 1
      ..category = 'Rent'
      ..amount = 40000
      ..date = DateTime(2026, 12, 3);
    await pumpTracker(tester, cash: 60000, expenses: [e], onUpdate: (x) async {
      updated.add(x);
      return null;
    });

    await tester.tap(find.byIcon(LucideIcons.edit3).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Amount (Rs)'), '100001');
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(updated, isEmpty);
    expect(find.textContaining('Not enough cash'), findsOneWidget);
  });

  // The Reports screen shows a spinner while it reloads after a save, which
  // takes the tracker off the screen: the dialog must still close.
  group('the dialog closes while the screen reloads', () {
    Future<ValueNotifier<bool>> pumpReloading(WidgetTester tester, List<Expense> expenses) async {
      final shown = ValueNotifier(true);
      await pumpWidgetInApp(
        tester,
        ValueListenableBuilder<bool>(
          valueListenable: shown,
          builder: (_, show, __) => show
              ? ExpenseTracker(
                  expenses: expenses,
                  categories: const ['Rent', 'Tea'],
                  availableCash: 830000,
                  onAdd: (e) async {
                    shown.value = false; // loadData() → spinner
                    await WidgetsBinding.instance.endOfFrame;
                    return null;
                  },
                  onUpdate: (e) async {
                    shown.value = false;
                    await WidgetsBinding.instance.endOfFrame;
                    return null;
                  },
                  onDelete: (_) {},
                  totalExpenses: 0,
                  totalRevenue: 830000,
                  netProfit: 0,
                )
              : const SizedBox(),
        ),
      );
      return shown;
    }

    testWidgets('Add', (tester) async {
      await pumpReloading(tester, const []);
      await openAddDialog(tester);
      await typeAmountAndSave(tester, '1000');
      expect(find.text('Add New Expense'), findsNothing);
    });

    testWidgets('Edit', (tester) async {
      final e = Expense()
        ..id = 1
        ..category = 'Rent'
        ..amount = 40000
        ..date = DateTime(2026, 12, 3);
      await pumpReloading(tester, [e]);
      await tester.tap(find.byIcon(LucideIcons.edit3).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Amount (Rs)'), '50000');
      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();
      expect(find.text('Update'), findsNothing);
    });
  });
}
