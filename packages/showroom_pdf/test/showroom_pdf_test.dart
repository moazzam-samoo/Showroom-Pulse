import 'dart:convert';

import 'package:pdf/widgets.dart' as pw;
import 'package:showroom_domain/showroom_domain.dart';
import 'package:showroom_pdf/showroom_pdf.dart';
import 'package:test/test.dart';

Future<void> expectPdf(pw.Document document, List<String> text,
    {bool multiPage = false}) async {
  final source = latin1.decode(await document.save());
  expect(source, startsWith('%PDF'));
  final pages = RegExp(r'/Type\s*/Page\b').allMatches(source).length;
  expect(pages, greaterThanOrEqualTo(multiPage ? 2 : 1));
  final renderedText = RegExp(r'\[\(([^()]+)\)\]TJ')
      .allMatches(source)
      .map((match) => match[1])
      .join(' ');
  for (final value in text) {
    expect(renderedText, contains(value));
  }
}

void main() {
  final date = DateTime(2026, 12, 8);
  const header = PdfReportHeader('River Motors', 'Dec 2026', 'As of 08 Dec');
  pw.Document document() => pw.Document(compress: false);

  test('contract statement contains the number, balance and payment rows',
      () async {
    final pdf = document();
    StatementPdf().addTo(
        pdf,
        StatementPdfData(
          number: 'CTR-23456',
          customer: (
            fullName: 'Owner fixture',
            cnicNumber: 'XXXXX-XXXXXXX-1',
            phoneNumber: '0300-XXX-1234',
            address: null
          ),
          bike: (
            maker: 'Honda',
            variant: 'CD70',
            modelYear: 2026,
            color: 'Red',
            engineNumber: 'E1',
            chassisNumber: 'C1',
            used: false,
            registrationNumber: null
          ),
          contract: (
            totalAmount: 100000.0,
            downPayment: 10000.0,
            monthlyEMI: 15000.0,
            months: 6,
            totalPaid: 25000.0,
            remainingBalance: 75000.0,
            status: ContractStatusEnum.partiallyPaid,
            contractDate: date
          ),
          payments: [
            (
              paymentDate: date,
              amount: 10000.0,
              method: 'Cash',
              collectorName: null,
              notes: null,
              isDownPayment: true
            ),
          ],
        ),
        showroomName: header.showroomName,
        asOf: header.timestamp);
    await expectPdf(pdf, ['CTR-23456', '75,000', '10,000', 'As of 08 Dec']);
  });

  test('customer statement keeps the Windows transaction columns and totals',
      () async {
    final pdf = document();
    DesktopReports().customer({
      'fullName': 'Test buyer',
      'phoneNumber': '0300-XXX-1234',
      'cnicNumber': 'XXXXX-XXXXXXX-1',
    }, [
      {
        'date': '08/12/2026',
        'vehicle': 'Honda CD70',
        'type': 'Installment',
        'totalPrice': 118000.0,
        'amountPaid': 28000.0,
        'amountRemaining': 90000.0,
        'saleTax': 18000.0
      },
    ])(pdf, header);
    await expectPdf(
        pdf, ['TRANSACTION HISTORY', 'Honda CD70', '90,000', '18,000']);
  });

  test('investment history contains capital and the amount of each entry',
      () async {
    final pdf = document();
    DesktopReports().investment([
      PdfInvestmentRow(
          type: LedgerKind.capitalInjection,
          category: InvestmentCategoryEnum.personalCapital,
          amount: 85000,
          profitAmount: 0,
          date: date),
    ])(pdf, header);
    await expectPdf(pdf, ['Total Capital', 'Personal Investment', '85,000']);
  });

  test('profit report includes the maker table and expense details', () async {
    final pdf = document();
    DesktopReports().profit(
        totalRevenue: 55000,
        totalExpenses: 5000,
        netProfit: 50000,
        profitByBrand: {
          'HONDA CD70': {'cash': 55000, 'earned': 55000, 'assetValue': 200000},
        },
        stockDistribution: {
          'HONDA CD70': 2
        },
        expenses: [
          PdfExpenseRow('Delivery', 5000, date, 'Vehicle transport')
        ])(pdf, header);
    await expectPdf(
        pdf, ['Profit By Maker', 'HONDA CD70', 'Delivery', '50,000']);
  });

  for (final (title, label, value) in [
    ('Outstanding EMIs Report', 'Next due 08 Dec', 'Rs 75,000'),
    ('Stock Valuation Report', 'Honda CD70', 'Rs 90,000'),
    ('Sales Tax Summary', 'Closing liability', 'Rs 15,000'),
    ('Stock List', 'Honda CG125', 'Rs 180,000'),
  ]) {
    test('$title lays out multiple real pages', () async {
      final pdf = document();
      ReportPdfKit.addTo(
          pdf,
          PdfReportData(
            title: title,
            period: header.period,
            showroom: header.showroomName,
            asOf: header.timestamp,
            summary: [PdfReportRow(label, value)],
            sections: [
              PdfReportSection('Details', [
                for (var i = 1; i <= 120; i++) PdfReportRow('Row $i', value),
              ]),
            ],
          ));
      await expectPdf(pdf, [title, label, value, 'Row 120'], multiPage: true);
    });
  }
}
// Authored by: Moazzam Samoo
