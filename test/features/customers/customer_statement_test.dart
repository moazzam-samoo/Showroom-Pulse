import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/features/customers/data/repositories/customer_repository.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  test('installment rows count every payment, not only the down payment', () async {
    final bike = await env.addBike(maker: 'Honda', hp: 'CG125');
    final cust = await env.addCustomer(name: 'Kist Buyer');
    final contract = await env.addContract(bike: bike, customer: cust, total: 130000, down: 10000);
    contract.totalPaid = 50000; // down + 4 EMIs
    await env.isar.writeTxn(() => env.isar.installmentContracts.put(contract));

    final data = (await CustomerRepository().getAllCustomersWithTransactions()).single;
    final rows = CustomerRepository.statementRows(data);

    expect(rows.single['type'], 'Installment');
    expect(rows.single['vehicle'], 'Honda CG125');
    expect(rows.single['totalPrice'], 130000);
    expect(rows.single['amountPaid'], 50000);
    expect(rows.single['amountRemaining'], 80000);
  });

  test('cash rows are fully paid', () async {
    final bike = await env.addBike();
    final cust = await env.addCustomer();
    await env.isar.writeTxn(() => env.isar.sales.put(Sale()
      ..saleType = SaleType.cash
      ..bikeId = bike.id
      ..customerId = cust.id
      ..totalAmount = 150000
      ..receivedAmount = 150000));

    final data = (await CustomerRepository().getAllCustomersWithTransactions()).single;
    final row = CustomerRepository.statementRows(data).single;

    expect(row['amountPaid'], 150000);
    expect(row['amountRemaining'], 0);
  });

  test('customer header map', () async {
    await env.addCustomer(name: 'Ali', cnic: '35201-1');
    final bike = await env.addBike();
    final c = await env.isar.customers.where().findFirst();
    await env.isar.writeTxn(() => env.isar.sales.put(Sale()
      ..saleType = SaleType.cash..bikeId = bike.id..customerId = c!.id
      ..totalAmount = 1..receivedAmount = 1));
    final data = (await CustomerRepository().getAllCustomersWithTransactions()).single;
    expect(CustomerRepository.statementHeader(data)['fullName'], 'Ali');
    expect(CustomerRepository.statementHeader(data)['cnicNumber'], '35201-1');
  });
}
