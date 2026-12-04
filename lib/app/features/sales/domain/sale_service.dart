import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/core/utils/installment_calculator.dart';
import 'package:tahir_showroom/app/core/utils/installment_schedule.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/data/models/witness.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_guard.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_tax_service.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';

class SaleCustomerDetails {
  const SaleCustomerDetails({
    required this.cnic,
    required this.name,
    required this.phone,
    this.fatherName,
    this.address,
    this.profileFilename,
    this.cnicFrontFilename,
    this.cnicBackFilename,
  });

  final String cnic;
  final String name;
  final String phone;
  final String? fatherName;
  final String? address;
  final String? profileFilename;
  final String? cnicFrontFilename;
  final String? cnicBackFilename;
}

class SaleWitnessDetails {
  const SaleWitnessDetails({
    required this.name,
    required this.cnic,
    required this.phone,
    required this.isPrimary,
    this.address,
    this.cnicFrontFilename,
    this.cnicBackFilename,
  });

  final String name;
  final String cnic;
  final String phone;
  final bool isPrimary;
  final String? address;
  final String? cnicFrontFilename;
  final String? cnicBackFilename;
}

class SaleInstallmentTerms {
  const SaleInstallmentTerms({
    required this.calculation,
    required this.discountAmount,
    required this.markupType,
    required this.markupValue,
    required this.months,
  });

  final InstallmentCalculationResult calculation;
  final double discountAmount;
  final MarkupType markupType;
  final double markupValue;
  final int months;
}

/// A validated checkout with media already copied to the showroom folder.
class SaleRequest {
  const SaleRequest({
    required this.bikeId,
    required this.customer,
    required this.receivedAmount,
    this.installment,
    this.witnesses = const [],
    this.customerPapersDelivered = false,
    this.customerPapersPromisedDate,
    this.confirmedTax,
    this.taxBases = const {},
  });

  final int bikeId;
  final SaleCustomerDetails customer;
  final double receivedAmount;
  final SaleInstallmentTerms? installment;
  final List<SaleWitnessDetails> witnesses;
  final bool customerPapersDelivered;
  final DateTime? customerPapersPromisedDate;
  final TaxQuote? confirmedTax;
  final Map<String, VerifiedTaxBase> taxBases;
}

typedef SaleCommitResult = ({Sale sale, Bike bike, SaleTaxRecord? tax});

class SaleService {
  const SaleService(this._isarService, this._investmentService);

  final IsarService _isarService;
  final InvestmentService _investmentService;

