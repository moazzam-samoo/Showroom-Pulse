import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/utils/installment_calculator.dart';
import 'package:tahir_showroom/app/core/utils/installment_schedule.dart';
import 'package:tahir_showroom/app/data/models/app_settings.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/data/models/sync_key.dart';
import 'package:tahir_showroom/app/data/models/witness.dart';
import 'package:tahir_showroom/app/features/installments/data/repositories/installment_repository.dart';
import 'package:tahir_showroom/app/features/inventory/domain/inventory_service.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/reports/data/repositories/reports_repository.dart';
import 'package:tahir_showroom/app/features/reports/domain/expense_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_tax_service.dart';
import 'package:tahir_showroom/app/features/sync/domain/cloud_records.dart';

import '../../helpers/test_env.dart';

/// The parity fixture (docs/plans/mobile-r1-firebase-wiring.md, Task 1).
///
/// A real showroom made with the PC's own services, at a fixed date. It
/// writes what the PC publishes (`records.json`) and the figures the PC
/// shows for it (`expected.json`, in paisa). The phone's parity test maps
/// `records.json` and must get every figure of `expected.json` exactly.
///
/// Both files are rewritten on every run. When a PC rule changes the files
/// change, this test fails once (printing what changed) and the phone's
/// parity test shows whether the phone still agrees. Run it again to pass.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// "Now" for every figure: Thursday 10 Dec 2026, 6 pm, Pakistan time.
  final now = DateTime(2026, 12, 10, 18);
  final dir = Directory('test/fixtures/parity');

  late TestEnv env;
  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  test('writes records.json and expected.json', () async {
    final isar = env.isar;
    SyncKeys.branchId = 'branch-main';
    final invest = InvestmentService();
    Get.put(invest);
    final sales = SaleService(env.isarService, invest);
    final taxes = SalesTaxService(isar);
    final inventory = InventoryService();
    final installments = InstallmentRepository();

    await isar.writeTxn(() => isar.appSettings.put(AppSettings()
      ..showroomName = 'Parity Motors'
      ..ownerName = 'Parity Owner'));

    // Sales tax: 16% on cash sales of any bike; installments untaxed.
    await taxes.save(TaxConfig()
      ..enabled = true
      ..mode = TaxPriceMode.addOn
      ..strn = ''
      ..rules = [
        TaxRule()
          ..key = 'pst'
          ..name = 'PST'
          ..value = 1600
          ..enabled = true
          ..federal = false
          ..fixed = false
          ..verified = false
          ..bikes = TaxScope.all
          ..sales = TaxScope.first,
      ]);
    final config = (await isar.taxConfigs.get(1))!..series = 'PARITY';
    await isar.writeTxn(() => isar.taxConfigs.put(config));

    // Capital: a small personal pool so the expense needs two pools.
    await invest.addCapitalInvestment(
        amount: 100000, date: DateTime(2026, 9, 1), category: InvestmentCategoryEnum.personalCapital);
    await invest.addCapitalInvestment(
        amount: 1500000, date: DateTime(2026, 9, 1), category: InvestmentCategoryEnum.partnership);
    await invest.recordWithdrawal(
        amount: 20000,
        date: DateTime(2026, 11, 20),
        category: InvestmentCategoryEnum.personalCapital,
        deductPersonal: 20000,
        description: 'Owner withdrawal');
    final expense = await stamped(isar, DateTime(2026, 12, 3), () => ExpenseService().addExpense(Expense()
      ..category = 'Rent'
      ..amount = 90000
      ..date = DateTime(2026, 12, 3)
      ..description = 'Shop rent'));

    Future<Bike> stock(String engine, String maker, String hp, double cost, double price, DateTime added,
        {bool used = false}) async {
      final bike = await stamped(isar, added, () => inventory.addBikeWithMedia(
          Bike()
            ..engineNumber = engine
            ..chassisNumber = 'CH-$engine'
            ..model = maker
            ..brand = hp
            ..color = 'Red'
            ..modelYear = 2026
            ..purchasePrice = cost
            ..cashSalePrice = price
            ..status = BikeStatusEnum.available
            ..condition = used ? BikeConditionEnum.usedBike : BikeConditionEnum.newBike
            ..dateAdded = added,
          investmentAmount: cost));
      return bike;
    }

    final b1 = await stock('E1', 'Honda', 'CG125', 250000, 300000, DateTime(2026, 9, 10));
    final b2 = await stock('E2', 'Honda', 'CD70', 150000, 180000, DateTime(2026, 9, 10));
    final b3 = await stock('E3', 'Yamaha', 'YBR125', 200000, 240000, DateTime(2026, 9, 12));
    final b4 = await stock('E4', 'Suzuki', 'GD110', 180000, 210000, DateTime(2026, 9, 12));
    final b5 = await stock('E5', 'Honda', 'CD70', 120000, 150000, DateTime(2026, 9, 15));
    final b6 = await stock('E6', 'United', 'US70', 100000, 125000, DateTime(2026, 9, 15));
    await stock('E7', 'Honda', 'CG125', 90000, 115000, DateTime(2026, 10, 1), used: true);

    SaleCustomerDetails buyer(int n) => SaleCustomerDetails(
        cnic: '35202-123456$n-$n', name: 'Buyer Number$n Khan', phone: '0300-123456$n',
        fatherName: 'Father $n', address: 'House $n, Lahore');

    Future<Sale> cash(Bike bike, double received, int n, DateTime at) async {
      final quote = SalesTaxService.quote(await taxes.config(),
          enteredPaisa: SalesTaxService.toPaisa(received), used: false, installment: false);
      final saved = await stamped(isar, at, () => sales.commit(
          SaleRequest(bikeId: bike.id, customer: buyer(n), receivedAmount: received, confirmedTax: quote)));
      return saved.sale;
    }

    Future<InstallmentContract> plan(Bike bike, int n, DateTime at,
        {required double markup, required double down, required int months}) async {
      final saved = await stamped(isar, at, () => sales.commit(SaleRequest(
        bikeId: bike.id,
        customer: buyer(n),
        receivedAmount: down,
        installment: SaleInstallmentTerms(
          discountAmount: 0,
          markupType: MarkupType.fixed,
          markupValue: markup,
          months: months,
          calculation: InstallmentCalculator.calculate(
              originalPrice: bike.cashSalePrice,
              cashPrice: bike.cashSalePrice,
              markupType: MarkupType.fixed,
              markupValue: markup,
              downPayment: down,
              months: months),
        ),
      )));
      return (await isar.installmentContracts.get(saved.sale.installmentContractId!))!;
    }

    Future<void> pay(InstallmentContract c, double amount, DateTime at) async {
      await stamped(isar, at, () => installments.recordPayment(
          contractId: c.id, amount: amount, method: PaymentMethod.cash, paymentDate: at));
    }

    // 1. A cash sale today, for less than the asking price (taxed).
    await cash(b1, 290000, 1, DateTime(2026, 12, 10, 11));
    // 2. An installment sale with a down payment and two EMIs.
    final c2 = await plan(b2, 2, DateTime(2026, 10, 5, 12), markup: 20000, down: 50000, months: 6);
    await pay(c2, c2.monthlyEMI, DateTime(2026, 11, 5, 10));
    await pay(c2, c2.monthlyEMI, DateTime(2026, 12, 5, 10));
    // 3. An installment sale whose balance got a discount (one EMI is overdue).
    final c3 = await plan(b3, 3, DateTime(2026, 10, 1, 12), markup: 30000, down: 60000, months: 10);
    await pay(c3, c3.monthlyEMI, DateTime(2026, 11, 1, 10));
    final c3Left = (await isar.installmentContracts.get(c3.id))!.remainingBalance;
    await stamped(isar, DateTime(2026, 11, 15, 10),
        () => installments.applyDiscountToContract(contractId: c3.id, newRemainingAmount: c3Left - 10000));
    // 4. A taxed cash sale that was cancelled: the receipt stays, cancelled.
    final s4 = await cash(b4, 210000, 4, DateTime(2026, 11, 25, 15));
    await stamped(isar, DateTime(2026, 11, 26, 9), () => SalesService().deleteSaleWithCascade(s4.id,
        cancellation: (operatorName: 'admin', reason: 'Customer returned the bike')));
    // 5. A contract paid in full and closed by the admin.
    final c5 = await plan(b5, 5, DateTime(2026, 9, 20, 12), markup: 15000, down: 45000, months: 3);
    await pay(c5, c5.monthlyEMI, DateTime(2026, 10, 20, 10));
    await stamped(isar, DateTime(2026, 11, 20, 10),
        () => installments.adminCompleteContract(contractId: c5.id, allPaymentReceived: true));
    // 6. A contract whose balance was waived.
    final c6 = await plan(b6, 6, DateTime(2026, 9, 25, 12), markup: 10000, down: 35000, months: 4);
    await pay(c6, c6.monthlyEMI, DateTime(2026, 10, 25, 10));
    await stamped(isar, DateTime(2026, 11, 28, 10),
        () => installments.adminCompleteContract(contractId: c6.id, allPaymentReceived: false));
    // Tax paid to the authority.
    await isar.writeTxn(() => isar.taxRemittances.put(TaxRemittance()
      ..date = DateTime(2026, 12, 1)
      ..federal = false
      ..amountPaisa = 1000000
      ..reference = 'PRA-REMIT-1'));

    await settle(isar, now);
    await stableUids(isar);
    expect(expense.id, greaterThan(0));

    final records = await CloudRecords.snapshot(isar);
    final recordsJson = [
      for (final r in records..sort((a, b) => a.key.compareTo(b.key)))
        {'type': r.type, 'uid': r.uid, 'branchId': r.branchId, 'deleted': r.deleted, 'data': r.data},
    ];
    final expected = await expectedFigures(isar, invest, now);

    final changed = <String>[];
    void write(String name, Object json) {
      final file = File('${dir.path}/$name');
      final text = '${const JsonEncoder.withIndent('  ').convert(sortKeys(json))}\n';
      final old = file.existsSync() ? file.readAsStringSync() : null;
      if (old != null && old != text) changed.add(name);
      file.writeAsStringSync(text);
    }

    write('records.json', recordsJson);
    write('expected.json', expected);
    if (changed.isNotEmpty) {
      fail('The parity fixture changed: ${changed.join(', ')}. A PC rule or record changed; '
          'see `git diff test/fixtures/parity`, run the phone parity test, then run this test again.');
    }
  });
}

