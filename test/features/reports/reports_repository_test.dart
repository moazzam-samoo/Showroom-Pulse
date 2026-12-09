import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/reports/data/repositories/reports_repository.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late ReportsRepository repo;

  setUp(() async {
    env = await TestEnv.create();
    repo = ReportsRepository();
  });
  tearDown(() => env.dispose());

  Future<void> cashSale(Bike bike, double amount, {DateTime? date, String cnic = '1'}) async {
    final c = await env.addCustomer(cnic: cnic);
    await env.isar.writeTxn(() async {
      await env.isar.sales.put(Sale()
        ..saleDate = date ?? DateTime(2026, 3, 5)
        ..saleType = SaleType.cash
        ..bikeId = bike.id
        ..customerId = c.id
        ..totalAmount = amount
        ..receivedAmount = amount
        ..discountAmount = bike.cashSalePrice > amount ? bike.cashSalePrice - amount : 0);
      bike.status = BikeStatusEnum.sold;
      await env.isar.bikes.put(bike);
    });
  }

  group('profit uses the money actually received', () {
    test('batch bike with no list price: profit = sale amount - purchase', () async {
      final bike = await env.addBike(purchase: 100000, price: 0);
      await cashSale(bike, 150000);
      expect(await repo.getTotalRevenue(month: 3, year: 2026), 50000);
    });

    test('selling above the list price counts the premium', () async {
      final bike = await env.addBike(purchase: 100000, price: 140000);
      await cashSale(bike, 155000);
      expect(await repo.getTotalRevenue(month: 3, year: 2026), 55000);
    });

    test('editing the list price after the sale does not change history', () async {
      final bike = await env.addBike(purchase: 100000, price: 150000);
      await cashSale(bike, 150000);
      bike.cashSalePrice = 999999;
      await env.isar.writeTxn(() => env.isar.bikes.put(bike));
      expect(await repo.getTotalRevenue(month: 3, year: 2026), 50000);
    });

    test('a discounted cash sale counts the discount once', () async {
      final bike = await env.addBike(purchase: 100000, price: 150000);
      await cashSale(bike, 140000);
      expect(await repo.getTotalRevenue(month: 3, year: 2026), 40000);
    });

    test('completed installment: profit = total paid - purchase', () async {
      final bike = await env.addBike(purchase: 100000, price: 150000);
      final c = await env.addCustomer();
      final contract = await env.addContract(
        bike: bike,
        customer: c,
        total: 190000,
        contractDate: DateTime(2026, 3, 1),
        status: ContractStatusEnum.completed,
      );
      contract.totalPaid = 190000;
      await env.isar.writeTxn(() => env.isar.installmentContracts.put(contract));
      expect(await repo.getTotalRevenue(month: 3, year: 2026), 90000);
    });

    test('a waived balance is not counted as profit', () async {
      final bike = await env.addBike(purchase: 100000, price: 150000);
      final c = await env.addCustomer();
      final contract = await env.addContract(
        bike: bike,
        customer: c,
        total: 190000,
        contractDate: DateTime(2026, 3, 1),
        status: ContractStatusEnum.completed,
      );
      contract
        ..totalPaid = 120000
        ..isWaived = true;
      await env.isar.writeTxn(() => env.isar.installmentContracts.put(contract));
      expect(await repo.getTotalRevenue(month: 3, year: 2026), 20000);
    });

    test('running installments are not counted yet', () async {
      final bike = await env.addBike(purchase: 100000, price: 150000);
      final c = await env.addCustomer();
      await env.addContract(bike: bike, customer: c, contractDate: DateTime(2026, 3, 1));
      expect(await repo.getTotalRevenue(month: 3, year: 2026), 0);
    });

    test('profit by model splits base and markup and totals the same', () async {
      final bike = await env.addBike(purchase: 100000, price: 150000);
      final c = await env.addCustomer();
      final contract = await env.addContract(
        bike: bike,
        customer: c,
        total: 190000,
        contractDate: DateTime(2026, 3, 1),
        status: ContractStatusEnum.completed,
      );
      contract.totalPaid = 190000;
      await env.isar.writeTxn(() => env.isar.installmentContracts.put(contract));

      final rows = await repo.getProfitByBrand(month: 3, year: 2026);
      final row = rows.values.single;
      expect(row['cash'], 50000);
      expect(row['installment'], 40000);
      expect(row['total'], 90000);
    });
  });

  group('net profit', () {
    test('subtracts expenses of the same period', () async {
      // expenses are paid from cash, so there has to be some
      await InvestmentService().addCapitalInvestment(amount: 500000, date: DateTime(2026, 1, 1));
      final bike = await env.addBike(purchase: 100000, price: 150000);
      await cashSale(bike, 150000);
      await repo.addExpense(Expense()
        ..category = 'Rent'
        ..amount = 20000
        ..date = DateTime(2026, 3, 10));
      await repo.addExpense(Expense()
        ..category = 'Rent'
        ..amount = 999
        ..date = DateTime(2026, 4, 10));

      expect(await repo.getNetProfit(month: 3, year: 2026), 30000);
    });
  });

  test('daily trend puts each sale on its day', () async {
    final bike = await env.addBike(purchase: 100000, price: 0);
    await cashSale(bike, 130000, date: DateTime(2026, 3, 7));
    final days = await repo.getDailyRevenueTrend(3, 2026);
    expect(days.length, 31);
    expect(days[6].value, 30000);
  });
}
