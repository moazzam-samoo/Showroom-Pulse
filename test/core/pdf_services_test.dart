import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:isar/isar.dart';
import 'package:path/path.dart' as p;
import 'package:tahir_showroom/app/core/services/pdf_output.dart';
import 'package:tahir_showroom/app/core/services/report_pdf_service.dart';
import 'package:tahir_showroom/app/core/services/statement_service.dart';
import 'package:tahir_showroom/app/data/models/app_settings.dart';
import 'package:tahir_showroom/app/features/installments/presentation/controllers/installments_controller.dart';

import '../helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestEnv env;
  late Directory pdfRoot;

  setUp(() async {
    env = await TestEnv.create();
    pdfRoot = Directory(p.join(env.root.path, 'pdfs'));
    await env.isar.writeTxn(() => env.isar.appSettings.put(
        AppSettings()..pdfDownloadLocation = pdfRoot.path));
    Get.put(ReportPdfService());
  });
  tearDown(() => env.dispose());

  Future<void> expectPdf(String? path) async {
    expect(path, isNotNull);
    final f = File(path!);
    expect(f.existsSync(), isTrue, reason: path);
    final head = String.fromCharCodes((await f.readAsBytes()).take(5));
    expect(head, '%PDF-');
    expect(p.isWithin(pdfRoot.path, path), isTrue, reason: 'saved in the configured folder');
  }

  group('PdfOutput', () {
    test('uses the folder chosen in Settings', () async {
      final dir = await PdfOutput.outputDir();
      expect(dir, p.join(pdfRoot.path, 'Showroom Pulse PDFs'));
    });

    test('falls back to Documents when no folder is set', () async {
      await env.isar.writeTxn(() => env.isar.appSettings.clear());
      final dir = await PdfOutput.outputDir();
      expect(dir, p.join(env.fileService.documentsPath, 'Showroom Pulse PDFs'));
    });

    test('never overwrites an earlier file of the same name', () async {
      final dir = await PdfOutput.outputDir();
      final a = PdfOutput.uniquePath(dir, 'Profit_Report');
      await File(a).writeAsString('x');
      final b = PdfOutput.uniquePath(dir, 'Profit_Report');
      expect(b, isNot(a));
      expect(p.extension(b), '.pdf');
    });
  });

  group('ReportPdfService', () {
    test('profit report is a valid PDF', () async {
      final path = await Get.find<ReportPdfService>().generateProfitReport(
        dateRangeLabel: 'March 2026',
        totalRevenue: 500000,
        totalExpenses: 20000,
        netProfit: 30000,
        profitByBrand: {
          'HONDA CG125 MODEL 2025': {'cash': 50000, 'installment': 0, 'total': 50000, 'earned': 50000, 'assetValue': 150000},
        },
        stockDistribution: {'Honda CG125': 3},
      );
      await expectPdf(path);
    });

    test('two reports on the same day are both kept', () async {
      final svc = Get.find<ReportPdfService>();
      Future<String?> make() => svc.generateProfitReport(
            dateRangeLabel: 'x', totalRevenue: 0, totalExpenses: 0, netProfit: 0,
            profitByBrand: {}, stockDistribution: {});
      final a = await make();
      final b = await make();
      expect(a, isNot(b));
      expect(File(a!).existsSync() && File(b!).existsSync(), isTrue);
    });
  });

  group('StatementService', () {
    test('customer statement goes to the configured folder', () async {
      final bike = await env.addBike();
      final customer = await env.addCustomer();
      final contract = await env.addContract(bike: bike, customer: customer);
      final data = ContractDisplayData(
          contract: contract, customer: customer, bike: bike, payments: const []);

      final path = await StatementService().generateSingleStatement(data);

      await expectPdf(path);
    });
  });
}