// ---- the figures the PC shows ----

Future<Map<String, Object?>> expectedFigures(Isar isar, InvestmentService invest, DateTime now) async {
  int paisa(num rupees) => (rupees * 100).round();
  final dashboard = await SalesService().calculateDashboardStats(now: now);
  final pools = await invest.getCategoryFinancials();
  final reports = ReportsRepository();
  Future<Map<String, int>> period({int? month, int? year}) async {
    final list = await reports.getSalesInPeriod(month: month, year: year);
    final profit = await reports.getTotalRevenue(month: month, year: year);
    final expenses = await reports.getTotalExpenses(month: month, year: year);
    return {
      'salesPaisa': paisa(list.fold<double>(0, (s, e) => s + e.receivedAmount)),
      'profitPaisa': paisa(profit),
      'expensesPaisa': paisa(expenses),
      'netPaisa': paisa(await reports.getNetProfit(month: month, year: year)),
    };
  }

  final receipts = await isar.saleTaxRecords.where().findAll();
  final remittances = await isar.taxRemittances.where().findAll();
  final collected = receipts.fold<int>(0, (s, r) => s + r.lines.fold<int>(0, (t, l) => t + l.amountPaisa));
  final cancelled = receipts
      .where((r) => r.cancelledAt != null)
      .fold<int>(0, (s, r) => s + r.lines.fold<int>(0, (t, l) => t + l.amountPaisa));
  final remitted = remittances.fold<int>(0, (s, r) => s + r.amountPaisa);

  final contracts = await isar.installmentContracts.where().findAll();
  return {
    'now': now.toIso8601String(),
    'dashboard': {
      'todaySalesPaisa': paisa(dashboard['totalDailySales'] as double),
      'monthSalesPaisa': paisa(dashboard['monthlyRevenue'] as double),
      'pendingInstallmentsPaisa': paisa(dashboard['pendingInstallments'] as double),
      'overdueCount': dashboard['overdueInstallments'],
      'activeContracts': dashboard['activeContracts'],
    },
    'availableCashPaisa': paisa(await invest.getAvailableBalance()),
    'pools': {
      for (final p in pools)
        p.category.name: {
          'injectedPaisa': paisa(p.injected),
          'withdrawnPaisa': paisa(p.withdrawn),
          'allocatedPaisa': paisa(p.allocated),
          'returnedPaisa': paisa(p.returned),
          'availablePaisa': paisa(p.available),
        },
    },
    'contracts': {
      for (final c in contracts)
        c.uid: {
          'status': c.status.name,
          'remainingPaisa': c.status == ContractStatusEnum.completed ? 0 : paisa(c.remainingBalance),
          'nextDueDate': c.status == ContractStatusEnum.completed ? null : c.nextDueDate?.toIso8601String(),
        },
    },
    'reports': {
      'month': await period(month: now.month, year: now.year),
      'allTime': await period(),
    },
    'tax': {
      'collectedPaisa': collected,
      'cancelledPaisa': cancelled,
      'remittedPaisa': remitted,
      'liabilityPaisa': collected - cancelled - remitted,
    },
  };
}

