import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/features/sales/presentation/controllers/new_sale_controller.dart';

Bike bike(String maker, String hp, String engine, {double price = 150000}) => Bike()
  ..model = maker
  ..brand = hp
  ..engineNumber = engine
  ..chassisNumber = 'CH-$engine'
  ..color = 'Red'
  ..modelYear = 2025
  ..purchasePrice = 1
  ..cashSalePrice = price;

void main() {
  final stock = [
    bike('Honda', 'CG125', 'E1'),
    bike('honda', 'CD70', 'E2'),
    bike('Suzuki', 'GS150', 'E3', price: 300000),
  ];

  group('NewSaleController.filterBikesForSale', () {
    test('empty query returns all stock', () {
      expect(NewSaleController.filterBikesForSale(stock, ''), hasLength(3));
    });

    test('matches maker, horse power, engine and chassis, ignoring case', () {
      expect(NewSaleController.filterBikesForSale(stock, 'suzuki').single.engineNumber, 'E3');
      expect(NewSaleController.filterBikesForSale(stock, 'cd70').single.engineNumber, 'E2');
      expect(NewSaleController.filterBikesForSale(stock, 'e1').single.engineNumber, 'E1');
      expect(NewSaleController.filterBikesForSale(stock, 'ch-e3').single.engineNumber, 'E3');
    });

    test('matches the price', () {
      expect(NewSaleController.filterBikesForSale(stock, '300000').single.engineNumber, 'E3');
    });
  });

  group('NewSaleController.groupByMaker', () {
    test('groups case-insensitively and keeps the first spelling', () {
      final groups = NewSaleController.groupByMaker(stock);
      expect(groups.keys, ['Honda', 'Suzuki']);
      expect(groups['Honda'], hasLength(2));
    });
  });
}
