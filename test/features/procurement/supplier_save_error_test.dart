import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/procurement/presentation/controllers/supplier_controller.dart';

void main() {
  test('a duplicate-CNIC refusal is shown as plain text', () {
    final message = SupplierController.saveErrorMessage(ArgumentError(
        'Supplier "Abbas Khan" already has CNIC 41949-2939293-2'));
    expect(message, 'Supplier "Abbas Khan" already has CNIC 41949-2939293-2');
  });

  test('any other save failure still gives the user a message', () {
    expect(SupplierController.saveErrorMessage(Exception('disk full')),
        contains('disk full'));
  });
}

// Authored by: Moazzam Samoo