// ---- fixed dates and uids (the services stamp DateTime.now()) ----

/// Runs [step] and moves every date it stamped with the real clock to
/// [when]. A contract made by the step starts on [when] and is first due a
/// month later.
Future<T> stamped<T>(Isar isar, DateTime when, Future<T> Function() step) async {
  final from = DateTime.now();
  final result = await step();
  final to = DateTime.now();
  bool fresh(DateTime? d) => d != null && !d.isBefore(from) && !d.isAfter(to);
  await isar.writeTxn(() async {
    final investments = await isar.investments.where().findAll();
    await isar.investments.putAll([
      for (final r in investments)
        if (fresh(r.date)) r..date = when
    ]);
    final payments = await isar.payments.where().findAll();
    await isar.payments.putAll([
      for (final r in payments)
        if (fresh(r.paymentDate)) r..paymentDate = when
    ]);
    final bikes = await isar.bikes.where().findAll();
    await isar.bikes.putAll([
      for (final r in bikes)
        if (fresh(r.dateSold)) r..dateSold = when
    ]);
    final sales = await isar.sales.where().findAll();
    await isar.sales.putAll([
      for (final r in sales)
        if (fresh(r.saleDate)) r..saleDate = when
    ]);
    final customers = await isar.customers.where().findAll();
    await isar.customers.putAll([
      for (final r in customers)
        if (fresh(r.dateRegistered)) r..dateRegistered = when
    ]);
    final receipts = await isar.saleTaxRecords.where().findAll();
    for (final r in receipts) {
      if (fresh(r.issuedAt)) r.issuedAt = when;
      if (fresh(r.cancelledAt)) r.cancelledAt = when;
    }
    await isar.saleTaxRecords.putAll(receipts);
    final contracts = await isar.installmentContracts.where().findAll();
    for (final c in contracts) {
      if (fresh(c.contractDate)) {
        final first = DateTime(when.year, when.month + 1, when.day);
        c
          ..contractDate = when
          ..firstDueDate = first
          ..nextDueDate = first
          ..dayOfMonth = first.day;
      }
      if (fresh(c.lastPaymentDate)) c.lastPaymentDate = when;
    }
    await isar.installmentContracts.putAll(contracts);
  });
  return result;
}

