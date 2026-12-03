import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/utils/installment_calculator.dart';
import 'package:tahir_showroom/app/core/utils/installment_schedule.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/witness.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_guard.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late SaleService service;

  setUp(() async {
    env = await TestEnv.create();
    service = SaleService(env.isarService, InvestmentService());
  });
  tearDown(() => env.dispose());

  SaleRequest request(
    Bike bike, {
    String cnic = '35201-1234567-1',
    double received = 140000,
    SaleInstallmentTerms? installment,
  }) =>
      SaleRequest(
        bikeId: bike.id,
        customer: SaleCustomerDetails(
          cnic: cnic,
          name: 'New name',
          phone: '0300-1111111',
          cnicFrontFilename: 'cnic_front.jpg',
        ),
        receivedAmount: received,
        installment: installment,
        witnesses: const [
          SaleWitnessDetails(
            name: 'Witness One',
            cnic: '35201-2222222-1',
            phone: '',
            isPrimary: true,
            cnicBackFilename: 'w1_back.jpg',
          ),
        ],
        customerPapersPromisedDate: DateTime(2027, 1, 31),
      );

  SaleInstallmentTerms terms(double downPayment) => SaleInstallmentTerms(
        calculation: InstallmentCalculator.calculate(
          originalPrice: 150000,
          cashPrice: 145000,
          markupType: MarkupType.fixed,
          markupValue: 15000,
          downPayment: downPayment,
          months: 7,
        ),
        discountAmount: 5000,
        markupType: MarkupType.fixed,
        markupValue: 15000,
        months: 7,
      );

  test(
      'cash updates the customer and saves stock, witnesses and revenue together',
      () async {
    final bike = await env.addBike();
    final customer = await env.addCustomer();
    customer
      ..address = 'Existing address'
      ..profileImageFilename = 'profile.jpg';
    await env.isar.writeTxn(() => env.isar.customers.put(customer));

    final result = await service.commit(request(bike));

    final sale = (await env.isar.sales.get(result.sale.id))!;
    expect(sale.saleType, SaleType.cash);
    expect(sale.discountAmount, 10000);
    expect(sale.totalAmount, 140000);
    expect(sale.receivedAmount, 140000);
    expect(sale.customerId, customer.id);
    final savedCustomer = (await env.isar.customers.get(customer.id))!;
    expect(savedCustomer.fullName, 'New name');
    expect(savedCustomer.address, 'Existing address');
    expect(savedCustomer.profileImageFilename, 'profile.jpg');
    expect(savedCustomer.cnicFrontFilename, 'cnic_front.jpg');
    final sold = (await env.isar.bikes.get(bike.id))!;
    expect(sold.status, BikeStatusEnum.sold);
    expect(sold.isCustomerPapersDelivered, isFalse);
    expect(sold.customerPapersPromisedDate, DateTime(2027, 1, 31));
    final witness = (await env.isar.witness.where().findAll()).single;
    expect(witness.contractId, -sale.id);
    expect(witness.cnicBackFilename, 'w1_back.jpg');
    final ledger = (await env.isar.investments.where().findAll()).single;
    expect(ledger.saleId, sale.id);
    expect(ledger.type, InvestmentTypeEnum.bikeSale);
    expect(ledger.profitAmount, 40000);
    expect(await env.isar.payments.count(), 0);
    expect(await env.isar.installmentContracts.count(), 0);
  });

  for (final down in [0.0, 20000.0]) {
    test('installment with Rs $down down records its plan and collection',
        () async {
      final bike = await env.addBike();
      final installment = terms(down);

      final result = await service
          .commit(request(bike, received: down, installment: installment));

      expect(result.bike.status, BikeStatusEnum.installment);
      final sale = result.sale;
      final contract = (await env.isar.installmentContracts
          .get(sale.installmentContractId!))!;
      expect(sale.saleType, SaleType.installment);
      expect(sale.totalAmount, 160000);
      expect(sale.discountAmount, 5000);
      expect(contract.totalPaid, down);
      expect(contract.paymentsMade, 0);
      expect(contract.monthlyEMI, installment.calculation.monthlyEMI);
      expect(contract.firstDueDate,
          InstallmentSchedule.dueDateFor(sale.saleDate, 1));
      expect(contract.nextDueDate, contract.firstDueDate);
      final payment = (await env.isar.payments.where().findAll()).single;
      expect(payment.contractId, contract.id);
      expect(payment.isDownPayment, isTrue);
      expect(payment.amount, down);
      expect((await env.isar.witness.where().findAll()).single.contractId,
          contract.id);
      final ledger = await env.isar.investments.where().findAll();
      if (down == 0) {
        expect(ledger, isEmpty);
      } else {
        expect(ledger.single.installmentContractId, contract.id);
        expect(ledger.single.amount, down);
      }
    });
  }

  test(
      'a stale bike rejects checkout and rolls back a preceding customer update',
      () async {
    final bike = await env.addBike(status: BikeStatusEnum.sold);
    final customer = await env.addCustomer();

    await expectLater(service.commit(request(bike)),
        throwsA(isA<BikeNotAvailableException>()));

    expect((await env.isar.customers.get(customer.id))!.fullName,
        customer.fullName);
    expect(await env.isar.sales.count(), 0);
    expect(await env.isar.installmentContracts.count(), 0);
    expect(await env.isar.payments.count(), 0);
    expect(await env.isar.witness.count(), 0);
    expect(await env.isar.investments.count(), 0);
  });

  test('simultaneous checkouts of one bike commit one sale and one customer',
      () async {
    final bike = await env.addBike();
    Future<bool> sell(String cnic) async {
      try {
        await service.commit(request(bike, cnic: cnic));
        return true;
      } on BikeNotAvailableException {
        return false;
      }
    }

    final results = await Future.wait([sell('NO-CNIC-1'), sell('NO-CNIC-2')]);

    expect(results, unorderedEquals([true, false]));
    expect(await env.isar.sales.count(), 1);
    expect(await env.isar.customers.count(), 1);
    expect(await env.isar.witness.count(), 1);
    expect(await env.isar.investments.count(), 1);
  });
}

// Authored by: Moazzam Samoo
