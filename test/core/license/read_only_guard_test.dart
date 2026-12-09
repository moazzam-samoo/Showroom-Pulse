import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/data/models/supplier.dart';
import 'package:tahir_showroom/app/features/customers/data/repositories/customer_repository.dart';
import 'package:tahir_showroom/app/features/installments/data/repositories/installment_repository.dart';
import 'package:tahir_showroom/app/features/inventory/domain/inventory_service.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/procurement/domain/supplier_service.dart';
import 'package:tahir_showroom/app/features/reports/domain/expense_service.dart';
import 'package:tahir_showroom/app/features/reports/domain/tax_remittance_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_service.dart';

import '../../helpers/test_env.dart';

/// After the grace period every user action that adds or changes records is
/// refused with LicenseReadOnlyException, and nothing is written.
void main() {
  late TestEnv env;
  late InvestmentService investment;
  final keys = LicenseKeys.generate();
  var now = DateTime(2027, 1, 1);

  setUp(() async {
    env = await TestEnv.create();
    investment = Get.put(InvestmentService());
    Get.put(SupplierService());
    SignedLicense.publicKey = keys.publicKey;
    SignedLicense.clock = () => now;
    SignedLicense.fetchRemote = (_) async => null;
    SharedPreferences.setMockInitialValues({
      SignedLicense.tokenKey: LicenseToken.sign(
        LicenseData(
          licenseId: 'L',
          showroom: 'Demo',
          devices: const ['PC'],
          plan: LicensePlan.offline,
          branches: 1,
          features: const [],
          issuedAt: DateTime.utc(2026),
          validUntil: DateTime.utc(2027, 1, 31),
        ),
        keys.privateKey,
      ),
    });
  });
  tearDown(() async {
    SignedLicense.resetForTest();
    await env.dispose();
  });

  Future<void> goReadOnly() async {
    now = DateTime(2027, 3, 1);
    await SignedLicense.load('PC', online: false);
    expect(SignedLicense.isReadOnly, isTrue);
  }

  Matcher refused() => throwsA(isA<LicenseReadOnlyException>());

  test('every write entry point is refused and the database is unchanged',
      () async {
    await investment.addCapitalInvestment(amount: 500000, date: DateTime(2026, 12));
    final bike = await env.addBike(engine: 'E1', chassis: 'C1');
    final customer = await env.addCustomer();
    final sold = await env.addBike(engine: 'E2', chassis: 'C2');
    final contract = await env.addContract(bike: sold, customer: customer);
    final supplier = await SupplierService().createSupplier('S', '', '0300');
    await goReadOnly();

    final counts = [
      await env.isar.bikes.count(),
      await env.isar.investments.count(),
      await env.isar.payments.count(),
      await env.isar.expenses.count(),
      await env.isar.suppliers.count(),
    ];

    final inventory = InventoryService();
    final newBike = Bike()
      ..engineNumber = 'E9'
      ..chassisNumber = 'C9'
      ..model = 'Honda'
      ..brand = 'CD70'
      ..color = 'Red'
      ..modelYear = 2026
      ..purchasePrice = 1
      ..cashSalePrice = 1;
    await expectLater(inventory.addBike(newBike), refused());
    await expectLater(inventory.updateBike(bike..cashSalePrice = 9), refused());
    await expectLater(inventory.deleteBike(bike.id), refused());

    await expectLater(
        investment.addCapitalInvestment(amount: 1, date: now), refused());
    await expectLater(
        investment.recordWithdrawal(
            amount: 1, date: now, category: InvestmentCategoryEnum.personalCapital),
        refused());

    final expenses = ExpenseService();
    await expectLater(
        expenses.addExpense(Expense()
          ..category = 'Rent'
          ..amount = 1
          ..date = now),
        refused());

    final remittances = TaxRemittanceService(Get.find<IsarService>().isar);
    await expectLater(
        remittances.save(TaxRemittance()
          ..amountPaisa = 100
          ..reference = 'R'),
        refused());
    await expectLater(remittances.delete(1), refused());

    final suppliers = SupplierService();
    await expectLater(suppliers.createSupplier('T', '', '0300'), refused());
    await expectLater(
        suppliers.savePurchaseBatch(
            supplier: supplier, date: now, billImage: null, bikes: [newBike]),
        refused());
    await expectLater(suppliers.deleteSupplierOnly(supplier), refused());

    final installments = InstallmentRepository();
    await expectLater(
        installments.recordPayment(
            contractId: contract.id, amount: 100, method: PaymentMethod.cash),
        refused());
    await expectLater(
        installments.applyDiscountToContract(
            contractId: contract.id, newRemainingAmount: 1),
        refused());
    await expectLater(
        installments.adminCompleteContract(
            contractId: contract.id, allPaymentReceived: true),
        refused());

    final customers = CustomerRepository();
    await expectLater(
        customers.addCustomer(
            fullName: 'X', cnicNumber: '42101-0000000-1', phoneNumber: '0300'),
        refused());
    await expectLater(customers.deleteCustomer(customer.id), refused());

    await expectLater(
        SaleService(Get.find<IsarService>(), investment).commit(SaleRequest(
          bikeId: bike.id,
          customer: const SaleCustomerDetails(
              cnic: '42101-0000000-2', name: 'Y', phone: '0300'),
          receivedAmount: 1,
        )),
        refused());
    final saleId = (await env.isar.sales.where().findFirst())!.id;
    await expectLater(SalesService().deleteSaleWithCascade(saleId), refused());
    await expectLater(Get.find<IsarService>().clearAllData(), refused()); // factory reset

    expect([
      await env.isar.bikes.count(),
      await env.isar.investments.count(),
      await env.isar.payments.count(),
      await env.isar.expenses.count(),
      await env.isar.suppliers.count(),
    ], counts);
  });

  test('during grace the same actions still work', () async {
    now = DateTime(2027, 2, 10);
    await SignedLicense.load('PC', online: false);
    expect(SignedLicense.current.value!.state, LicenseState.grace);
    await investment.addCapitalInvestment(amount: 100, date: now);
    await InventoryService().addBike(Bike()
      ..engineNumber = 'G1'
      ..chassisNumber = 'G1'
      ..model = 'Honda'
      ..brand = 'CD70'
      ..color = 'Red'
      ..modelYear = 2026
      ..purchasePrice = 1
      ..cashSalePrice = 1);
    expect(await env.isar.bikes.count(), 1);
  });
}
// Authored by: Moazzam Samoo
