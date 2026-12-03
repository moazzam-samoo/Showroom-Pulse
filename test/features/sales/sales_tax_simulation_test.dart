import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;
import 'package:tahir_showroom/app/core/services/backup_service.dart';
import 'package:tahir_showroom/app/core/utils/installment_calculator.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/features/customers/data/repositories/customer_repository.dart';
import 'package:tahir_showroom/app/features/installments/data/repositories/installment_repository.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_reversal.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_service.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_tax_service.dart';

import '../../helpers/test_env.dart';

TaxRule rule(
  String key,
  int value, {
  bool federal = false,
  bool fixed = false,
  bool verified = false,
  TaxScope bikes = TaxScope.all,
  TaxScope sales = TaxScope.all,
}) =>
    TaxRule()
      ..key = key
      ..name = key.toUpperCase()
      ..value = value
      ..enabled = true
      ..federal = federal
      ..fixed = fixed
      ..verified = verified
      ..bikes = bikes
      ..sales = sales;

TaxConfig taxConfig(List<TaxRule> rules,
        {TaxPriceMode mode = TaxPriceMode.addOn, String strn = ''}) =>
    TaxConfig()
      ..enabled = true
      ..mode = mode
      ..strn = strn
      ..rules = rules;

/// Provincial-style rule: no STRN needed, tax on the sale price.
TaxConfig pst({TaxPriceMode mode = TaxPriceMode.addOn}) =>
    taxConfig([rule('pst', 1600)], mode: mode);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('quote simulation (pure math)', () {
    test('2000 random prices conserve every paisa in both price modes', () {
      final random = Random(42);
      final rules = [
        rule('pst', 1600),
        rule('levy', 25),
        rule('fee', 50000, fixed: true),
      ];
      for (var i = 0; i < 2000; i++) {
        // Rs 10,000 .. Rs 10 crore, with random paisa.
        final entered = 1000000 + random.nextInt(1 << 30) * 9;
        final addOn = SalesTaxService.quote(taxConfig(rules),
            enteredPaisa: entered, used: random.nextBool(), installment: false);
        expect(addOn.netPaisa, entered);
        expect(addOn.grossPaisa, entered + addOn.taxPaisa);
        expect(addOn.lines[0].amountPaisa, (entered * 1600 + 5000) ~/ 10000);
        expect(addOn.lines[1].amountPaisa, (entered * 25 + 5000) ~/ 10000);
        expect(addOn.lines[2].amountPaisa, 50000);

        final included = SalesTaxService.quote(
            taxConfig(rules, mode: TaxPriceMode.included),
            enteredPaisa: entered,
            used: false,
            installment: false);
        expect(included.grossPaisa, entered, reason: 'entered $entered');
        expect(included.netPaisa + included.taxPaisa, entered);
        for (final line in included.lines.where((l) => !l.fixed)) {
          final exact = included.netPaisa * line.rateOrAmount / 10000;
          expect((line.amountPaisa - exact).abs(), lessThanOrEqualTo(2),
              reason: '${line.name} on $entered');
          expect(line.basePaisa, included.netPaisa);
        }
      }
    });

    test('rules apply only to their bike condition and sale type', () {
      final config = taxConfig([
        rule('new', 100, bikes: TaxScope.first),
        rule('used', 200, bikes: TaxScope.second),
        rule('cash', 300, sales: TaxScope.first),
        rule('inst', 400, sales: TaxScope.second),
      ]);
      List<String> keys({required bool used, required bool installment}) =>
          SalesTaxService.applicable(config, used: used, installment: installment)
              .map((r) => r.key)
              .toList();
      expect(keys(used: false, installment: false), ['new', 'cash']);
      expect(keys(used: true, installment: false), ['used', 'cash']);
      expect(keys(used: false, installment: true), ['new', 'inst']);
      expect(keys(used: true, installment: true), ['used', 'inst']);
      config.enabled = false;
      expect(keys(used: false, installment: false), isEmpty);
    });

    test('validation rejects broken tax setups', () {
      void rejects(TaxConfig config) => expect(
          () => SalesTaxService.validate(config),
          throwsA(isA<TaxValidationException>()));
      rejects(taxConfig([
        rule('a', 1800, federal: true),
        rule('b', 1700, federal: true, bikes: TaxScope.second),
      ]));
      rejects(taxConfig([rule('a', 100), rule('b', 100)..name = 'a']));
      rejects(taxConfig([rule('a', 10001)]));
      rejects(taxConfig([rule('a', 0, fixed: true)]));
      rejects(taxConfig([rule('a', 100)..enabled = false]));
      // Federal rules for different bikes do not overlap.
      SalesTaxService.validate(taxConfig([
        rule('a', 1800, federal: true, bikes: TaxScope.first),
        rule('b', 1700, federal: true, bikes: TaxScope.second),
      ]));
    });

    test('amount parsing accepts PKR text and refuses the rest', () {
      expect(SalesTaxService.parsePaisa('1,234.5'), 123450);
      expect(SalesTaxService.parsePaisa('18'), 1800);
      expect(SalesTaxService.parsePaisa(' 0.07 '), 7);
      for (final bad in ['', '-5', '1.234', 'abc', '1e5']) {
        expect(SalesTaxService.parsePaisa(bad), isNull, reason: bad);
      }
    });
  });

  group('sale simulation (real Isar)', () {
    late TestEnv env;
    late SalesTaxService taxes;
    late SaleService sales;

    setUp(() async {
      env = await TestEnv.create();
      taxes = SalesTaxService(env.isar);
      sales = SaleService(env.isarService, InvestmentService());
    });
    tearDown(() => env.dispose());

    SaleCustomerDetails customer([String cnic = '35201-0000000-1']) =>
        SaleCustomerDetails(cnic: cnic, name: 'Buyer $cnic', phone: '0300');

    Future<SaleCommitResult> cashSale(Bike bike, double amount,
        {String cnic = '35201-0000000-1'}) async {
      final config = await taxes.config();
      final quote = SalesTaxService.applicable(config,
                  used: bike.condition == BikeConditionEnum.usedBike,
                  installment: false)
              .isEmpty
          ? null
          : SalesTaxService.quote(config,
              enteredPaisa: SalesTaxService.toPaisa(amount),
              used: bike.condition == BikeConditionEnum.usedBike,
              installment: false);
      return sales.commit(SaleRequest(
          bikeId: bike.id,
          customer: customer(cnic),
          receivedAmount: amount,
          confirmedTax: quote));
    }

    SaleInstallmentTerms terms(double cashPrice,
            {double markup = 20000, double down = 30000, int months = 6}) =>
        SaleInstallmentTerms(
          discountAmount: 0,
          markupType: MarkupType.fixed,
          markupValue: markup,
          months: months,
          calculation: InstallmentCalculator.calculate(
              originalPrice: cashPrice,
              cashPrice: cashPrice,
              markupType: MarkupType.fixed,
              markupValue: markup,
              downPayment: down,
              months: months),
        );

    test('taxes off: a sale writes no receipt and keeps the old totals',
        () async {
      final bike = await env.addBike(price: 150000);
      final saved = await cashSale(bike, 150000);
      expect(saved.tax, isNull);
      expect(saved.sale.totalAmount, 150000);
      expect(await env.isar.saleTaxRecords.count(), 0);
    });

    test('cash add-on sale: tax is on the receipt, never in the ledger',
        () async {
      await taxes.save(pst());
      final bike = await env.addBike(price: 150000, purchase: 100000);
      final saved = await cashSale(bike, 150000);

      expect(saved.sale.totalAmount, 150000);
      expect(saved.sale.receivedAmount, 150000);
      expect(saved.tax!.netPaisa, 15000000);
      expect(saved.tax!.taxPaisa, 2400000);
      expect(saved.tax!.grossPaisa, 17400000);
      expect(saved.tax!.upfrontPaisa, 17400000);
      final revenue = await env.isar.investments
          .filter()
          .saleIdEqualTo(saved.sale.id)
          .findAll();
      expect(revenue.single.amount, 150000);
      expect(revenue.single.type, InvestmentTypeEnum.bikeSale);
      expect(await env.isar.payments.count(), 0);
    });

    test('6 simultaneous taxed sales get 6 unique receipt numbers in order',
        () async {
      await taxes.save(pst());
      final bikes = [
        for (var i = 0; i < 6; i++)
          await env.addBike(engine: 'E$i', chassis: 'C$i', price: 100000),
      ];
      final results = await Future.wait([
        for (var i = 0; i < 6; i++)
          cashSale(bikes[i], 100000, cnic: '35201-000000$i-1'),
      ]);
      final numbers = results.map((r) => r.tax!.receiptNumber).toSet();
      expect(numbers, hasLength(6));
      final series = numbers.map((n) => n.split('-').first).toSet();
      expect(series, hasLength(1));
      expect(numbers.map((n) => int.parse(n.split('-').last)).toSet(),
          {1, 2, 3, 4, 5, 6});
      expect((await taxes.config()).nextNumber, 7);
    });

    test('a quote made before a rate change is refused and nothing is saved',
        () async {
      final config = pst();
      await taxes.save(config);
      final bike = await env.addBike(price: 100000);
      final oldQuote = SalesTaxService.quote(await taxes.config(),
          enteredPaisa: 10000000, used: false, installment: false);

      config.rules.single.value = 1700;
      await taxes.save(config);

      await expectLater(
          sales.commit(SaleRequest(
              bikeId: bike.id,
              customer: customer(),
              receivedAmount: 100000,
              confirmedTax: oldQuote)),
          throwsA(isA<TaxValidationException>()));
      expect(await env.isar.sales.count(), 0);
      expect(await env.isar.saleTaxRecords.count(), 0);
      expect(await env.isar.investments.count(), 0);
      expect((await env.isar.bikes.get(bike.id))!.status,
          BikeStatusEnum.available);
      expect((await taxes.config()).nextNumber, 1);
    });

    test('an installment quote is refused when the bike price changed',
        () async {
      await taxes.save(pst());
      final bike = await env.addBike(price: 100000);
      final quote = SalesTaxService.quote(await taxes.config(),
          enteredPaisa: 10000000, used: false, installment: true);
      bike.cashSalePrice = 105000;
      await env.isar.writeTxn(() => env.isar.bikes.put(bike));

      await expectLater(
          sales.commit(SaleRequest(
              bikeId: bike.id,
              customer: customer(),
              receivedAmount: 30000,
              installment: terms(100000),
              confirmedTax: quote)),
          throwsA(isA<TaxValidationException>()));
      expect(await env.isar.installmentContracts.count(), 0);
    });

    test(
        'installment with tax included: plan excludes tax, all tax upfront, '
        'later payments untouched', () async {
      await taxes.save(pst(mode: TaxPriceMode.included));
      final bike = await env.addBike(price: 116000, purchase: 80000);
      final quote = SalesTaxService.quote(await taxes.config(),
          enteredPaisa: 11600000, used: false, installment: true);
      expect(quote.netPaisa, 10000000);
      expect(quote.taxPaisa, 1600000);

      final saved = await sales.commit(SaleRequest(
          bikeId: bike.id,
          customer: customer(),
          receivedAmount: 30000,
          installment: terms(116000),
          confirmedTax: quote));
      final contract = (await env.isar.installmentContracts
          .get(saved.sale.installmentContractId!))!;
      expect(contract.cashPrice, 100000);
      expect(contract.totalAmount, 120000);
      expect(contract.downPayment, 30000);
      expect(contract.remainingBalance, 90000);
      expect(contract.monthlyEMI, 15000);
      expect(saved.tax!.netPaisa, 12000000);
      expect(saved.tax!.grossPaisa, 13600000);
      expect(saved.tax!.upfrontPaisa, 3000000 + 1600000);
      expect(saved.tax!.originalMonthlyPaisa, 1500000);

      await InstallmentRepository().recordPayment(
          contractId: contract.id, amount: 15000, method: PaymentMethod.cash);
      final after = (await env.isar.installmentContracts.get(contract.id))!;
      expect(after.totalPaid, 45000);
      expect(after.remainingBalance, 75000);
      final receipt = (await taxes.receiptForSale(saved.sale.id))!;
      expect(receipt.taxPaisa, 1600000);
      expect(receipt.upfrontPaisa, 4600000);
    });

    test('a down payment that covers the whole plan is refused', () async {
      await taxes.save(pst());
      final bike = await env.addBike(price: 100000);
      final quote = SalesTaxService.quote(await taxes.config(),
          enteredPaisa: 10000000, used: false, installment: true);
      await expectLater(
          sales.commit(SaleRequest(
              bikeId: bike.id,
              customer: customer(),
              receivedAmount: 120000,
              installment: terms(100000, down: 120000),
              confirmedTax: quote)),
          throwsA(isA<TaxValidationException>()));
      expect(await env.isar.sales.count(), 0);
    });

    test(
        'cancel then resell: the old receipt stays cancelled, the new one '
        'gets the next number, liability counts only the live sale', () async {
      await taxes.save(pst());
      final bike = await env.addBike(price: 100000);
      final first = await cashSale(bike, 100000);
      await env.isar.writeTxn(() => reverseSaleInTxn(env.isar, first.sale,
          cancellation: (operatorName: 'admin', reason: 'Customer returned')));
      expect((await env.isar.bikes.get(bike.id))!.status,
          BikeStatusEnum.available);
      expect(await taxes.receiptForSale(first.sale.id), isNull);

      final second = await cashSale(bike, 120000, cnic: '35201-9999999-1');
      expect(second.tax!.receiptNumber, isNot(first.tax!.receiptNumber));
      expect(second.tax!.receiptNumber, endsWith('-2'));
      // Isar may hand the freed sale id to the new sale; the lookup must
      // still return only the live receipt.
      expect((await taxes.receiptForSale(second.sale.id))!.receiptNumber,
          second.tax!.receiptNumber);

      final records = await env.isar.saleTaxRecords.where().findAll();
      expect(records, hasLength(2));
      final cancelled = records.singleWhere((r) => r.cancelledAt != null);
      expect(cancelled.cancelledBy, 'admin');
      expect(cancelled.cancellationReason, 'Customer returned');
      final liability = records.fold<int>(
          0, (sum, r) => sum + (r.cancelledAt == null ? r.taxPaisa : 0));
      expect(liability, 1920000);
    });

    test('a taxed sale cannot be wiped through customer delete-with-history',
        () async {
      await taxes.save(pst());
      final bike = await env.addBike(price: 100000);
      final saved = await cashSale(bike, 100000);

      await expectLater(
          CustomerRepository()
              .deleteCustomerWithHistory(saved.sale.customerId),
          throwsStateError);
      expect(await env.isar.sales.get(saved.sale.id), isNotNull);
      expect(await taxes.receiptForSale(saved.sale.id), isNotNull);
      expect((await env.isar.bikes.get(bike.id))!.status, BikeStatusEnum.sold);
    });

    test('a used-bike sale under a registered federal rule needs a verified '
        'value', () async {
      await taxes.save(taxConfig([rule('gst', 1800, federal: true)],
          strn: '1234567890123'));
      final bike = await env.addBike(
          price: 90000, condition: BikeConditionEnum.usedBike);
      final config = await taxes.config();
      expect(
          () => SalesTaxService.quote(config,
              enteredPaisa: 9000000, used: true, installment: false),
          throwsA(isA<TaxValidationException>()));
      const bases = {'gst': (paisa: 2000000, reference: 'Margin sheet 7')};
      final quote = SalesTaxService.quote(config,
          enteredPaisa: 9000000, used: true, installment: false, bases: bases);
      expect(quote.taxPaisa, 360000);
      final saved = await sales.commit(SaleRequest(
          bikeId: bike.id,
          customer: customer(),
          receivedAmount: 90000,
          confirmedTax: quote,
          taxBases: bases));
      expect(saved.tax!.strn, '1234567890123');
      expect(saved.tax!.lines.single.reference, 'Margin sheet 7');
      expect(saved.tax!.grossPaisa, 9360000);
    });

    group('restore', () {
      Future<String> zipOf(Map<String, dynamic> data) async {
        final archive = Archive();
        void add(String name, List<int> bytes) =>
            archive.addFile(ArchiveFile(name, bytes.length, bytes));
        add('manifest.json', utf8.encode(jsonEncode({'formatVersion': 2})));
        add('data.json', utf8.encode(jsonEncode(data)));
        final path = p.join(env.root.path, 'tax_backup.showroompulse');
        await File(path).writeAsBytes(ZipEncoder().encode(archive)!);
        return path;
      }

      Future<Map<String, dynamic>> exported(BackupService backup) async =>
          jsonDecode(jsonEncode(await backup.exportDataAsJson()))
              as Map<String, dynamic>;

      test('a restored backup starts a new receipt series', () async {
        await taxes.save(pst());
        final bike = await env.addBike(price: 100000);
        final before = await cashSale(bike, 100000);
        final backup = BackupService(env.isarService, env.fileService);
        final zip = await zipOf(await exported(backup));

        expect(await backup.importBackup(zip), isTrue);

        final isar = env.isarService.isar;
        final restoredTaxes = SalesTaxService(isar);
        final config = await restoredTaxes.config();
        final oldSeries = before.tax!.receiptNumber.split('-').first;
        expect(config.series, isNot(oldSeries));
        expect(config.nextNumber, 1);
        expect((await restoredTaxes.receiptForSale(before.sale.id))!
            .receiptNumber, before.tax!.receiptNumber);

        final other = await env.addBike(engine: 'E2', chassis: 'C2');
        final next = await SaleService(env.isarService, InvestmentService())
            .commit(SaleRequest(
                bikeId: other.id,
                customer: customer('35201-2222222-2'),
                receivedAmount: 150000,
                confirmedTax: SalesTaxService.quote(config,
                    enteredPaisa: 15000000, used: false, installment: false)));
        expect(next.tax!.receiptNumber, '${config.series}-1');
      });

      test('a backup with a tampered receipt is refused and live data kept',
          () async {
        await taxes.save(pst());
        final bike = await env.addBike(price: 100000);
        final saved = await cashSale(bike, 100000);
        final backup = BackupService(env.isarService, env.fileService);
        final data = await exported(backup);
        ((data['saleTaxRecords'] as List).single
            as Map<String, dynamic>)['grossPaisa'] = 1;

        expect(await backup.importBackup(await zipOf(data)), isFalse);

        final live = SalesTaxService(env.isarService.isar);
        expect((await live.receiptForSale(saved.sale.id))!.grossPaisa,
            11600000);
      });
    });
  });
}

// Authored by: Moazzam Samoo
