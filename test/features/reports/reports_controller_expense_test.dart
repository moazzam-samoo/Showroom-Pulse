import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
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
}
