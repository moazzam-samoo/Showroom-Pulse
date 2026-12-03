import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/reports/domain/expense_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late InvestmentService invest;
  late ExpenseService service;

  setUp(() async {
    env = await TestEnv.create();
    invest = InvestmentService();
    service = ExpenseService();
  });
  tearDown(() => env.dispose());

  Future<void> cash(double amount, {InvestmentCategoryEnum pool = InvestmentCategoryEnum.personalCapital}) =>
      invest.addCapitalInvestment(amount: amount, date: DateTime(2026, 1, 1), category: pool);

  Expense expense(double amount, {String category = 'Rent', DateTime? date}) => Expense()
    ..category = category
    ..amount = amount
    ..date = date ?? DateTime(2026, 12, 3);

  Future<List<Investment>> expenseRows() => env.isar.investments
      .filter()
      .typeEqualTo(InvestmentTypeEnum.withdrawal)
      .categoryEqualTo(InvestmentCategoryEnum.expense)
      .findAll();

  group('add', () {
    test('within the cash: saves the expense and takes the money out of cash', () async {
      await cash(1000000);

      final e = await service.addExpense(expense(300000));

      expect(await env.isar.expenses.count(), 1);
      expect(await invest.getAvailableBalance(), 700000);
      final row = (await expenseRows()).single;
      expect(row.amount, 300000);
      expect(row.expenseId, e.id);
    });

    test('above the cash: rejected and nothing is saved', () async {
      await cash(100000);

      await expectLater(
        service.addExpense(expense(100001)),
        throwsA(isA<InsufficientCashException>()),
      );

      expect(await env.isar.expenses.count(), 0);
      expect(await expenseRows(), isEmpty);
      expect(await invest.getAvailableBalance(), 100000);
    });

    test('exactly the available cash is allowed', () async {
      await cash(100000);
      await service.addExpense(expense(100000));
      expect(await invest.getAvailableBalance(), 0);
    });

    test('several expenses together cannot pass the cash', () async {
      await cash(100000);
      await service.addExpense(expense(60000));

      await expectLater(
        service.addExpense(expense(50000)),
        throwsA(isA<InsufficientCashException>()),
      );

      expect(await invest.getAvailableBalance(), 40000);
      expect(await env.isar.expenses.count(), 1);
    });

    test('two expenses at the SAME time cannot overspend', () async {
      await cash(100000);

      final results = await Future.wait([
        service.addExpense(expense(60000)).then((_) => 'ok').catchError(
            (Object e) => e is InsufficientCashException ? 'refused' : 'other: $e'),
        service.addExpense(expense(60000)).then((_) => 'ok').catchError(
            (Object e) => e is InsufficientCashException ? 'refused' : 'other: $e'),
      ]);

      expect(results..sort(), ['ok', 'refused']);
      expect(await invest.getAvailableBalance(), 40000);
      expect(await env.isar.expenses.count(), 1);
    });

    test('an edit and an add at the same time cannot overspend', () async {
      await cash(100000);
      final first = await service.addExpense(expense(40000));

      first.amount = 90000; // needs 50k more
      final results = await Future.wait([
        service.updateExpense(first).then((_) => 'ok').catchError(
            (Object e) => e is InsufficientCashException ? 'refused' : 'other: $e'),
        service.addExpense(expense(55000)).then((_) => 'ok').catchError(
            (Object e) => e is InsufficientCashException ? 'refused' : 'other: $e'),
      ]);

      expect(results..sort(), ['ok', 'refused']);
      expect(await invest.getAvailableBalance(), greaterThanOrEqualTo(0));
    });

    test('with no cash at all nothing can be spent', () async {
      await expectLater(
        service.addExpense(expense(1)),
        throwsA(isA<InsufficientCashException>()),
      );
    });

    test('is taken from personal capital first, then partnership', () async {
      await cash(50000);
      await cash(100000, pool: InvestmentCategoryEnum.partnership);

      await service.addExpense(expense(80000));

      final row = (await expenseRows()).single;
      expect(row.returnPersonal, 50000);
      expect(row.returnPartnership, 30000);
      final pools = await invest.getCategoryFinancials();
      expect(pools.firstWhere((p) => p.category == InvestmentCategoryEnum.personalCapital).available, 0);
      expect(pools.firstWhere((p) => p.category == InvestmentCategoryEnum.partnership).available, 70000);
    });

    test('zero and negative amounts are rejected', () async {
      await cash(1000);
      for (final a in [0.0, -5.0]) {
        await expectLater(service.addExpense(expense(a)), throwsArgumentError);
      }
      expect(await env.isar.expenses.count(), 0);
    });

    test('the error says how much cash there is', () async {
      await cash(830000);
      try {
        await service.addExpense(expense(8500000));
        fail('should have thrown');
      } on InsufficientCashException catch (e) {
        expect(e.available, 830000);
        expect(e.requested, 8500000);
        expect(e.message, contains('830,000'));
      }
    });
  });

  group('update', () {
    test('raising it above the cash is rejected and the old amount stays', () async {
      await cash(100000);
      final e = await service.addExpense(expense(40000));

      e.amount = 150000; // the UI changes the object before saving
      await expectLater(service.updateExpense(e), throwsA(isA<InsufficientCashException>()));

      expect((await env.isar.expenses.get(e.id))!.amount, 40000);
      expect(await invest.getAvailableBalance(), 60000);
    });

    test('raising it within the cash updates the cash too', () async {
      await cash(100000);
      final e = await service.addExpense(expense(40000));

      e.amount = 100000; // uses its own 40k plus the 60k that is free
      await service.updateExpense(e);

      expect(await invest.getAvailableBalance(), 0);
      expect((await expenseRows()).single.amount, 100000);
    });

    test('lowering it gives cash back', () async {
      await cash(100000);
      final e = await service.addExpense(expense(80000));

      e.amount = 30000;
      await service.updateExpense(e);

      expect(await invest.getAvailableBalance(), 70000);
    });

    test('editing only the description or date does not touch the cash', () async {
      await cash(100000);
      final e = await service.addExpense(expense(100000));

      e.description = 'March rent';
      e.date = DateTime(2026, 12, 9);
      await service.updateExpense(e);

      expect(await invest.getAvailableBalance(), 0);
      expect((await expenseRows()).single.date, DateTime(2026, 12, 9));
    });
  });

  group('delete', () {
    test('removes the expense and gives the cash back', () async {
      await cash(100000);
      final e = await service.addExpense(expense(70000));

      await service.deleteExpense(e.id);

      expect(await env.isar.expenses.count(), 0);
      expect(await expenseRows(), isEmpty);
      expect(await invest.getAvailableBalance(), 100000);
    });
  });

  group('expenses recorded before this fix (no ledger row)', () {
    Future<Expense> legacy(double amount) async {
      final e = expense(amount);
      await env.isar.writeTxn(() => env.isar.expenses.put(e));
      return e;
    }

    test('can still be edited even when there is no cash', () async {
      final e = await legacy(8500000);
      e.description = 'old entry';
      await service.updateExpense(e);

      expect((await env.isar.expenses.get(e.id))!.description, 'old entry');
      expect(await expenseRows(), isEmpty);
    });

    test('can be deleted without touching the cash', () async {
      await cash(500);
      final e = await legacy(1000000);
      await service.deleteExpense(e.id);
      expect(await env.isar.expenses.count(), 0);
      expect(await invest.getAvailableBalance(), 500);
    });
  });

  group('linkLegacyExpenses', () {
    Future<Expense> migrated(double amount, String category) async {
      final e = expense(amount, category: category);
      await env.isar.writeTxn(() async {
        await env.isar.expenses.put(e);
        // what the old one-time migration wrote: no expenseId
        await env.isar.investments.put(Investment()
          ..amount = amount
          ..date = e.date
          ..type = InvestmentTypeEnum.withdrawal
          ..category = InvestmentCategoryEnum.expense
          ..description = 'Expense — $category'
          ..returnOther = amount);
      });
      return e;
    }

    test('connects a migrated ledger row to its expense', () async {
      final e = await migrated(5000, 'Electricity');

      final linked = await service.linkLegacyExpenses();

      expect(linked, 1);
      expect((await expenseRows()).single.expenseId, e.id);
    });

    test('is safe to run again', () async {
      await migrated(5000, 'Electricity');
      await service.linkLegacyExpenses();
      expect(await service.linkLegacyExpenses(), 0);
    });

    test('two identical expenses are matched one-to-one', () async {
      await migrated(5000, 'Tea');
      await migrated(5000, 'Tea');

      expect(await service.linkLegacyExpenses(), 2);

      final ids = (await expenseRows()).map((r) => r.expenseId).toSet();
      expect(ids.length, 2);
    });

    test('a linked migrated expense frees its cash when deleted', () async {
      await cash(20000);
      final e = await migrated(5000, 'Tea');
      await service.linkLegacyExpenses();
      final before = await invest.getAvailableBalance();

      await service.deleteExpense(e.id);

      expect(await invest.getAvailableBalance(), before + 5000);
    });
  });
}
