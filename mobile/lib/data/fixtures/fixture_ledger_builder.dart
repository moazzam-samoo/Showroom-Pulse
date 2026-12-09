import 'package:showroom_domain/showroom_domain.dart';

import '../models/alert_record.dart';
import '../models/bike_record.dart';
import '../models/contract_record.dart';
import '../models/customer_record.dart';
import '../models/expense_record.dart';
import '../models/investment_record.dart';
import '../models/payment_record.dart';
import '../models/sale_record.dart';
import '../models/tax_record.dart';
import '../app_clock.dart';
import 'fixture_clock.dart';

class WorkspaceDataset {
  const WorkspaceDataset({
    required this.workspaceUid,
    required this.showroomName,
    required this.branchUid,
    required this.branchName,
    required this.branchCode,
    required this.ownerName,
    required this.lastSyncedAt,
    required this.customers,
    required this.bikes,
    required this.contracts,
    required this.payments,
    required this.sales,
    required this.expenses,
    required this.poolSummaries,
    required this.taxReceipts,
    required this.taxRemittances,
    required this.alerts,
    this.investmentMovements = const [],
    this.subscriptionFields,
    this.paymentProofState,
    this.taxEnabled = true,
    this.clock = AppClock.fixture,
  });

  final String workspaceUid;
  final String showroomName;
  final String branchUid;
  final String branchName;
  final String branchCode;
  final String ownerName;
  final DateTime lastSyncedAt;
  final List<CustomerRecord> customers;
  final List<BikeRecord> bikes;
  final List<ContractRecord> contracts;
  final List<PaymentRecord> payments;
  final List<SaleRecord> sales;
  final List<ExpenseRecord> expenses;
  final List<PoolSummary> poolSummaries;
  final List<TaxReceiptRecord> taxReceipts;
  final List<TaxRemittanceRecord> taxRemittances;
  final List<AlertRecord> alerts;
  final List<InvestmentMovement> investmentMovements;
  final Map<String, Object?>? subscriptionFields;
  final String? paymentProofState;

  /// Sales tax is switched on on the PC (`taxConfig.enabled`).
  final bool taxEnabled;

  /// "Now" for every derived figure (due today, this month...).
  final AppClock clock;

  DateTime get _now => clock.now();

  WorkspaceDataset withClock(AppClock clock) => copyWith(clock: clock);

  WorkspaceDataset copyWith({
    List<CustomerRecord>? customers,
    List<BikeRecord>? bikes,
    List<ContractRecord>? contracts,
    List<PaymentRecord>? payments,
    List<SaleRecord>? sales,
    List<ExpenseRecord>? expenses,
    List<AlertRecord>? alerts,
    DateTime? lastSyncedAt,
    AppClock? clock,
  }) =>
      WorkspaceDataset(
        workspaceUid: workspaceUid,
        showroomName: showroomName,
        branchUid: branchUid,
        branchName: branchName,
        branchCode: branchCode,
        ownerName: ownerName,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        customers: customers ?? this.customers,
        bikes: bikes ?? this.bikes,
        contracts: contracts ?? this.contracts,
        payments: payments ?? this.payments,
        sales: sales ?? this.sales,
        expenses: expenses ?? this.expenses,
        poolSummaries: poolSummaries,
        taxReceipts: taxReceipts,
        taxRemittances: taxRemittances,
        alerts: alerts ?? this.alerts,
        investmentMovements: investmentMovements,
        subscriptionFields: subscriptionFields,
        paymentProofState: paymentProofState,
        taxEnabled: taxEnabled,
        clock: clock ?? this.clock,
      );

  List<BikeRecord> get availableBikes =>
      bikes.where((b) => b.status == BikeStatus.available).toList();

  int get availableStockCostPaisa => availableBikes.fold<int>(
        0,
        (sum, b) => sum + b.purchasePricePaisa,
      );

  int get availableStockAskingPaisa => availableBikes.fold<int>(
        0,
        (sum, b) => sum + b.cashSalePricePaisa,
      );

  /// Open contracts, as the PC counts them (not completed, not defaulted).
  List<ContractRecord> get activeContracts => contracts.where((c) {
        final s = c.derivedStatus(_now);
        return s != ContractStatusEnum.completed && s != ContractStatusEnum.defaulted;
      }).toList();

