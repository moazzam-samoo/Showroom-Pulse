import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:showroom_domain/showroom_domain.dart';

import 'report_pdf_kit.dart';

typedef StatementCustomer = ({
  String fullName,
  String cnicNumber,
  String phoneNumber,
  String? address
});
typedef StatementBike = ({
  String maker,
  String variant,
  int modelYear,
  String color,
  String engineNumber,
  String chassisNumber,
  bool used,
  String? registrationNumber
});
typedef StatementContract = ({
  double totalAmount,
  double downPayment,
  double monthlyEMI,
  int months,
  double totalPaid,
  double remainingBalance,
  ContractStatusEnum status,
  DateTime contractDate
});
typedef StatementPayment = ({
  DateTime paymentDate,
  double amount,
  String method,
  String? collectorName,
  String? notes,
  bool isDownPayment
});

class StatementPdfData {
  const StatementPdfData(
      {required this.number,
      required this.customer,
      required this.bike,
      required this.contract,
      required this.payments,
      this.taxLabel});
  final String number;
  final StatementCustomer customer;
  final StatementBike bike;
  final StatementContract contract;
  final List<StatementPayment> payments;
  final String? taxLabel;
}

class StatementPdf {
  final _currencyFormat =
      NumberFormat.currency(locale: 'en_PK', symbol: 'Rs ', decimalDigits: 0);
  final _dateFormat = DateFormat('dd/MM/yyyy');

  Future<Uint8List> build(StatementPdfData data,
      {required String showroomName,
      Uint8List? logoBytes,
      String? asOf}) async {
    final pdf = pw.Document();
    addTo(pdf, data,
        showroomName: showroomName,
        logo: logoBytes == null ? null : pw.MemoryImage(logoBytes),
        asOf: asOf);
    return pdf.save();
  }

