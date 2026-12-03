import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/features/procurement/presentation/controllers/supplier_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  BikeEntry entry() => BikeEntry()
    ..engineNumber = ' E1 '
    ..chassisNumber = 'C1'
    ..model = 'Honda'
    ..brand = 'CG125'
    ..color = 'Red'
    ..modelYear = 2025
    ..purchasePrice = 100000
    ..condition = BikeConditionEnum.usedBike
    ..registrationNumber = 'LEA-123';

  group('BikeEntry.applyTo', () {
    test('batch "papers received" goes to the DEALER papers fields', () {
      final e = entry()
        ..isPapersReceived = false
        ..papersPromisedDate = DateTime(2026, 2, 1);
      final bike = Bike();
      e.applyTo(bike);

      expect(bike.isDealerPapersCollected, isFalse);
      expect(bike.dealerPapersPromisedDate, DateTime(2026, 2, 1));
      expect(bike.isCustomerPapersDelivered, isFalse);
      expect(bike.customerPapersPromisedDate, isNull);
    });

    test('received papers clear the promised date', () {
      final e = entry()
        ..isPapersReceived = true
        ..papersPromisedDate = DateTime(2026, 2, 1);
      final bike = Bike();
      e.applyTo(bike);
      expect(bike.isDealerPapersCollected, isTrue);
      expect(bike.dealerPapersPromisedDate, isNull);
    });

    test('copies identity and price, trimming numbers', () {
      final bike = Bike();
      entry().applyTo(bike);
      expect(bike.engineNumber, 'E1');
      expect(bike.model, 'Honda');
      expect(bike.brand, 'CG125');
      expect(bike.purchasePrice, 100000);
      expect(bike.registrationNumber, 'LEA-123');
    });

    test('new bikes have no registration number', () {
      final bike = Bike();
      (entry()..condition = BikeConditionEnum.newBike).applyTo(bike);
      expect(bike.registrationNumber, isNull);
    });
  });

  group('BikeEntry.fromBike', () {
    test('reads dealer papers back for edit mode', () {
      final bike = Bike()
        ..engineNumber = 'E1'
        ..chassisNumber = 'C1'
        ..model = 'Honda'
        ..brand = 'CG125'
        ..color = 'Red'
        ..modelYear = 2025
        ..purchasePrice = 1
        ..cashSalePrice = 2
        ..isDealerPapersCollected = false
        ..dealerPapersPromisedDate = DateTime(2026, 3, 3);
      final e = BikeEntry.fromBike(bike);
      expect(e.isPapersReceived, isFalse);
      expect(e.papersPromisedDate, DateTime(2026, 3, 3));
      expect(e.existingBike, same(bike));
    });
  });

  group('SupplierController.batchCashNeeded', () {
    test('a new batch needs its whole price', () {
      expect(SupplierController.batchCashNeeded(newTotal: 300000, previousTotal: 0), 300000);
    });
    test('editing a batch only needs the increase', () {
      expect(SupplierController.batchCashNeeded(newTotal: 600000, previousTotal: 500000), 100000);
    });
    test('lowering a batch needs no cash (it frees some)', () {
      expect(SupplierController.batchCashNeeded(newTotal: 400000, previousTotal: 500000), 0);
    });
    test('no change needs no cash', () {
      expect(SupplierController.batchCashNeeded(newTotal: 500000, previousTotal: 500000), 0);
    });
  });
}