  List<ContractRecord> get contractsDueToday {
    final today = DateTime(_now.year, _now.month, _now.day);
    return activeContracts.where((c) {
      final next = c.nextDueDate(_now);
      if (next == null) return false;
      return DateTime(next.year, next.month, next.day) == today;
    }).toList();
  }

  List<ContractRecord> get contractsOverdue => activeContracts
      .where((c) => c.derivedStatus(_now) == ContractStatusEnum.overdue)
      .toList();

  List<ContractRecord> get contractsDueThisWeek {
    final today = DateTime(_now.year, _now.month, _now.day);
    final weekEnd = today.add(const Duration(days: 6));
    return activeContracts.where((c) {
      final next = c.nextDueDate(_now);
      if (next == null) return false;
      final d = DateTime(next.year, next.month, next.day);
      return !d.isBefore(today) && !d.isAfter(weekEnd);
    }).toList();
  }

  int get dueTodayAndOverdueCount =>
      contractsDueToday.length + contractsOverdue.length;

  int get dueTodayAndOverduePaisa {
    final dueSet = <ContractRecord>{
      ...contractsDueToday,
      ...contractsOverdue,
    };
    return dueSet.fold<int>(0, (sum, c) => sum + c.amountDueNowPaisa(_now));
  }

  int get totalVerifiedRemainingPaisa =>
      activeContracts.fold<int>(0, (sum, c) => sum + c.remainingPaisa);

  /// Every sale dated today, cash and installment, like the PC's Dashboard
  /// (`SalesService.calculateDashboardStats`).
  List<SaleRecord> get todaySales {
    final today = DateTime(_now.year, _now.month, _now.day);
    return sales.where((s) {
      final d = DateTime(s.saleDate.year, s.saleDate.month, s.saleDate.day);
      return d == today;
    }).toList();
  }

  int get todaySalesCount => todaySales.length;

  /// What was received today (an installment sale counts its down payment).
  int get todaySalesPaisa =>
      todaySales.fold<int>(0, (sum, s) => sum + s.receivedPaisa);

  List<SaleRecord> get thisMonthSales => sales
      .where((s) =>
          s.saleDate.year == _now.year && s.saleDate.month == _now.month)
      .toList();

  int get thisMonthSalesPaisa =>
      thisMonthSales.fold<int>(0, (sum, s) => sum + s.receivedPaisa);

  List<SaleRecord> get thisMonthCashSales {
    return sales.where((s) {
      return s.saleType == SaleType.cash &&
          s.saleDate.year == _now.year &&
          s.saleDate.month == _now.month;
    }).toList();
  }

  int get thisMonthCashSalesPaisa =>
      thisMonthCashSales.fold<int>(0, (sum, s) => sum + s.netAmountPaisa);

  int get thisMonthGrossProfitPaisa {
    return sales
        .where((s) =>
            s.saleDate.year == _now.year && s.saleDate.month == _now.month)
        .fold<int>(0, (sum, s) => sum + s.profitPaisa);
  }

  int get thisMonthExpensesPaisa => expenses
      .where((e) => e.date.year == _now.year && e.date.month == _now.month)
      .fold<int>(0, (sum, e) => sum + e.amountPaisa);

  int get thisMonthNetProfitPaisa =>
      thisMonthGrossProfitPaisa - thisMonthExpensesPaisa;

  int get totalInvestedPaisa =>
      poolSummaries.fold<int>(0, (sum, p) => sum + p.injectedPaisa);

  int get totalAllocatedCostPaisa =>
      poolSummaries.fold<int>(0, (sum, p) => sum + p.allocatedPaisa);

  int get totalReturnsPaisa =>
      poolSummaries.fold<int>(0, (sum, p) => sum + p.returnedPaisa);

  int get allTimeExpensesPaisa =>
      poolSummaries.fold<int>(0, (sum, p) => sum + p.withdrawnPaisa);

  /// What the PC Dashboard calls Allocated: capital put into bikes plus
  /// what was withdrawn (expenses and withdrawals).
  int get capitalAllocatedPaisa => totalAllocatedCostPaisa + allTimeExpensesPaisa;

