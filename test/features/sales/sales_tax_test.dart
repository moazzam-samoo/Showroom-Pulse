import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/services/backup_service.dart';
import 'package:tahir_showroom/app/core/services/report_pdf_service.dart';
import 'package:tahir_showroom/app/core/utils/installment_calculator.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_reversal.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_tax_service.dart';
import 'package:tahir_showroom/app/features/sales/presentation/controllers/sales_controller.dart';

import '../../helpers/test_env.dart';

TaxConfig config({TaxPriceMode mode = TaxPriceMode.addOn}) => TaxConfig()
  ..enabled = true
  ..mode = mode
  ..strn = '1234567890123'
  ..rules = [
    TaxRule()
      ..key = 'gst'
      ..enabled = true
      ..federal = true
      ..name = 'GST'
      ..value = 1800
  ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('exclusive and inclusive tax conserve the receipt total in paisa', () {
    final addOn = SalesTaxService.quote(config(),
        enteredPaisa: 10000000, used: false, installment: false);
    final included = SalesTaxService.quote(config(mode: TaxPriceMode.included),
        enteredPaisa: 11800000, used: false, installment: false);
    for (final quote in [addOn, included]) {
      expect(quote.netPaisa, 10000000);
      expect(quote.taxPaisa, 1800000);
      expect(quote.grossPaisa, 11800000);
    }
  });

  test(
      'fixed tax and verified percentage are separated from the inclusive price',
      () {
    final settings = config(mode: TaxPriceMode.included);
    settings.rules.add(TaxRule()
      ..key = 'fee'
      ..enabled = true
      ..name = 'Levy'
      ..fixed = true
      ..value = 5000);
    expect(
        () => SalesTaxService.quote(settings,
            enteredPaisa: 11800000, used: true, installment: false),
        throwsA(isA<TaxValidationException>()));
    final quote = SalesTaxService.quote(settings,
        enteredPaisa: 11800000,
        used: true,
        installment: false,
        bases: {'gst': (paisa: 100000, reference: 'Dealer valuation 1')});
    expect(quote.taxPaisa, 23000);
    expect(quote.grossPaisa, 11800000);
    expect(quote.lines.first.reference, 'Dealer valuation 1');
  });

  group('with real Isar', () {
    late TestEnv env;
    late SalesTaxService taxes;
    late SaleService sales;

    setUp(() async {
      env = await TestEnv.create();
      taxes = SalesTaxService(env.isar);
      sales = SaleService(env.isarService, InvestmentService());
    });
    tearDown(() => env.dispose());

    const customer = SaleCustomerDetails(
        cnic: 'NO-CNIC-tax-test', name: 'Demo customer', phone: '03000000000');

    test('the default previews 18% without STRN and guards federal collection',
        () async {
      expect((await taxes.config()).enabled, isFalse);
      final draft = await taxes.config();
      SalesTaxService.setEnabled(draft, true);
      await taxes.save(draft);
      final saved = await taxes.config();
      final quote = SalesTaxService.quote(saved,
          enteredPaisa: 10000000, used: false, installment: false);
      expect(quote.grossPaisa, 11800000);
      expect(quote.requiresRegistration, isTrue);
      final bike = await env.addBike();
      await expectLater(
          sales.commit(SaleRequest(
              bikeId: bike.id,
              customer: customer,
              receivedAmount: 100000,
              confirmedTax: quote)),
          throwsA(isA<TaxValidationException>()));
      expect(await env.isar.sales.count(), 0);
      expect(await env.isar.saleTaxRecords.count(), 0);
    });

    test(
        'stale quote rolls back; a confirmed cash quote keeps tax out of the ledger',
        () async {
      final bike = await env.addBike();
      final settings = config(mode: TaxPriceMode.included);
      await taxes.save(settings);
      final quote = SalesTaxService.quote(settings,
          enteredPaisa: 11800000, used: false, installment: false);
      await expectLater(
          sales.commit(SaleRequest(
              bikeId: bike.id, customer: customer, receivedAmount: 118000)),
          throwsA(isA<TaxValidationException>()));
      expect(await env.isar.sales.count(), 0);
      expect((await env.isar.bikes.get(bike.id))!.status,
          BikeStatusEnum.available);
      final saved = await sales.commit(SaleRequest(
          bikeId: bike.id,
          customer: customer,
          receivedAmount: 118000,
          confirmedTax: quote));
      expect(saved.sale.totalAmount, 100000);
      expect(saved.tax!.grossPaisa, 11800000);
      expect(saved.tax!.saleUid, saved.sale.uid, reason: 'the receipt keeps its sale even if the local id is reused');
      expect(
          (await env.isar.investments.where().findAll()).single.amount, 100000);
      settings.rules.single.value = 2000;
      await taxes.save(settings);
      expect((await taxes.receiptForSale(saved.sale.id))!.taxPaisa, 1800000);
      final card = (await SalesService().getSaleById(saved.sale.id))!;
      final invoice = SalesController.invoiceDataFor(card);
      expect((invoice['taxReceipt'] as SaleTaxRecord).taxPaisa, 1800000);
      final pdfPath =
          await ReportPdfService().generateSaleInvoice(saleData: invoice);
      expect(pdfPath, isNotNull);
      expect(
          ascii.decode((await File(pdfPath!).readAsBytes()).take(5).toList()),
          '%PDF-');
      await expectLater(
          env.isar.writeTxn(() => reverseSaleInTxn(env.isar, saved.sale)),
          throwsStateError);
      await env.isar.writeTxn(() => reverseSaleInTxn(env.isar, saved.sale,
          cancellation: (operatorName: 'owner', reason: 'Demo reversal')));
      final record = (await env.isar.saleTaxRecords.where().findAll()).single;
      expect(record.cancelledAt, isNotNull);
      expect(record.taxPaisa, 1800000);
      expect(await env.isar.sales.count(), 0);
    });

    test(
        'installment collects all tax upfront and restores its snapshot from backup',
        () async {
      final bike = await env.addBike(price: 100000);
      final settings = config();
      await taxes.save(settings);
      const bases = {'gst': (paisa: 10000000, reference: 'Market value sheet')};
      final quote = SalesTaxService.quote(settings,
          enteredPaisa: 10000000, used: false, installment: true, bases: bases);
      final saved = await sales.commit(SaleRequest(
        bikeId: bike.id,
        customer: customer,
        receivedAmount: 20000,
        taxBases: bases,
        confirmedTax: quote,
        installment: SaleInstallmentTerms(
            discountAmount: 0,
            markupType: MarkupType.fixed,
            markupValue: 10000,
            months: 6,
            calculation: InstallmentCalculator.calculate(
                originalPrice: 100000,
                cashPrice: 100000,
                markupType: MarkupType.fixed,
                markupValue: 10000,
                downPayment: 20000,
                months: 6)),
      ));
      expect(saved.tax!.upfrontPaisa, 3800000);
      final contract = (await env.isar.installmentContracts
          .get(saved.sale.installmentContractId!))!;
      expect(contract.remainingBalance, 90000);
      expect(contract.monthlyEMI, 15000);
      final backup = BackupService(env.isarService, env.fileService);
      final export = jsonDecode(jsonEncode(await backup.exportDataAsJson()))
          as Map<String, dynamic>;
      await env.isar.writeTxn(() => env.isar.clear());
      await backup.deserializeAllData(export);
      final restored = (await taxes.receiptForSale(saved.sale.id))!;
      expect(restored.receiptNumber, saved.tax!.receiptNumber);
      expect(restored.lines.single.reference, 'Market value sheet');
      await SalesTaxService.rotateReceiptSeries(env.isar);
      expect((await taxes.config()).series,
          isNot(startsWith(restored.receiptNumber.split('-').first)));
    });
  });
}

// Authored by: Moazzam Samoo
