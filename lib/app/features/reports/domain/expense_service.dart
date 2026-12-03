import 'package:get/get.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';

/// Expenses entered in the Reports > Expense tracker.
///
/// Every expense is also a withdrawal in the investment ledger
/// (`Investment`, type withdrawal, category expense, linked by `expenseId`),
/// so it is taken out of the available cash and can never be more than the
/// cash that is there. The old tracker only saved the `Expense` and ignored
/// the cash completely.
class ExpenseService {
  Isar get _isar => Get.find<IsarService>().isar;

  InvestmentService get _invest =>
      Get.isRegistered<InvestmentService>() ? Get.find<InvestmentService>() : InvestmentService();

  Future<Investment?> _ledgerRow(int expenseId) =>
      _isar.investments.filter().expenseIdEqualTo(expenseId).findFirst();

  /// Available cash per pool, with [releasing]'s deductions added back.
  Future<Map<InvestmentCategoryEnum, double>> _poolsAvailable({Investment? releasing}) async {
    final pools = await _invest.getCategoryFinancials();
    final map = {for (final p in pools) p.category: p.available};
    if (releasing != null) {
      map[InvestmentCategoryEnum.personalCapital] =
          (map[InvestmentCategoryEnum.personalCapital] ?? 0) + releasing.returnPersonal;
      map[InvestmentCategoryEnum.partnership] =
          (map[InvestmentCategoryEnum.partnership] ?? 0) + releasing.returnPartnership;
      map[InvestmentCategoryEnum.other] =
          (map[InvestmentCategoryEnum.other] ?? 0) + releasing.returnOther;
      map[InvestmentCategoryEnum.loan] =
          (map[InvestmentCategoryEnum.loan] ?? 0) + releasing.returnLoan;
    }
    return map;
  }

  void _fill(Investment row, Expense expense, PoolSplit split) {
    row
      ..amount = expense.amount
      ..date = expense.date
      ..type = InvestmentTypeEnum.withdrawal
      ..category = InvestmentCategoryEnum.expense
      ..description = expense.description?.isNotEmpty == true
          ? 'Expense — ${expense.category}: ${expense.description}'
          : 'Expense — ${expense.category}'
      ..expenseId = expense.id
      ..returnPersonal = split.personal
      ..returnPartnership = split.partnership
      ..returnOther = split.other
      ..returnLoan = split.loan;
  }

  /// Saves [expense] and takes its amount out of the cash.
  /// Throws [InsufficientCashException] when there is not enough cash and
  /// [ArgumentError] when the amount is not positive. Nothing is saved then.
  Future<Expense> addExpense(Expense expense) async {
    SignedLicense.ensureWritable();
    if (expense.amount <= 0) {
      throw ArgumentError.value(expense.amount, 'amount', 'Amount must be greater than zero');
    }
    // Check, split and write in ONE write transaction. Isar runs write
    // transactions one at a time, so a second expense saved at the same
    // moment sees the first one and cannot spend the same cash again.
    await _isar.writeTxn(() async {
      await _invest.ensureCash(expense.amount);
      final split = InvestmentService.splitAcrossPools(expense.amount, await _poolsAvailable());
      await _isar.expenses.put(expense);
      final row = Investment();
      _fill(row, expense, split);
      await _isar.investments.put(row);
    });
    return expense;
  }

  /// Saves the edited [expense] (the object may already hold the new values)
  /// and keeps the cash in line. An expense from before this fix has no
  /// ledger row; it is saved as it is and the cash is not touched.
  Future<void> updateExpense(Expense expense) async {
    SignedLicense.ensureWritable();
    if (expense.amount <= 0) {
      throw ArgumentError.value(expense.amount, 'amount', 'Amount must be greater than zero');
    }
    await _isar.writeTxn(() async {
      // read the ledger row inside the transaction so it is current
      final row = await _ledgerRow(expense.id);
      if (row == null) {
        await _isar.expenses.put(expense);
        return;
      }
      await _invest.ensureCash(expense.amount, releasing: row.amount);
      final split = InvestmentService.splitAcrossPools(
        expense.amount,
        await _poolsAvailable(releasing: row),
      );
      await _isar.expenses.put(expense);
      _fill(row, expense, split);
      await _isar.investments.put(row);
    });
  }

  /// Deletes the expense and gives its cash back.
  Future<void> deleteExpense(int id) async {
    SignedLicense.ensureWritable();
    final row = await _ledgerRow(id);
    await _isar.writeTxn(() async {
      await _isar.expenses.delete(id);
      if (row != null) await _isar.investments.delete(row.id);
    });
  }

  /// The one-time migration of old versions copied expenses into the ledger
  /// without a link. This connects each such row to its expense (same
  /// category, amount and date), so edit/delete can keep the cash right.
  /// Safe to run on every start. Returns how many rows were linked.
  Future<int> linkLegacyExpenses() async {
    final expenses = await _isar.expenses.where().findAll();
    if (expenses.isEmpty) return 0;
    final rows = await _isar.investments
        .filter()
        .typeEqualTo(InvestmentTypeEnum.withdrawal)
        .categoryEqualTo(InvestmentCategoryEnum.expense)
        .findAll();
    final linkedIds = rows.where((r) => r.expenseId != null).map((r) => r.expenseId!).toSet();
    final unlinked = rows.where((r) => r.expenseId == null).toList();
    if (unlinked.isEmpty) return 0;

    final changed = <Investment>[];
    for (final e in expenses) {
      if (linkedIds.contains(e.id)) continue;
      final index = unlinked.indexWhere((r) =>
          r.description == 'Expense — ${e.category}' &&
          r.amount == e.amount &&
          r.date.isAtSameMomentAs(e.date));
      if (index == -1) continue;
      final row = unlinked.removeAt(index)..expenseId = e.id;
      changed.add(row);
    }
    if (changed.isEmpty) return 0;
    await _isar.writeTxn(() => _isar.investments.putAll(changed));
    return changed.length;
  }
}

// Authored by: Moazzam Samoo
