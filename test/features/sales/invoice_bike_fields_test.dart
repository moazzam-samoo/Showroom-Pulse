import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_service.dart';
import 'package:tahir_showroom/app/features/sales/presentation/controllers/sales_controller.dart';

import '../../helpers/test_env.dart';

/// Review #8: the invoice shows "Maker" and "Horse Power". Bike.model holds
/// the maker and Bike.brand the horse power (naming inversion), and both
/// invoice paths must agree.
void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  Bike honda() => Bike()
    ..model = 'Honda'
    ..brand = 'CG125';

  test('the new-sale invoice: Maker = Bike.model, Horse Power = Bike.brand', () {
    final fields = SalesController.invoiceBikeFields(honda());
    expect(fields['bikeMaker'], 'Honda');
    expect(fields['bikeHorsePower'], 'CG125');
  });

  test('the sales-history invoice gives the same values', () async {
    final bike = await env.addBike(engine: 'E1', chassis: 'C1');
    final customer = await env.addCustomer();
    await env.isar.writeTxn(() => env.isar.sales.put(Sale()
      ..saleType = SaleType.cash
      ..bikeId = bike.id
      ..customerId = customer.id
      ..totalAmount = 150000
      ..receivedAmount = 150000));

    final data = SalesController.invoiceDataFor((await SalesService().getAllSales()).single);

    expect(data['bikeMaker'], bike.model);
    expect(data['bikeHorsePower'], bike.brand);
  });
}

// Authored by: Moazzam Samoo
