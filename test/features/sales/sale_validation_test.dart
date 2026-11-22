import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/sales/presentation/controllers/new_sale_controller.dart';

void main() {
  group('NewSaleController.installmentBlockingError', () {
    String? check({double price = 150000, double down = 20000, double discount = 0, int months = 12}) =>
        NewSaleController.installmentBlockingError(
            bikePrice: price, downPayment: down, discount: discount, months: months);

    test('a valid plan has no error', () => expect(check(), isNull));

    test('a bike without a sale price cannot be sold on installments', () {
      expect(check(price: 0), contains('price'));
    });

    test('months must be at least 1', () => expect(check(months: 0), isNotNull));

    test('down payment cannot be negative', () => expect(check(down: -1), isNotNull));

    test('down payment must be below the discounted price', () {
      expect(check(down: 150000), isNotNull);
      expect(check(down: 140000, discount: 10000), isNotNull);
    });

    test('discount cannot exceed the price', () => expect(check(discount: 200000), isNotNull));
  });

  group('NewSaleController.cashBlockingError', () {
    test('a cash sale needs an amount above zero', () {
      expect(NewSaleController.cashBlockingError(''), isNotNull);
      expect(NewSaleController.cashBlockingError('0'), isNotNull);
      expect(NewSaleController.cashBlockingError('abc'), isNotNull);
      expect(NewSaleController.cashBlockingError('1,50,000'), isNull);
    });
  });

  group('NewSaleController.customerCnicForSale', () {
    test('keeps an entered CNIC (trimmed)', () {
      expect(NewSaleController.customerCnicForSale(' 35201-1234567-1 '), '35201-1234567-1');
    });

    test('a blank CNIC gets a unique placeholder so customers are never merged', () {
      final a = NewSaleController.customerCnicForSale('');
      final b = NewSaleController.customerCnicForSale('  ');
      expect(a, startsWith(NewSaleController.noCnicPrefix));
      expect(a, isNot(b));
    });
  });

  group('NewSaleController.witnessMissingFields', () {
    test('an empty witness is reported once', () {
      expect(NewSaleController.witnessMissingFields(1,
          name: '', cnic: '', phone: '', address: '', hasFront: false, hasBack: false),
          ['Witness 1 (All details missing)']);
    });

    test('a partly filled witness lists what is missing', () {
      expect(
        NewSaleController.witnessMissingFields(2,
            name: 'Ali', cnic: '', phone: '0300', address: 'x', hasFront: true, hasBack: false),
        ['Witness 2 CNIC Back Image', 'Witness 2 CNIC'],
      );
    });

    test('a witness is saved when a name is given (same rule for both)', () {
      expect(NewSaleController.shouldSaveWitness(name: 'Ali', cnic: ''), isTrue);
      expect(NewSaleController.shouldSaveWitness(name: ' ', cnic: '123'), isFalse);
    });
  });
}