/// Status and next due date of every open contract as they are at [now].
Future<void> settle(Isar isar, DateTime now) => isar.writeTxn(() async {
      final contracts = await isar.installmentContracts.where().findAll();
      for (final c in contracts) {
        c.status = InstallmentSchedule.statusFor(c, now);
        c.nextDueDate = InstallmentSchedule.nextDueDate(c);
        c.lastPaymentDate = null;
      }
      await isar.installmentContracts.putAll(contracts);
    });

/// Uids are random; the fixture uses `<type>-<local id>` so it does not
/// change from run to run.
Future<void> stableUids(Isar isar) => isar.writeTxn(() async {
      final saleUids = <String, String>{};
      Future<void> fix<T extends SyncKeyed>(IsarCollection<T> col, String type, int Function(T) id,
          {Map<String, String>? remember}) async {
        final rows = await col.where().findAll();
        for (final r in rows) {
          final fresh = '$type-${id(r)}';
          remember?[r.uid] = fresh;
          r.uid = fresh;
        }
        await col.putAll(rows);
      }

      await fix<Bike>(isar.bikes, 'bike', (r) => r.id);
      await fix<Customer>(isar.customers, 'customer', (r) => r.id);
      await fix<InstallmentContract>(isar.installmentContracts, 'contract', (r) => r.id);
      await fix<Payment>(isar.payments, 'payment', (r) => r.id);
      await fix<Witness>(isar.witness, 'witness', (r) => r.id);
      await fix<Sale>(isar.sales, 'sale', (r) => r.id, remember: saleUids);
      await fix<Expense>(isar.expenses, 'expense', (r) => r.id);
      await fix<Investment>(isar.investments, 'investment', (r) => r.id);
      await fix<AppSettings>(isar.appSettings, 'settings', (r) => r.id);
      await fix<TaxConfig>(isar.taxConfigs, 'taxConfig', (r) => r.id);
      await fix<TaxRemittance>(isar.taxRemittances, 'taxRemittance', (r) => r.id);
      final receipts = await isar.saleTaxRecords.where().findAll();
      for (final r in receipts) {
        r.uid = 'taxRecord-${r.id}';
        r.saleUid = saleUids[r.saleUid] ?? 'sale-gone-${r.id}';
      }
      await isar.saleTaxRecords.putAll(receipts);
    });

Object? sortKeys(Object? v) {
  if (v is Map) {
    final keys = v.keys.map((k) => k.toString()).toList()..sort();
    return {for (final k in keys) k: sortKeys(v[k])};
  }
  if (v is List) return v.map(sortKeys).toList();
  return v;
}
// Authored by: Moazzam Samoo
