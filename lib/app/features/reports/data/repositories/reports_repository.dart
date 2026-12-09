import 'package:intl/intl.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';

import 'package:get/get.dart';
import 'package:tahir_showroom/app/features/reports/domain/expense_service.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';

/// Repository for revenue calculations
class ReportsRepository {
  Isar get _isar => Get.find<IsarService>().isar;

  ReportsRepository();

  // ─── Revenue Queries ───────────────────────────────────────

  /// Get all sales in a given range (optional month/year)
  Future<List<Sale>> getSalesInPeriod({int? month, int? year}) async {
    if (month == null && year == null) {
      // All time
      return await _isar.sales.where().findAll();
    }
    
    final start = DateTime(year!, month ?? 1, 1);
    final end = month != null 
        ? DateTime(year, month + 1, 0, 23, 59, 59)
        : DateTime(year, 12, 31, 23, 59, 59);

    return await _isar.sales
        .filter()
        .saleDateBetween(start, end)
        .findAll();
  }

  /// Profit of one sale from the money actually received:
  /// - cash: amount received - purchase price
  /// - installment: only once completed; total paid - purchase price (so
  ///   discounts and waived balances are reflected)
  /// Returns null for sales that do not count yet (running installments).
  /// `base` is the profit on the cash price, `markup` the installment extra.
  Future<({double base, double markup, double assetValue})?> _saleProfit(Sale sale, Bike bike) async {
    double safe(double v) => v.isNaN ? 0.0 : v;
    final purchase = safe(bike.purchasePrice);
    if (sale.saleType == SaleType.cash) {
      final received = safe(sale.receivedAmount) > 0 ? safe(sale.receivedAmount) : safe(sale.totalAmount);
      return (base: received - purchase, markup: 0.0, assetValue: received);
    }
    final contractId = sale.installmentContractId;
    if (contractId == null) return null;
    final contract = await _isar.installmentContracts.get(contractId);
    if (contract == null || contract.status != ContractStatusEnum.completed) return null;
    final paid = safe(contract.totalPaid);
    final basePrice = safe(contract.cashPrice) - safe(sale.discountAmount);
    final base = (paid < basePrice ? paid : basePrice) - purchase;
    final markup = paid > basePrice ? paid - basePrice : 0.0;
    return (base: base, markup: markup, assetValue: paid);
  }

  /// Total profit of sales in the period (see [_saleProfit]).
  Future<double> getTotalRevenue({int? month, int? year}) async {
    final sales = await getSalesInPeriod(month: month, year: year);
    double total = 0;
    for (final sale in sales) {
      final bike = await _isar.bikes.get(sale.bikeId);
      if (bike == null) continue;
      final p = await _saleProfit(sale, bike);
      if (p != null) total += p.base + p.markup;
    }
    return total;
  }

  /// Revenue grouped by brand — full amounts + earned (proportional recovery)
  Future<Map<String, Map<String, double>>> getProfitByBrand({int? month, int? year}) async {
    final sales = await getSalesInPeriod(month: month, year: year);
    final Map<String, Map<String, double>> result = {};

    for (final sale in sales) {
      final bike = await _isar.bikes.get(sale.bikeId);
      if (bike == null) continue;

      // 1. Early Skip for Incomplete Installments
      if (sale.saleType == SaleType.installment) {
        if (sale.installmentContractId == null) continue;
        final contract = await _isar.installmentContracts.get(sale.installmentContractId!);
        if (contract == null || contract.status != ContractStatusEnum.completed) {
          continue; // Skip active installments entirely
        }
      }

      // 2. Consistent Naming (BRAND MODEL YEAR)
      // Bike.model holds the maker, Bike.brand the horse power (e.g. HONDA CG125)
      final makerUpper = bike.model.trim().toUpperCase();
      final hpUpper = bike.brand.trim().toUpperCase();
      final detailName = "$makerUpper $hpUpper MODEL ${bike.modelYear}";

      // If no month is specified, group by Month-Year | Details
      final String groupKey;
      if (month == null) {
        final monthStr = DateFormat('MMM yyyy').format(sale.saleDate);
        groupKey = "$monthStr | $detailName";
      } else {
        groupKey = detailName;
      }

      result.putIfAbsent(groupKey,
          () => {'cash': 0, 'installment': 0, 'total': 0, 'earned': 0, 'assetValue': 0});

      final p = await _saleProfit(sale, bike);
      if (p == null) continue;
      final row = result[groupKey]!;
      row['cash'] = row['cash']! + p.base;
      row['installment'] = row['installment']! + p.markup;
      row['earned'] = row['earned']! + p.base + p.markup;
      row['assetValue'] = row['assetValue']! + p.assetValue;
      row['total'] = row['total']! + p.base + p.markup;
    }

    return result;
  }