  void addTo(pw.Document pdf, StatementPdfData data,
      {required String showroomName, pw.MemoryImage? logo, String? asOf}) {
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      maxPages: 300,
      margin: const pw.EdgeInsets.all(40),
      header: (context) => _buildHeader(context, showroomName, logo),
      footer: (context) => _buildFooter(
          context, asOf ?? 'Generated: ${_dateFormat.format(DateTime.now())}'),
      build: (context) => [
        if (data.number.isNotEmpty)
          pw.Text(ReportPdfKit.safeText('Contract ${data.number}')),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: _buildCustomerSection(data.customer)),
          pw.SizedBox(width: 20),
          pw.Expanded(child: _buildBikeSection(data.bike)),
        ]),
        pw.SizedBox(height: 12),
        _buildContractSummary(data.contract),
        if (data.taxLabel case final tax?)
          pw.Text(ReportPdfKit.safeText('Tax collected at sale: $tax')),
        pw.SizedBox(height: 12),
        if (data.payments.isNotEmpty) ...[
          _buildWitnessSection(),
          pw.SizedBox(height: 12)
        ],
        _buildPaymentTable(data.payments),
      ],
    ));
  }

  pw.Widget _buildHeader(
      pw.Context context, String showroomName, pw.MemoryImage? logo) {
    return pw.Column(
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Row(
              children: [
                if (logo != null) ...[
                  pw.Container(
                    width: 50,
                    height: 50,
                    child: pw.Image(logo, fit: pw.BoxFit.contain),
                  ),
                  pw.SizedBox(width: 12),
                ],
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      ReportPdfKit.safeText(showroomName.isNotEmpty
                          ? showroomName
                          : 'Showroom Pulse'),
                      style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.cyan700),
                    ),
                    pw.Text(
                      'Installment Statement',
                      style: const pw.TextStyle(
                          fontSize: 10, color: PdfColors.grey600),
                    ),
                  ],
                ),
              ],
            ),
            pw.Text(
              'STATEMENT',
              style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey400),
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Divider(thickness: 1.5, color: PdfColors.cyan700),
        pw.SizedBox(height: 10),
      ],
    );
  }

  pw.Widget _buildFooter(pw.Context context, String timestamp) {
    return pw.Column(
      children: [
        pw.Divider(thickness: 0.5, color: PdfColors.grey400),
        pw.SizedBox(height: 4),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              ReportPdfKit.safeText(timestamp),
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _buildCustomerSection(StatementCustomer customer) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Customer Details',
              style:
                  pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          _pdfInfoRow('Name', customer.fullName),
          _pdfInfoRow('CNIC', customer.cnicNumber),
          _pdfInfoRow('Phone', customer.phoneNumber),
          if (customer.address != null)
            _pdfInfoRow('Address', customer.address!),
        ],
      ),
    );
  }

  pw.Widget _buildBikeSection(StatementBike bike) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Bike Details',
              style:
                  pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          _pdfInfoRow('Maker', bike.maker),
          _pdfInfoRow('Horse Power', bike.variant),
          _pdfInfoRow('Model', bike.modelYear.toString()),
          _pdfInfoRow('Color', bike.color),
          _pdfInfoRow('Engine #', bike.engineNumber),
          _pdfInfoRow('Chassis #', bike.chassisNumber),
          if (bike.used && bike.registrationNumber != null)
            _pdfInfoRow('Reg #', bike.registrationNumber!),
        ],
      ),
    );
  }

  pw.Widget _buildContractSummary(StatementContract contract) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Contract Summary',
              style:
                  pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              pw.Expanded(
                  child: _pdfInfoRow('Total Amount',
                      _currencyFormat.format(contract.totalAmount))),
              pw.Expanded(
                  child: _pdfInfoRow('Down Payment',
                      _currencyFormat.format(contract.downPayment))),
            ],
          ),
          pw.Row(
            children: [
              pw.Expanded(
                  child: _pdfInfoRow('Monthly EMI',
                      _currencyFormat.format(contract.monthlyEMI))),
              pw.Expanded(
                  child: _pdfInfoRow('Duration', '${contract.months} months')),
            ],
          ),
          pw.Row(
            children: [
              pw.Expanded(
                  child: _pdfInfoRow('Total Paid',
                      _currencyFormat.format(contract.totalPaid))),
              pw.Expanded(
                  child: _pdfInfoRow(
                      'Remaining',
                      contract.status == ContractStatusEnum.completed
                          ? 'Rs 0'
                          : _currencyFormat.format(contract.remainingBalance))),
            ],
          ),
          pw.Row(
            children: [
              pw.Expanded(child: _buildPdfStatusBadge(contract.status)),
              pw.Expanded(
                  child: _pdfInfoRow(
                      'Start Date', _dateFormat.format(contract.contractDate))),
            ],
          ),
        ],
      ),
    );
  }

  /// Colored box badge for contract status in PDF
  pw.Widget _buildPdfStatusBadge(ContractStatusEnum status) {
    PdfColor bgColor;
    String label;

    switch (status) {
      case ContractStatusEnum.active:
        bgColor = PdfColors.blue;
        label = 'ACTIVE';
        break;
      case ContractStatusEnum.partiallyPaid:
        bgColor = PdfColors.blueGrey;
        label = 'PARTIAL';
        break;
      case ContractStatusEnum.overdue:
        bgColor = PdfColors.orange;
        label = 'OVERDUE';
        break;
      case ContractStatusEnum.completed:
        bgColor = PdfColors.green;
        label = 'COMPLETED';
        break;
      case ContractStatusEnum.defaulted:
        bgColor = PdfColors.red;
        label = 'DEFAULTED';
        break;
    }

    return pw.Row(
      children: [
        pw.Text('Status: ',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: pw.BoxDecoration(
            color: bgColor,
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
          ),
          child: pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
        ),
      ],
    );
  }

  pw.Widget _buildWitnessSection() {
    // Fetch witnesses from repository would be ideal, but we work with what ContractDisplayData provides
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Witness Information',
              style:
                  pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Text(
            'Witnesses are on file at Showroom Pulse.',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPaymentTable(List<StatementPayment> payments) {
    final allPayments = payments.toList();
    allPayments.sort((a, b) => a.paymentDate.compareTo(b.paymentDate));

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Payment History',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        if (allPayments.isEmpty)
          pw.Text('No payments recorded yet.',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600))
        else
          pw.TableHelper.fromTextArray(
            headerStyle:
                pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 10),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellHeight: 22,
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            headers: ['#', 'Date', 'Amount', 'Method', 'Collector', 'Notes'],
            data: List.generate(allPayments.length, (i) {
              final p = allPayments[i];
              return [
                '${i + 1}',
                _dateFormat.format(p.paymentDate),
                _currencyFormat.format(p.amount),
                ReportPdfKit.safeText(p.method),
                ReportPdfKit.safeText(p.collectorName ?? '-'),
                ReportPdfKit.safeText(
                    p.isDownPayment ? 'Down Payment' : (p.notes ?? '-')),
              ];
            }),
          ),
      ],
    );
  }

  pw.Widget _pdfInfoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 80,
            child: pw.Text('${ReportPdfKit.safeText(label)}:',
                style:
                    pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          ),
          pw.Expanded(
              child: pw.Text(ReportPdfKit.safeText(value),
                  style: const pw.TextStyle(fontSize: 10))),
        ],
      ),
    );
  }
}
// Authored by: Moazzam Samoo
