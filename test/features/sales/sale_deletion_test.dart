import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/purchase_batch.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/supplier.dart';
import 'package:tahir_showroom/app/data/models/witness.dart';
import 'package:tahir_showroom/app/features/customers/data/repositories/customer_repository.dart';
import 'package:tahir_showroom/app/features/inventory/domain/inventory_service.dart';
import 'package:tahir_showroom/app/features/procurement/domain/supplier_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  Future<Sale> cashSale(Bike bike, {String cnic = '35201-1111111-1'}) async {
    final customer = await env.addCustomer(cnic: cnic);
    final sale = Sale()
      ..saleType = SaleType.cash
      ..bikeId = bike.id
      ..customerId = customer.id
      ..totalAmount = 150000
      ..receivedAmount = 150000;
    await env.isar.writeTxn(() async {
      await env.isar.sales.put(sale);
      bike
        ..status = BikeStatusEnum.sold
        ..dateSold = DateTime(2026, 1, 1)
        ..isCustomerPapersDelivered = true;
      await env.isar.bikes.put(bike);
      await env.isar.investments.put(Investment()
        ..type = InvestmentTypeEnum.bikeSale
        ..amount = 150000
        ..date = DateTime(2026, 1, 1)
        ..bikeId = bike.id
        ..saleId = sale.id
        ..profitAmount = 50000
        ..description = 'Cash Sale Revenue — Honda CG125');
      await env.isar.witness.put(Witness()
        ..fullName = 'W'
        ..cnicNumber = 'x'
        ..phoneNumber = 'y'
        ..contractId = -sale.id);
    });
    return sale;
  }

  group('SalesService.deleteSaleWithCascade', () {
    test('cash sale: removes its revenue record and frees the bike', () async {
      final bike = await env.addBike();
      final sale = await cashSale(bike);

      final ok = await SalesService().deleteSaleWithCascade(sale.id);

      expect(ok, isTrue);
      expect(await env.isar.investments.count(), 0);
      expect(await env.isar.witness.count(), 0);
      final b = (await env.isar.bikes.get(bike.id))!;
      expect(b.status, BikeStatusEnum.available);
      expect(b.dateSold, isNull);
      expect(b.isCustomerPapersDelivered, isFalse);
    });

    test('installment sale: removes contract, payments and installment revenue', () async {
      final bike = await env.addBike();
      final customer = await env.addCustomer();
      final contract = await env.addContract(bike: bike, customer: customer);
      await env.isar.writeTxn(() async {
        await env.isar.payments.put(Payment()
          ..contractId = contract.id
          ..amount = 10000);
        await env.isar.investments.put(Investment()
          ..type = InvestmentTypeEnum.installmentPayment
          ..amount = 10000
          ..date = DateTime(2026)
          ..bikeId = bike.id
          ..installmentContractId = contract.id);
      });
      final sale = (await env.isar.sales.where().findAll()).single;

      await SalesService().deleteSaleWithCascade(sale.id);

      expect(await env.isar.installmentContracts.count(), 0);
      expect(await env.isar.payments.count(), 0);
      expect(await env.isar.investments.count(), 0);
      expect((await env.isar.bikes.get(bike.id))!.status, BikeStatusEnum.available);
    });

    test('does not touch another sale\'s revenue', () async {
      final b1 = await env.addBike(engine: 'E1', chassis: 'ABC');
      final b2 = await env.addBike(engine: 'E2', chassis: 'ABC-2');
      final s1 = await cashSale(b1);
      await cashSale(b2, cnic: '35201-2222222-2');

      await SalesService().deleteSaleWithCascade(s1.id);

      final left = await env.isar.investments.where().findAll();
      expect(left.single.bikeId, b2.id);
    });
  });

  group('deleting stock that was sold is blocked', () {
    test('InventoryService.deleteBike refuses a sold bike', () async {
      final bike = await env.addBike();
      await cashSale(bike);

      await expectLater(InventoryService().deleteBike(bike.id), throwsStateError);
      expect(await env.isar.bikes.get(bike.id), isNotNull);
    });

    test('SupplierService.deletePurchaseBatch refuses a batch with sold bikes', () async {
      final supplier = Supplier()
        ..name = 'Dealer'
        ..cnic = '1'
        ..phone = '2';
      final b1 = await env.addBike(engine: 'E1', chassis: 'C1');
      final b2 = await env.addBike(engine: 'E2', chassis: 'C2');
      final batch = PurchaseBatch()
        ..purchaseDate = DateTime(2026)
        ..totalAmount = 200000
        ..totalUnits = 2;
      await env.isar.writeTxn(() async {
        await env.isar.suppliers.put(supplier);
        await env.isar.purchaseBatchs.put(batch);
        batch.supplier.value = supplier;
        await batch.supplier.save();
        for (final b in [b1, b2]) {
          b.batch.value = batch;
          await b.batch.save();
        }
      });
      await cashSale(b2);

      await expectLater(SupplierService().deletePurchaseBatch(batch), throwsStateError);
      expect(await env.isar.bikes.count(), 2);
      expect(await env.isar.purchaseBatchs.count(), 1);
    });
  });

  group('CustomerRepository.deleteCustomerWithHistory', () {
    test('frees the bikes and removes the revenue records', () async {
      final bike = await env.addBike();
      final sale = await cashSale(bike);

      await CustomerRepository().deleteCustomerWithHistory(sale.customerId);

      expect(await env.isar.sales.count(), 0);
      expect(await env.isar.investments.count(), 0);
      expect((await env.isar.bikes.get(bike.id))!.status, BikeStatusEnum.available);
    });
  });
}
