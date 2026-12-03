import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;
import 'package:tahir_showroom/app/core/services/report_pdf_service.dart';
import 'package:tahir_showroom/app/core/services/statement_service.dart';
import 'package:tahir_showroom/app/data/models/app_settings.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/supplier.dart';
import 'package:tahir_showroom/app/features/customers/data/repositories/customer_repository.dart';
import 'package:tahir_showroom/app/features/installments/presentation/controllers/installments_controller.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_service.dart';
import 'package:tahir_showroom/app/features/sales/presentation/controllers/sales_controller.dart';

import '../helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestEnv env;
  late ReportPdfService pdf;

  setUp(() async {
    env = await TestEnv.create();
    await env.isar.writeTxn(() => env.isar.appSettings.put(AppSettings()
      ..pdfDownloadLocation = p.join(env.root.path, 'pdfs')
      ..showroomName = 'Tahir Motors'));
    pdf = Get.put(ReportPdfService());
  });
  tearDown(() => env.dispose());

  Future<void> expectPdf(String? path) async {
    expect(path, isNotNull);
    final bytes = await File(path!).readAsBytes();
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  }

  /// A cash sale and an installment sale, as the app stores them.
  Future<void> seedSales() async {
    final b1 = await env.addBike(engine: 'E1', chassis: 'C1');
    final c1 = await env.addCustomer(name: 'Cash Buyer', cnic: '35201-1111111-1');
    await env.isar.writeTxn(() async {
      await env.isar.sales.put(Sale()
        ..saleType = SaleType.cash
        ..bikeId = b1.id
        ..customerId = c1.id
        ..totalAmount = 150000
        ..receivedAmount = 150000);
    });
    final b2 = await env.addBike(engine: 'E2', chassis: 'C2');
    final c2 = await env.addCustomer(name: 'Kist Buyer', cnic: '35201-2222222-2');
    await env.addContract(bike: b2, customer: c2);
  }

  test('sale invoice (cash and installment) from real sale data', () async {
    await seedSales();
    final sales = await SalesService().getAllSales();
    expect(sales, hasLength(2));
    for (final s in sales) {
      await expectPdf(await pdf.generateSaleInvoice(saleData: SalesController.invoiceDataFor(s)));
    }
  });

  test('sales report', () async {
    await expectPdf(await pdf.generateSalesReport(
      dateRange: 'March 2026',
      cashSales: [
        {'customerName': 'A', 'bikeModel': 'Honda CG125', 'saleDate': '05/03/2026', 'sellingPrice': 150000.0, 'amountPaid': 150000.0},
      ],
      installmentSales: [
        {'customerName': 'B', 'bikeModel': 'Suzuki GS150', 'saleDate': '06/03/2026', 'sellingPrice': 210000.0,
          'amountPaid': 30000.0, 'amountRemaining': 180000.0, 'monthlyPayment': 15000.0, 'duration': 12},
      ],
    ));
  });

  test('revenue statement with expenses', () async {
    await expectPdf(await pdf.generateRevenueStatement(
      dateRangeLabel: 'March 2026',
      totalRevenue: 100000,
      totalExpenses: 20000,
      netProfit: 80000,
      expenses: [Expense()..category = 'Rent'..amount = 20000..date = DateTime(2026, 3, 1)],
    ));
  });

  test('customer statement and profile', () async {
    await seedSales();
    final customers = await CustomerRepository().getAllCustomersWithTransactions();
    for (final c in customers) {
      await expectPdf(await pdf.generateCustomerStatement(
        customerData: CustomerRepository.statementHeader(c),
        transactions: CustomerRepository.statementRows(c),
      ));
    }
    await expectPdf(await pdf.generateCustomerProfilePdf(customers: customers));
  });

  test('supplier reports', () async {
    final supplier = Supplier()..name = 'Dealer'..cnic = '1'..phone = '2';
    await env.isar.writeTxn(() => env.isar.suppliers.put(supplier));
    await expectPdf(await pdf.generateAllSuppliersReport(supplierData: [
      {'name': 'Dealer', 'phone': '2', 'cnic': '1', 'batchCount': 1, 'totalAmount': 200000.0},
    ]));
    final bike = await env.addBike();
    await expectPdf(await pdf.generateSupplierDetailReport(supplier: supplier, batches: [
      {'date': DateTime(2026, 2, 1), 'bikes': [bike], 'totalAmount': 100000.0},
    ]));
  });

  test('investment report', () async {
    await expectPdf(await pdf.generateInvestmentReport(investments: [
      Investment()
        ..amount = 500000
        ..date = DateTime(2026)
        ..type = InvestmentTypeEnum.capitalInjection,
      Investment()
        ..amount = 150000
        ..date = DateTime(2026, 2)
        ..type = InvestmentTypeEnum.bikeSale
        ..profitAmount = 50000,
    ]));
  });

  test('all statements: combined PDF and a ZIP with one PDF per contract', () async {
    await seedSales();
    final bike = await env.addBike(engine: 'E3', chassis: 'C3');
    final cust = await env.addCustomer(name: 'Second', cnic: '35201-3333333-3');
    await env.addContract(bike: bike, customer: cust);
    final contracts = await env.isar.installmentContracts.where().findAll();
    final data = <ContractDisplayData>[];
    for (final c in contracts) {
      data.add(ContractDisplayData(
        contract: c,
        customer: (await env.isar.customers.get(c.customerId))!,
        bike: (await env.isar.bikes.get(c.bikeId))!,
        payments: const [],
      ));
    }

    final service = StatementService();
    await expectPdf(await service.generateGlobalStatement(data));
    final zipPath = await service.generateGlobalZip(data);
    final archive = ZipDecoder().decodeBytes(await File(zipPath!).readAsBytes());
    expect(archive.files.where((f) => f.name.endsWith('.pdf')), hasLength(2));
  });
}
