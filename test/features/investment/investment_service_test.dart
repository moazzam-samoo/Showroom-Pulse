import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/reports/domain/expense_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late InvestmentService service;

  setUp(() async {
    env = await TestEnv.create();
    service = InvestmentService();
  });
  tearDown(() => env.dispose());

  CategoryFinancials cat(List<CategoryFinancials> all, InvestmentCategoryEnum c) =>
      all.firstWhere((e) => e.category == c);

  Future<Bike> fundedBike({double personal = 0, double partner = 0, double price = 100000, DateTime? added}) async {
    final b = await env.addBike(engine: 'E${DateTime.now().microsecondsSinceEpoch}',
        chassis: 'C${DateTime.now().microsecondsSinceEpoch}', purchase: price);
    b
      ..fundedByPersonal = personal
      ..fundedByPartnership = partner
      ..dateAdded = added ?? DateTime(2026, 1, 1);
    await env.isar.writeTxn(() => env.isar.bikes.put(b));
    return b;
  }

  group('capital', () {
    test('injection, bike funding and returns per pool', () async {
      await service.addCapitalInvestment(amount: 500000, date: DateTime(2026, 1, 1));
      await service.addCapitalInvestment(
          amount: 200000, date: DateTime(2026, 1, 1), category: InvestmentCategoryEnum.partnership);
      final bike = await fundedBike(personal: 80000, partner: 20000);
      await service.recordBikeSaleRevenue(
          bikeId: bike.id, saleAmount: 150000, purchasePrice: 100000, saleId: 1);

      final all = await service.getCategoryFinancials();
      final personal = cat(all, InvestmentCategoryEnum.personalCapital);
      final partner = cat(all, InvestmentCategoryEnum.partnership);

      // 500k - 80k + 80% of 150k
      expect(personal.available, 540000);
      expect(personal.earnedProfit, closeTo(40000, 0.01));
      // 200k - 20k + 20% of 150k
      expect(partner.available, 210000);
      expect(await service.getAvailableBalance(), 750000);
    });

    test('a withdrawal reduces the pools it was taken from', () async {
      await service.addCapitalInvestment(amount: 100000, date: DateTime(2026, 1, 1));
      await service.recordWithdrawal(
          amount: 30000,
          date: DateTime(2026, 1, 2),
          category: InvestmentCategoryEnum.personalUse,
          deductPersonal: 30000);
      expect(await service.getAvailableBalance(), 70000);
      expect(await service.getTotalWithdrawals(), 30000);
    });

    test('a date filter applies to bike purchases too', () async {
      await service.addCapitalInvestment(amount: 100000, date: DateTime(2026, 3, 1));
      await fundedBike(personal: 60000, added: DateTime(2026, 1, 15)); // before the range
      await fundedBike(personal: 10000, added: DateTime(2026, 3, 10));

      final march = await service.getAvailableBalance(
          start: DateTime(2026, 3, 1), end: DateTime(2026, 3, 31, 23, 59));
      expect(march, 90000);
    });
  });

  group('profit', () {
    test('cash sale profit can be a loss', () async {
      final bike = await fundedBike(personal: 100000);
      await service.recordBikeSaleRevenue(
          bikeId: bike.id, saleAmount: 90000, purchasePrice: 100000, saleId: 1);
      expect(await service.getTotalProfit(), -10000);
      expect(await service.getAccumulatedLoss(), 10000);
    });

    test('installment profit starts only after the cost is recovered', () async {
      final bike = await fundedBike(personal: 100000);
      final r1 = await service.recordInstallmentPaymentRevenue(
          contractId: 1, amount: 60000, bikeId: bike.id, previousTotalPaid: 0, purchasePrice: 100000);
      final r2 = await service.recordInstallmentPaymentRevenue(
          contractId: 1, amount: 60000, bikeId: bike.id, previousTotalPaid: 60000, purchasePrice: 100000);
      final r3 = await service.recordInstallmentPaymentRevenue(
          contractId: 1, amount: 10000, bikeId: bike.id, previousTotalPaid: 120000, purchasePrice: 100000);
      expect(r1.profitAmount, 0);
      expect(r2.profitAmount, 20000);
      expect(r3.profitAmount, 10000);
      expect(await service.getTotalProfit(), 30000);
    });

    test('future installment profit = what is left of the markup', () async {
      final bike = await fundedBike(personal: 100000);
      final cust = await env.addCustomer();
      final c = await env.addContract(bike: bike, customer: cust, total: 130000, down: 10000);
      expect(await service.getFutureInstallmentPayments(), 120000);
      expect(await service.getFutureInstallmentProfit(), 30000);

      c.totalPaid = 120000; // only 10k left, all profit
      await env.isar.writeTxn(() => env.isar.installmentContracts.put(c));
      expect(await service.getFutureInstallmentProfit(), 10000);
    });

    test('ROI = profit / capital', () async {
      await service.addCapitalInvestment(amount: 200000, date: DateTime(2026));
      final bike = await fundedBike(personal: 100000);
      await service.recordBikeSaleRevenue(
          bikeId: bike.id, saleAmount: 150000, purchasePrice: 100000, saleId: 1);
      expect(await service.calculateROI(), 25);
    });

    test('getTotalExpenses supports optional start/end date range', () async {
      await service.addCapitalInvestment(amount: 200000, date: DateTime(2026, 1, 1));
      final expSvc = ExpenseService();
      await expSvc.addExpense(Expense()
        ..category = 'Rent'
        ..amount = 10000
        ..date = DateTime(2026, 11, 15));
      await expSvc.addExpense(Expense()
        ..category = 'Utilities'
        ..amount = 12000
        ..date = DateTime(2026, 12, 5));

      expect(await service.getTotalExpenses(), 22000);
      expect(
        await service.getTotalExpenses(
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 31, 23, 59),
        ),
        12000,
      );
    });

    test('getNetProfit deducts expenses from realized profit and updates ROI', () async {
      await service.addCapitalInvestment(amount: 200000, date: DateTime(2026, 1, 1));
      final bike = await fundedBike(personal: 100000, price: 100000, added: DateTime(2026, 12, 1));
      await service.recordBikeSaleRevenue(
          bikeId: bike.id, saleAmount: 280000, purchasePrice: 100000, saleId: 1);

      await ExpenseService().addExpense(Expense()
        ..category = 'Utilities'
        ..description = 'Electricity bill'
        ..amount = 12000
        ..date = DateTime.now());

      expect(await service.getTotalProfit(), 180000);
      expect(await service.getTotalExpenses(), 12000);
      expect(await service.getNetProfit(), 168000);
      expect(
        await service.getNetProfit(
          start: DateTime(2020, 1, 1),
          end: DateTime(2030, 12, 31),
        ),
        168000,
      );
      expect(await service.calculateROI(), 84); // 168000 / 200000 * 100
    });
  });

  group('rescaleBikeFunding', () {
    test('editing the purchase price scales the funding snapshot', () async {
      final bike = await fundedBike(personal: 80000, partner: 20000, price: 100000);
      bike
        ..investmentAmount = 100000
        ..purchasePrice = 120000;
      service.rescaleBikeFunding(bike, previousPrice: 100000);
      expect(bike.fundedByPersonal, 96000);
      expect(bike.fundedByPartnership, 24000);
      expect(bike.investmentAmount, 120000);
    });

    test('unfunded bikes stay unfunded', () async {
      final bike = await fundedBike(price: 100000);
      bike.purchasePrice = 50000;
      service.rescaleBikeFunding(bike, previousPrice: 100000);
      expect(bike.fundedByPersonal, 0);
    });
  });

  group('withdrawals', () {
    test('cannot take more from a pool than it holds', () async {
      await service.addCapitalInvestment(amount: 100000, date: DateTime(2026));
      await expectLater(
        service.recordWithdrawal(
            amount: 150000,
            date: DateTime(2026),
            category: InvestmentCategoryEnum.personalUse,
            deductPersonal: 150000),
        throwsA(isA<InsufficientCashException>()),
      );
      expect(await service.getAvailableBalance(), 100000);
    });

    test('two withdrawals at the same time cannot overdraw', () async {
      await service.addCapitalInvestment(amount: 100000, date: DateTime(2026));
      Future<String> take() => service
          .recordWithdrawal(
              amount: 60000,
              date: DateTime(2026),
              category: InvestmentCategoryEnum.personalUse,
              deductPersonal: 60000)
          .then((_) => 'ok')
          .catchError((Object e) => e is InsufficientCashException ? 'refused' : 'other: $e');

      final results = await Future.wait([take(), take()]);

      expect(results..sort(), ['ok', 'refused']);
      expect(await service.getAvailableBalance(), 40000);
    });

    test('the deductions must add up to the amount', () async {
      await service.addCapitalInvestment(amount: 100000, date: DateTime(2026));
      await expectLater(
        service.recordWithdrawal(
            amount: 50000,
            date: DateTime(2026),
            category: InvestmentCategoryEnum.personalUse,
            deductPersonal: 10000),
        throwsArgumentError,
      );
    });
  });

  group('cash guard', () {
    test('ensureCash passes up to the available cash and fails above it', () async {
      await service.addCapitalInvestment(amount: 100000, date: DateTime(2026));
      await service.ensureCash(100000);
      await expectLater(service.ensureCash(100001), throwsA(isA<InsufficientCashException>()));
    });

    test('ensureCash counts money that the change releases', () async {
      await service.addCapitalInvestment(amount: 100000, date: DateTime(2026));
      await service.ensureCash(150000, releasing: 50000);
    });

    test('splitAcrossPools uses personal, partnership, other, loan in that order', () {
      final split = InvestmentService.splitAcrossPools(250, {
        InvestmentCategoryEnum.personalCapital: 100,
        InvestmentCategoryEnum.partnership: 100,
        InvestmentCategoryEnum.other: 100,
        InvestmentCategoryEnum.loan: 100,
      });
      expect((split.personal, split.partnership, split.other, split.loan), (100, 100, 50, 0));
    });

    test('splitAcrossPools skips empty and negative pools', () {
      final split = InvestmentService.splitAcrossPools(60, {
        InvestmentCategoryEnum.personalCapital: -500,
        InvestmentCategoryEnum.partnership: 0,
        InvestmentCategoryEnum.other: 100,
      });
      expect((split.personal, split.partnership, split.other, split.loan), (0, 0, 60, 0));
    });

    test('raising the price of a funded bike needs the extra cash', () async {
      await service.addCapitalInvestment(amount: 100000, date: DateTime(2026));
      final bike = await fundedBike(personal: 100000, price: 100000);

      await service.ensureCashForPriceChange(bike, newPrice: 100000);
      await expectLater(
        service.ensureCashForPriceChange(bike, newPrice: 150000),
        throwsA(isA<InsufficientCashException>()),
      );
    });

    test('lowering a price never needs cash', () async {
      final bike = await fundedBike(personal: 100000, price: 100000);
      await service.ensureCashForPriceChange(bike, newPrice: 10000);
    });

    test('an unfunded bike (no capital used) is not limited by cash', () async {
      final bike = await fundedBike(price: 100000);
      await service.ensureCashForPriceChange(bike, newPrice: 900000);
    });
  });

  test('revenue can be recorded inside the caller\'s transaction', () async {
    final bike = await fundedBike(personal: 100000);
    await env.isar.writeTxn(() async {
      await service.recordBikeSaleRevenue(
          bikeId: bike.id, saleAmount: 150000, purchasePrice: 100000, saleId: 9, inTransaction: true);
    });
    expect(await service.getCashFromSales(), 150000);
  });

  test('assets = unsold stock + money still to come from installments', () async {
    await fundedBike(price: 70000);
    final b2 = await fundedBike(price: 100000);
    final cust = await env.addCustomer();
    await env.addContract(bike: b2, customer: cust, total: 130000, down: 10000);
    final c = await env.isar.installmentContracts.where().findFirst();
    expect(c!.status, ContractStatusEnum.active);
    expect(await service.getAssetsValue(), 70000 + 100000 + 120000);
  });
}
// Authored by: Moazzam Samoo