  /// Monthly profit for the last N months (for bar chart)
  Future<List<MapEntry<String, double>>> getMonthlyProfitTrend(int months) async {
    final now = DateTime.now();
    final List<MapEntry<String, double>> trend = [];
    final monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

    for (int i = months - 1; i >= 0; i--) {
      final date = DateTime(now.year, now.month - i, 1);
      final revenue = await getTotalRevenue(month: date.month, year: date.year);
      trend.add(MapEntry(monthNames[date.month - 1], revenue));
    }
    return trend;
  }

  /// Get monthly revenue breakdown for a specific year (for Yearly Report)
  Future<List<MapEntry<String, double>>> getYearlyRevenueBreakdown(int year) async {
    final List<MapEntry<String, double>> trend = [];
    final monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

    for (int i = 1; i <= 12; i++) {
      final revenue = await getTotalRevenue(month: i, year: year);
      trend.add(MapEntry(monthNames[i - 1], revenue));
    }
    return trend;
  }

  /// Stock distribution by brand (for donut chart)
  Future<Map<String, int>> getStockDistribution() async {
    final bikes = await _isar.bikes
        .filter()
        .statusEqualTo(BikeStatusEnum.available)
        .findAll();

    final Map<String, int> distribution = {};
    for (final bike in bikes) {
      final key = '${bike.model} ${bike.brand}';
      distribution[key] = (distribution[key] ?? 0) + 1;
    }
    return distribution;
  }

  /// Daily revenue trend for the selected month
  Future<List<MapEntry<String, double>>> getDailyRevenueTrend(int month, int year) async {
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 0, 23, 59, 59);

    final sales = await _isar.sales
        .filter()
        .saleDateBetween(start, end)
        .findAll();

    final int daysInMonth = end.day;
    final Map<int, double> dailyRevenue = {for (var i = 1; i <= daysInMonth; i++) i: 0.0};

    for (final sale in sales) {
      final bike = await _isar.bikes.get(sale.bikeId);
      if (bike == null) continue;

      final day = sale.saleDate.day;
      final p = await _saleProfit(sale, bike);
      if (p != null) dailyRevenue[day] = dailyRevenue[day]! + p.base + p.markup;
    }

    return dailyRevenue.entries
        .map((e) => MapEntry(e.key.toString(), e.value))
        .toList();
  }

  /// Monthly revenue trend for the selected year
  Future<List<MapEntry<String, double>>> getAnnualRevenueTrend(int year) async {
    final List<MapEntry<String, double>> trend = [];
    final monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

    for (int i = 1; i <= 12; i++) {
      final revenue = await getTotalRevenue(month: i, year: year);
      trend.add(MapEntry(monthNames[i - 1], revenue));
    }
    return trend;
  }

  // ─── Expense CRUD ──────────────────────────────────────────

  /// Get all expenses for a given period (optional month/year)
  Future<List<Expense>> getExpensesInPeriod({int? month, int? year}) async {
    if (month == null && year == null) {
      return await _isar.expenses.where().sortByDateDesc().findAll();
    }

    final start = DateTime(year!, month ?? 1, 1);
    final end = month != null 
        ? DateTime(year, month + 1, 0, 23, 59, 59)
        : DateTime(year, 12, 31, 23, 59, 59);

    return await _isar.expenses
        .filter()
        .dateBetween(start, end)
        .sortByDateDesc()
        .findAll();
  }

  /// Get total expenses for a period
  /// Sales profit minus recorded expenses for the same period.
  Future<double> getNetProfit({int? month, int? year}) async {
    final profit = await getTotalRevenue(month: month, year: year);
    final expenses = await getTotalExpenses(month: month, year: year);
    return profit - expenses;
  }

  Future<double> getTotalExpenses({int? month, int? year}) async {
    final expenses = await getExpensesInPeriod(month: month, year: year);
    return expenses.fold<double>(0.0, (double sum, e) => sum + e.amount);
  }

  /// Get all unique category names (for dropdown)
  Future<List<String>> getExpenseCategories() async {
    final expenses = await _isar.expenses.where().findAll();
    final categories = expenses.map((e) => e.category).toSet().toList();
    categories.sort();
    return categories;
  }

  // Expenses are paid from the available cash, so these go through
  // ExpenseService (cash check + ledger). Do not write Expense rows directly.

  /// Add a new expense (throws InsufficientCashException if it is more than the cash)
  Future<void> addExpense(Expense expense) async {
    await ExpenseService().addExpense(expense);
  }

  /// Update an existing expense
  Future<void> updateExpense(Expense expense) async {
    await ExpenseService().updateExpense(expense);
  }

  /// Delete an expense by ID (gives its cash back)
  Future<void> deleteExpense(int id) async {
    await ExpenseService().deleteExpense(id);
  }
}

// Authored by: Moazzam Samoo