  /// Every showroom activity (sales, EMI payments, expenses, stock purchases,
  /// capital injections/withdrawals, and tax remittances), newest first.
  /// A down payment is part of its installment sale, and an expense withdrawal
  /// linked via [expenseUid] is represented by its [ExpenseRecord] so neither
  /// is duplicated.
  List<ActivityItem> allActivity() {
    final expenseUids = {for (final e in expenses) e.uid};
    final items = <ActivityItem>[
      for (final s in sales) ActivityItem(s.saleDate, sale: s),
      for (final p in payments)
        if (!p.isDownPayment) ActivityItem(p.paymentDate, payment: p),
      for (final e in expenses) ActivityItem(e.date, expense: e),
      for (final m in investmentMovements)
        if (m.kind == LedgerKind.capitalInjection ||
            m.kind == LedgerKind.bikePurchase ||
            (m.kind == LedgerKind.withdrawal &&
                !(m.category == InvestmentCategoryEnum.expense &&
                    m.expenseUid != null &&
                    expenseUids.contains(m.expenseUid))))
          ActivityItem(m.date, movement: m),
      for (final r in taxRemittances) ActivityItem(r.date, taxRemittance: r),
    ]..sort((a, b) => b.date.compareTo(a.date));
    return items;
  }

  /// Home's Recent Activity feed, newest first.
  List<ActivityItem> recentActivity({int max = 10}) =>
      allActivity().take(max).toList();

  int get availableCashPaisa =>
      poolSummaries.fold<int>(0, (sum, p) => sum + p.availablePaisa);

  int get activeTaxCollectedPaisa => taxReceipts
      .where((r) => !r.isCancelled)
      .fold<int>(0, (sum, r) => sum + r.taxPaisa);

  int get cancelledTaxPaisa => taxReceipts
      .where((r) => r.isCancelled)
      .fold<int>(0, (sum, r) => sum + r.taxPaisa);

  int get totalRemittancesPaisa =>
      taxRemittances.fold<int>(0, (sum, r) => sum + r.amountPaisa);

  int get netTaxLiabilityPaisa =>
      activeTaxCollectedPaisa - totalRemittancesPaisa;

  int get thisMonthTaxCollectedPaisa => taxReceipts
      .where((r) =>
          !r.isCancelled &&
          r.date.year == _now.year &&
          r.date.month == _now.month)
      .fold<int>(0, (sum, r) => sum + r.taxPaisa);

  BikeRecord? bikeByUid(String uid) {
    for (final b in bikes) {
      if (b.uid == uid) return b;
    }
    return null;
  }

  CustomerRecord? customerByUid(String uid) {
    for (final c in customers) {
      if (c.uid == uid) return c;
    }
    return null;
  }

  ContractRecord? contractByUid(String uid) {
    for (final c in contracts) {
      if (c.uid == uid) return c;
    }
    return null;
  }
}

/// Builds deterministic, reconciled fixture ledgers backed by `showroom_domain`.
abstract final class FixtureLedgerBuilder {
  static const TaxSetupData taxSetup = TaxSetupData(
    enabled: true,
    mode: TaxPriceMode.addOn,
    strn: '3277876543210',
    rules: [
      TaxRuleData(
        key: 'gst_new',
        name: 'Federal Sales Tax (GST)',
        federal: true,
        fixed: false,
        verified: false,
        value: 1800, // 18%
        bikes: TaxScope.first, // new bikes only
        sales: TaxScope.all,
      ),
    ],
  );

  static Map<InvestmentCategoryEnum, int> allocateFromPools(
    int amountPaisa,
    Map<InvestmentCategoryEnum, int> poolAvailablePaisa,
  ) {
    final availRupees = <InvestmentCategoryEnum, double>{
      for (final c in CapitalPools.order)
        c: (poolAvailablePaisa[c] ?? 0) / 100.0,
    };
    final split = CapitalPools.split(amountPaisa / 100.0, availRupees);
    final raw = <InvestmentCategoryEnum, int>{
      InvestmentCategoryEnum.personalCapital: (split.personal * 100).round(),
      InvestmentCategoryEnum.partnership: (split.partnership * 100).round(),
      InvestmentCategoryEnum.other: (split.other * 100).round(),
      InvestmentCategoryEnum.loan: (split.loan * 100).round(),
    };
    final sum = raw.values.fold<int>(0, (a, b) => a + b);
    final diff = amountPaisa - sum;
    if (diff != 0) {
      for (final c in CapitalPools.order.reversed) {
        if ((raw[c] ?? 0) > 0) {
          raw[c] = (raw[c] ?? 0) + diff;
          break;
        }
      }
    }
    for (final c in CapitalPools.order) {
      poolAvailablePaisa[c] = (poolAvailablePaisa[c] ?? 0) - (raw[c] ?? 0);
    }
    return raw;
  }

