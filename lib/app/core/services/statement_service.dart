import 'dart:io';
import '../../features/sales/domain/sales_tax_service.dart';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:showroom_pdf/showroom_pdf.dart';
import 'package:archive/archive.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/features/installments/presentation/controllers/installments_controller.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'pdf_output.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/constants/app_assets.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/data/models/app_settings.dart';

/// Statement PDF generation service
class StatementService {
  /// Generate a single customer statement PDF (saved via [PdfOutput])
  Future<String?> generateSingleStatement(ContractDisplayData data) async {
    try {
      final isar = Get.find<IsarService>().isar;
      final settings = await isar.appSettings.where().findFirst() ?? AppSettings();

      final pdf = pw.Document();
      await _addStatementPage(pdf, data, settings);

      final outputPath = await PdfOutput.outputDir();
      final sanitizedName = data.customer.fullName.replaceAll(RegExp(r'[^\w\s]'), '').replaceAll(' ', '_');
      final file = File(PdfOutput.uniquePath(outputPath, 'Statement_$sanitizedName'));

      await file.writeAsBytes(await pdf.save());
      return file.path;
    } catch (e) {
      debugPrint('Error generating statement: $e');
      return null;
    }
  }

  /// Generate a combined PDF with all contracts
  Future<String?> generateGlobalStatement(List<ContractDisplayData> allData) async {
    try {
      final isar = Get.find<IsarService>().isar;
      final settings = await isar.appSettings.where().findFirst() ?? AppSettings();

      final pdf = pw.Document();

      for (final data in allData) {
        await _addStatementPage(pdf, data, settings);
      }

      final outputPath = await PdfOutput.outputDir();
      final file = File(PdfOutput.uniquePath(outputPath, 'All_Statements'));

      await file.writeAsBytes(await pdf.save());
      return file.path;
    } catch (e) {
      debugPrint('Error generating global statement: $e');
      return null;
    }
  }

  /// Generate individual PDFs for each contract and bundle into a ZIP
  Future<String?> generateGlobalZip(List<ContractDisplayData> allData) async {
    try {
      final isar = Get.find<IsarService>().isar;
      final settings = await isar.appSettings.where().findFirst() ?? AppSettings();

      final archive = Archive();

      for (final data in allData) {
        final pdf = pw.Document();
        await _addStatementPage(pdf, data, settings);

        final sanitizedName = data.customer.fullName.replaceAll(RegExp(r'[^\w\s]'), '').replaceAll(' ', '_');
        final fileName = 'Statement_$sanitizedName.pdf';
        final pdfBytes = await pdf.save();

        archive.addFile(ArchiveFile(fileName, pdfBytes.length, pdfBytes));
      }

      final outputPath = await PdfOutput.outputDir();
      final zipFile = File(PdfOutput.uniquePath(outputPath, 'All_Statements', ext: '.zip'));

      final zipData = ZipEncoder().encode(archive);
      if (zipData != null) {
        await zipFile.writeAsBytes(zipData);
        return zipFile.path;
      }
      return null;
    } catch (e) {
      debugPrint('Error generating ZIP: $e');
      return null;
    }
  }

  Future<void> _addStatementPage(pw.Document pdf, ContractDisplayData data, AppSettings settings) async {
    final customer = data.customer;
    final bike = data.bike;
    final c = data.contract;
    final receipt = data.taxReceipt;
    StatementPdf().addTo(pdf, StatementPdfData(
      number: '#${c.id}',
      customer: (fullName: customer.fullName, cnicNumber: customer.cnicNumber,
        phoneNumber: customer.phoneNumber, address: customer.address),
      bike: (maker: bike.model, variant: bike.brand, modelYear: bike.modelYear,
        color: bike.color, engineNumber: bike.engineNumber, chassisNumber: bike.chassisNumber,
        used: bike.condition == BikeConditionEnum.usedBike, registrationNumber: bike.registrationNumber),
      contract: (totalAmount: c.totalAmount, downPayment: c.downPayment, monthlyEMI: c.monthlyEMI,
        months: c.months, totalPaid: c.totalPaid, remainingBalance: c.remainingBalance,
        status: c.status, contractDate: c.contractDate),
      payments: [for (final p in data.payments) (paymentDate: p.paymentDate, amount: p.amount,
        method: p.method.name, collectorName: p.collectorName, notes: p.notes, isDownPayment: p.isDownPayment)],
      taxLabel: receipt == null ? null : SalesTaxService.money(receipt.taxPaisa),
    ), showroomName: settings.showroomName, logo: await _loadLogo(settings));
  }

  Future<pw.MemoryImage?> _loadLogo(AppSettings settings) async {
    if (settings.showroomLogoPath != null) {
      final file = File(settings.showroomLogoPath!);
      if (file.existsSync()) {
        return pw.MemoryImage(file.readAsBytesSync());
      }
    }
    try {
      final data = await rootBundle.load(AppAssets.logo);
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (e) {
      debugPrint('Error loading app logo: $e');
      return null;
    }
  }

}
// Authored by: Moazzam Samoo