  Future<SaleCommitResult> commit(SaleRequest request) async {
    SignedLicense.ensureWritable();
    final isar = _isarService.isar;
    return isar.writeTxn(() async {
      final now = DateTime.now();
      final customer = await _saveCustomer(isar, request.customer, now);
      final bike = await claimBikeForSaleInTxn(isar, request.bikeId);
      final installment = request.installment;
      final config = await SalesTaxService(isar).config();
      final used = bike.condition == BikeConditionEnum.usedBike;
      final rules = SalesTaxService.applicable(config,
          used: used, installment: installment != null);
      TaxQuote? quote;
      if (rules.isNotEmpty) {
        quote = SalesTaxService.quote(config,
            enteredPaisa: SalesTaxService.toPaisa(installment == null
                ? request.receivedAmount
                : bike.cashSalePrice - installment.discountAmount),
            used: used,
            installment: installment != null,
            bases: request.taxBases);
      }
      if (quote?.signature != request.confirmedTax?.signature) {
        throw const TaxValidationException(
            'Tax or bike pricing changed. Review the new total and confirm again.');
      }
      quote?.requireCollectionRegistration();
      final received = quote != null && installment == null
          ? quote.netPaisa / 100
          : request.receivedAmount;
      final calculation = installment == null
          ? null
          : quote == null
              ? installment.calculation
              : InstallmentCalculator.calculate(
                  originalPrice: bike.cashSalePrice,
                  cashPrice: quote.netPaisa / 100,
                  markupType: installment.markupType,
                  markupValue: installment.markupValue,
                  downPayment: received,
                  months: installment.months,
                  roundMarkupToPaisa: true,
                );
      if (quote != null &&
          calculation != null &&
          SalesTaxService.toPaisa(received) >=
              SalesTaxService.toPaisa(calculation.grandTotal)) {
        throw const TaxValidationException(
            'Down payment must be below the tax-exclusive installment total.');
      }

      bike
        ..status = installment == null
            ? BikeStatusEnum.sold
            : BikeStatusEnum.installment
        ..dateSold = now
        ..isCustomerPapersDelivered = request.customerPapersDelivered
        ..customerPapersPromisedDate = request.customerPapersPromisedDate;
      await isar.bikes.put(bike);

      final listPrice = bike.cashSalePrice;
      final discount = installment?.discountAmount ??
          (listPrice > request.receivedAmount
              ? listPrice - request.receivedAmount
              : 0.0);
      final sale = Sale()
        ..saleDate = now
        ..saleType = installment == null ? SaleType.cash : SaleType.installment
        ..bikeId = bike.id
        ..customerId = customer.id
        ..totalAmount = calculation?.grandTotal ?? received
        ..receivedAmount = received
        ..discountAmount = discount
        ..discountPercentage = listPrice > 0 ? (discount / listPrice) * 100 : 0;

      int? contractId;
      if (installment != null) {
        final firstDue = InstallmentSchedule.dueDateFor(now, 1);
        final contract = InstallmentContract()
          ..bikeId = bike.id
          ..customerId = customer.id
          ..cashPrice =
              quote == null ? listPrice : calculation!.cashPrice + discount
          ..discountAmount = sale.discountAmount
          ..discountPercentage = sale.discountPercentage
          ..markupType = installment.markupType
          ..markupValue = installment.markupValue
          ..totalMarkupAmount = calculation!.totalMarkup
          ..totalAmount = sale.totalAmount
          ..downPayment = received
          ..months = installment.months
          ..monthlyEMI = calculation.monthlyEMI
          ..contractDate = now
          ..firstDueDate = firstDue
          ..nextDueDate = firstDue
          ..dayOfMonth = firstDue.day
          ..totalPaid = received
          ..paymentsMade = 0
          ..status = ContractStatusEnum.active;
        contractId = await isar.installmentContracts.put(contract);
        sale.installmentContractId = contractId;
      }
      await isar.sales.put(sale);

      for (final witness in request.witnesses) {
        await isar.witness.put(Witness()
          ..fullName = witness.name
          ..cnicNumber = witness.cnic
          ..phoneNumber = witness.phone
          ..address = witness.address
          ..cnicFrontFilename = witness.cnicFrontFilename
          ..cnicBackFilename = witness.cnicBackFilename
          ..contractId = contractId ?? -sale.id
          ..isPrimary = witness.isPrimary);
      }

      if (contractId == null) {
        await _investmentService.recordBikeSaleRevenue(
          bikeId: bike.id,
          saleAmount: received,
          purchasePrice: bike.purchasePrice,
          saleId: sale.id,
          bikeName: '${bike.model} ${bike.brand}',
          inTransaction: true,
        );
      } else {
        await isar.payments.put(Payment()
          ..amount = received
          ..paymentDate = now
          ..notes = 'Down Payment'
          ..isDownPayment = true
          ..contractId = contractId);
        if (received > 0) {
          await _investmentService.recordInstallmentPaymentRevenue(
            contractId: contractId,
            amount: received,
            bikeId: bike.id,
            previousTotalPaid: 0,
            purchasePrice: bike.purchasePrice,
            description: 'Down Payment — ${bike.model} ${bike.brand}',
            inTransaction: true,
          );
        }
      }
      SaleTaxRecord? tax;
      if (quote != null) {
        if (config.series.isEmpty) config.series = SalesTaxService.newKey();
        final net = SalesTaxService.toPaisa(sale.totalAmount);
        final upfront = SalesTaxService.toPaisa(received) + quote.taxPaisa;
        tax = SaleTaxRecord()
          ..saleId = sale.id
          ..saleUid = sale.uid
          ..receiptNumber = '${config.series}-${config.nextNumber++}'
          ..issuedAt = now
          ..strn = quote.strn
          ..bike = '${bike.model} ${bike.brand} (${bike.engineNumber})'
          ..customer = customer.fullName
          ..installment = installment != null
          ..priceMode = quote.mode!
          ..netPaisa = net
          ..grossPaisa = net + quote.taxPaisa
          ..taxPaisa = quote.taxPaisa
          ..upfrontPaisa = upfront
          ..originalMonthlyPaisa = calculation == null
              ? null
              : (calculation.monthlyEMI * 100).round()
          ..originalMonths = installment?.months
          ..lines = quote.lines;
        await isar.taxConfigs.put(config);
        await isar.saleTaxRecords.put(tax);
      }
      return (sale: sale, bike: bike, tax: tax);
    });
  }

  Future<Customer> _saveCustomer(
    Isar isar,
    SaleCustomerDetails details,
    DateTime now,
  ) async {
    final customer = await isar.customers
            .filter()
            .cnicNumberEqualTo(details.cnic)
            .findFirst() ??
        (Customer()
          ..cnicNumber = details.cnic
          ..address = ''
          ..dateRegistered = now);
    customer
      ..fullName = details.name
      ..fatherName = details.fatherName
      ..phoneNumber = details.phone
      ..address = details.address ?? customer.address
      ..profileImageFilename =
          details.profileFilename ?? customer.profileImageFilename
      ..cnicFrontFilename =
          details.cnicFrontFilename ?? customer.cnicFrontFilename
      ..cnicBackFilename =
          details.cnicBackFilename ?? customer.cnicBackFilename;
    await isar.customers.put(customer);
    return customer;
  }
}

// Authored by: Moazzam Samoo