  static void returnToPools(
    int amountPaisa,
    Map<InvestmentCategoryEnum, int> fundedBy,
    int bikeCostPaisa,
    Map<InvestmentCategoryEnum, int> returnedByPool,
    Map<InvestmentCategoryEnum, int> poolAvailablePaisa,
  ) {
    if (amountPaisa <= 0 || bikeCostPaisa <= 0) return;
    var distributed = 0;
    InvestmentCategoryEnum? lastPool;
    for (final c in CapitalPools.order) {
      final share = fundedBy[c] ?? 0;
      if (share <= 0) continue;
      lastPool = c;
      final part = (amountPaisa * share) ~/ bikeCostPaisa;
      distributed += part;
      returnedByPool[c] = (returnedByPool[c] ?? 0) + part;
      poolAvailablePaisa[c] = (poolAvailablePaisa[c] ?? 0) + part;
    }
    final rem = amountPaisa - distributed;
    if (rem != 0 && lastPool != null) {
      returnedByPool[lastPool] = (returnedByPool[lastPool] ?? 0) + rem;
      poolAvailablePaisa[lastPool] =
          (poolAvailablePaisa[lastPool] ?? 0) + rem;
    }
  }

  static TaxBreakdown quoteNewBikeTax({
    required int netPricePaisa,
    required bool installment,
    required String refNumber,
  }) {
    return TaxCalculator.quote(
      taxSetup,
      enteredPaisa: netPricePaisa,
      used: false,
      installment: installment,
      bases: installment
          ? {
              'gst_new': (
                paisa: netPricePaisa,
                reference: 'FBR-$refNumber',
              ),
            }
          : const {},
    );
  }

  static ContractRecord buildContract({
    required String uid,
    required String branchId,
    required String contractNumber,
    required String bikeUid,
    required String customerUid,
    required DateTime contractDate,
    required DateTime firstDueDate,
    required int cashPricePaisa,
    required int markupPaisa,
    required int downPaymentPaisa,
    required int months,
    required int installmentsPaidCount,
    required int taxPaisa,
  }) {
    final calc = InstallmentCalculator.calculate(
      originalPrice: cashPricePaisa / 100.0,
      cashPrice: cashPricePaisa / 100.0,
      markupType: MarkupType.fixed,
      markupValue: markupPaisa / 100.0,
      downPayment: downPaymentPaisa / 100.0,
      months: months,
    );
    final totalAmountPaisa = (calc.grandTotal * 100).round();
    final monthlyEmiPaisa = (calc.monthlyEMI * 100).round();
    final lastInstallmentPaisa = (calc.lastInstallment * 100).round();
    final totalPaidPaisa =
        downPaymentPaisa + installmentsPaidCount * monthlyEmiPaisa;

    final provisional = ContractSnapshot(
      totalAmount: totalAmountPaisa / 100.0,
      downPayment: downPaymentPaisa / 100.0,
      totalPaid: totalPaidPaisa / 100.0,
      months: months,
      monthlyEMI: monthlyEmiPaisa / 100.0,
      firstDueDate: firstDueDate,
    );
    final derived =
        InstallmentSchedule.statusFor(provisional, FixtureClock.now);

    return ContractRecord(
      uid: uid,
      branchId: branchId,
      contractNumber: contractNumber,
      bikeUid: bikeUid,
      customerUid: customerUid,
      contractDate: contractDate,
      firstDueDate: firstDueDate,
      cashPricePaisa: cashPricePaisa,
      markupType: MarkupType.fixed,
      markupPaisa: markupPaisa,
      totalAmountPaisa: totalAmountPaisa,
      downPaymentPaisa: downPaymentPaisa,
      taxPaisa: taxPaisa,
      months: months,
      monthlyEmiPaisa: monthlyEmiPaisa,
      lastInstallmentPaisa: lastInstallmentPaisa,
      totalPaidPaisa: totalPaidPaisa,
      status: derived,
    );
  }
}
/// One row of Home's Recent Activity across all Windows showroom events.
class ActivityItem {
  const ActivityItem(
    this.date, {
    this.sale,
    this.payment,
    this.expense,
    this.movement,
    this.taxRemittance,
  });
  final DateTime date;
  final SaleRecord? sale;
  final PaymentRecord? payment;
  final ExpenseRecord? expense;
  final InvestmentMovement? movement;
  final TaxRemittanceRecord? taxRemittance;
}
// Authored by: Moazzam Samoo
