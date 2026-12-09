import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/services/walkthrough_service.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/investment/presentation/controllers/investment_controller.dart';
import 'package:tahir_showroom/app/features/reports/presentation/controllers/reports_controller.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late ReportsController controller;
  late InvestmentService invest;

  setUp(() async {
    env = await TestEnv.create();
    invest = InvestmentService();
    Get.put(invest);
    await invest.addCapitalInvestment(amount: 830000, date: DateTime.now());
    controller = Get.put(ReportsController()); // onInit builds the repository
    await controller.loadData();
  });
  tearDown(() => env.dispose());

  Expense expense(double amount) => Expense()
    ..category = 'Rent'
    ..amount = amount
    ..date = DateTime.now();

  test('an expense above the cash returns an error and saves nothing', () async {
    final error = await controller.addExpense(expense(8500000));

    expect(error, contains('Not enough cash'));
    expect(error, contains('830,000'));
    expect(await env.isar.expenses.count(), 0);
    expect(controller.totalRevenue.value, 830000);
  });

  test('an expense within the cash is saved and the Available Cash card drops', () async {
    final error = await controller.addExpense(expense(300000));

    expect(error, isNull);
    expect(controller.totalRevenue.value, 530000); // "Available Cash"
    expect(controller.totalExpenses.value, 300000);
    expect(controller.expenses, hasLength(1));
  });

  test('a second expense cannot use cash that is already spent', () async {
    await controller.addExpense(expense(800000));
    final error = await controller.addExpense(expense(100000));
    expect(error, contains('Not enough cash'));
    expect(controller.totalExpenses.value, 800000);
  });

  test('deleting an expense brings the cash back', () async {
    await controller.addExpense(expense(300000));
    final id = (await env.isar.expenses.where().findFirst())!.id;

    await controller.deleteExpense(id);

    expect(controller.totalRevenue.value, 830000);
    expect(controller.expenses, isEmpty);
  });

  test('an invalid amount returns an error instead of throwing', () async {
    expect(await controller.addExpense(expense(0)), isNotNull);
  });

  test('adding and deleting an expense refreshes Dashboard and Investment Net Profit', () async {
    final walk = await WalkthroughService().init();
    await walk.markTabComplete('investment');
    Get.put<WalkthroughService>(walk);

    final cust = await env.addCustomer();
    final bike = await env.addBike(purchase: 100000, price: 280000)
      ..fundedByPersonal = 100000
      ..status = BikeStatusEnum.sold
      ..dateAdded = DateTime.now()
      ..dateSold = DateTime.now();
    await env.isar.writeTxn(() async {
      await env.isar.bikes.put(bike);
      await env.isar.sales.put(Sale()
        ..saleDate = DateTime.now()
        ..saleType = SaleType.cash
        ..bikeId = bike.id
        ..customerId = cust.id
        ..totalAmount = 280000
        ..receivedAmount = 280000);
    });
    await invest.recordBikeSaleRevenue(
      bikeId: bike.id,
      saleAmount: 280000,
      purchasePrice: 100000,
      saleId: 1,
    );

    final dashboard = Get.put(DashboardController());
    final investment = Get.put(InvestmentController());
    await dashboard.loadAllDashboardData();
    await investment.loadInvestmentData();
    await controller.loadData();

    expect(dashboard.netProfit.value, 180000);
    expect(investment.totalProfit.value, 180000);

    final error = await controller.addExpense(Expense()
      ..category = 'Utilities'
      ..description = 'Electricity bill'
      ..amount = 12000
      ..date = DateTime.now());
    expect(error, isNull);

    expect(controller.netProfit.value, 168000);
    expect(dashboard.netProfit.value, 168000);
    expect(investment.totalProfit.value, 168000);

    final id = (await env.isar.expenses.where().findFirst())!.id;
    await controller.deleteExpense(id);

    expect(controller.netProfit.value, 180000);
    expect(dashboard.netProfit.value, 180000);
    expect(investment.totalProfit.value, 180000);
  });
}
// Authored by: Moazzam Samoo
