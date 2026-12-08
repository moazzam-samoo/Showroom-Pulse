import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:showroom_domain/showroom_domain.dart';

import 'report_pdf_kit.dart';

class PdfExpenseRow {
  const PdfExpenseRow(this.category, this.amount, this.date, this.description);

  final String category;
  final double amount;
  final DateTime date;
  final String? description;
}

class PdfInvestmentRow {
  const PdfInvestmentRow({
    required this.type,
    required this.category,
    required this.amount,
    required this.profitAmount,
    required this.date,
    this.description,
  });

  final LedgerKind type;
  final InvestmentCategoryEnum category;
  final double amount;
  final double profitAmount;
  final DateTime date;
  final String? description;
}

class PdfReportHeader {
  const PdfReportHeader(this.showroomName, this.period, this.timestamp,
      {this.logo});

  final String showroomName;
  final String period;
  final String timestamp;
  final pw.MemoryImage? logo;
}

typedef PdfReportContent = void Function(pw.Document, PdfReportHeader);

/// Layouts used by the Windows Reports and Customer exports.
class DesktopReports {
  final _currencyFormat = NumberFormat.currency(
    locale: 'en_PK',
    symbol: 'Rs ',
    decimalDigits: 0,
  );
  final DateFormat _dateFormat = DateFormat('dd MMM yyyy');
  static const _primaryColor = PdfColor.fromInt(0xFF00BCD4); // Cyan
  static const _successColor = PdfColor.fromInt(0xFF10B981); // Green
  static const _warningColor = PdfColor.fromInt(0xFFF59E0B); // Orange
  static const _headerBg = PdfColor.fromInt(0xFF0A0E17); // Dark navy
  static const _rowAltBg = PdfColor.fromInt(0xFFF8FAFC); // Light alt row

  void _add(pw.Document pdf, PdfReportHeader header, String title,
      List<pw.Widget> body) {
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      maxPages: 300,
      margin: const pw.EdgeInsets.all(32),
      header: (_) => ReportPdfKit.header(
        title,
        header.period,
        header.showroomName,
        header.logo,
        header.timestamp,
      ),
      footer: ReportPdfKit.footer,
      build: (_) => body,
    ));
  }

  PdfReportContent profit({
    required double totalRevenue,
    required double totalExpenses,
    required double netProfit,
    required Map<String, Map<String, double>> profitByBrand,
    required Map<String, int> stockDistribution,
    List<MapEntry<String, double>>? yearlyBreakdown,
    List<PdfExpenseRow>? expenses,
  }) =>
      (pdf, header) => _add(pdf, header, 'Profit Report', [
            _buildKpiSummary(totalRevenue, totalExpenses, netProfit),
            pw.SizedBox(height: 12),
            if (yearlyBreakdown != null && yearlyBreakdown.isNotEmpty) ...[
              _buildYearlyBreakdownTable(yearlyBreakdown),
              pw.SizedBox(height: 12),
            ],
            _buildProfitTable(profitByBrand),
            pw.SizedBox(height: 12),
            _buildStockList(stockDistribution),
            if (expenses != null) ...[
              pw.SizedBox(height: 12),
              _buildExpenseCategoryBreakdown(expenses),
              pw.SizedBox(height: 12),
              _buildExpenseDetailsTable(expenses),
              pw.SizedBox(height: 16),
              _buildBottomLine(totalRevenue, totalExpenses, netProfit),
            ],
          ]);

  PdfReportContent revenue({
    required double totalRevenue,
    required double totalExpenses,
    required double netProfit,
    required List<PdfExpenseRow> expenses,
  }) =>
      (pdf, header) => _add(pdf, header, 'Revenue & Expense Statement', [
            _buildKpiSummary(totalRevenue, totalExpenses, netProfit,
                isRevenue: true),
            pw.SizedBox(height: 12),
            _buildExpenseCategoryBreakdown(expenses),
            pw.SizedBox(height: 12),
            _buildExpenseDetailsTable(expenses),
            pw.SizedBox(height: 16),
            _buildBottomLine(totalRevenue, totalExpenses, netProfit),
          ]);

  PdfReportContent customer(
    Map<String, dynamic> customerData,
    List<Map<String, dynamic>> transactions,
  ) =>
      (pdf, header) {
        double totalPurchased = 0;
        double totalPaid = 0;
        double totalRemaining = 0;
        for (final tx in transactions) {
          totalPurchased += tx['totalPrice'] ?? 0;
          totalPaid += tx['amountPaid'] ?? 0;
          totalRemaining += tx['amountRemaining'] ?? 0;
        }
        _add(pdf, header, 'CUSTOMER STATEMENT OF ACCOUNT', [
          _buildCustomerBlock(customerData),
          pw.SizedBox(height: 12),
          _buildKpiSummary(totalPurchased, totalPaid, totalRemaining,
              isRevenue: false), // Resusing KPI layout
          pw.SizedBox(height: 20),
          _buildCustomerTransactionsTable(transactions),
          pw.SizedBox(height: 30),
          pw.Center(
              child: pw.Text('*** End of Statement ***',
                  style: const pw.TextStyle(
                      fontSize: 10, color: PdfColors.grey600))),
        ]);
      };

  PdfReportContent investment(List<PdfInvestmentRow> investments) =>
      (pdf, header) {
        double capital = 0;
        double allocated = 0;
        double profits = 0;
        for (final inv in investments) {
          if (inv.type == LedgerKind.capitalInjection) {
            capital += inv.amount;
          } else if (inv.type == LedgerKind.bikePurchase ||
              inv.type == LedgerKind.withdrawal) {
            allocated += inv.amount;
          }
          profits += inv.profitAmount;
        }
        _add(pdf, header, 'CAPITAL & INVESTMENT REPORT', [
          // Summary KPI Cards
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300),
              borderRadius: pw.BorderRadius.circular(6),
              color: PdfColors.grey50,
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('Total Capital',
                        style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.grey600)),
                    pw.SizedBox(height: 4),
                    pw.Text(_currencyFormat.format(capital),
                        style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                            color: _primaryColor)),
                  ],
                ),
                pw.Container(height: 24, width: 1, color: PdfColors.grey300),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('Allocated Used',
                        style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.grey600)),
                    pw.SizedBox(height: 4),
                    pw.Text(_currencyFormat.format(allocated),
                        style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                            color: _warningColor)),
                  ],
                ),
                pw.Container(height: 24, width: 1, color: PdfColors.grey300),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('Total Profit',
                        style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.grey600)),
                    pw.SizedBox(height: 4),
                    pw.Text(_currencyFormat.format(profits),
                        style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                            color: _successColor)),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),

          _sectionTitle('Transaction History'),
          pw.SizedBox(height: 8),

          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            columnWidths: {
              0: const pw.FixedColumnWidth(30),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(2),
              3: const pw.FlexColumnWidth(3),
              4: const pw.FlexColumnWidth(2),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _headerBg),
                children: [
                  _tableHeader('#'),
                  _tableHeader('Date'),
                  _tableHeader('Type'),
                  _tableHeader('Description'),
                  _tableHeader('Amount'),
                ],
              ),
              ...investments.asMap().entries.map((e) {
                final idx = e.key;
                final inv = e.value;
                final isAlt = idx.isOdd;

                String typeLabel = 'Capital';
                PdfColor typeColor = _primaryColor;

                if (inv.type == LedgerKind.capitalInjection) {
                  if (inv.category == InvestmentCategoryEnum.personalCapital) {
                    typeLabel = 'Personal Investment';
                  } else if (inv.category == InvestmentCategoryEnum.loan) {
                    typeLabel = 'Loan Investment';
                  } else if (inv.category ==
                      InvestmentCategoryEnum.partnership) {
                    typeLabel = 'Partnership Investment';
                  } else {
                    typeLabel = 'Others Investment';
                  }
                } else if (inv.type == LedgerKind.withdrawal) {
                  typeColor = PdfColors.red700;
                  if (inv.category == InvestmentCategoryEnum.personalUse) {
                    typeLabel = 'Personal Use Withdraw';
                  } else if (inv.category ==
                      InvestmentCategoryEnum.maintenance) {
                    typeLabel = 'Maintenance Withdraw';
                  } else if (inv.category == InvestmentCategoryEnum.expense) {
                    typeLabel = 'Expenses Withdraw';
                  } else {
                    typeLabel = 'Withdrawal';
                  }
                } else if (inv.type == LedgerKind.bikePurchase) {
                  typeLabel = 'Bike Purchase';
                  typeColor = _warningColor;
                } else if (inv.type == LedgerKind.bikeSale) {
                  typeLabel = 'Cash Sale Revenue';
                  typeColor = PdfColors.blue700;
                } else if (inv.type == LedgerKind.installmentPayment) {
                  typeLabel = 'Installment Payment';
                  typeColor = PdfColors.teal700;
                }

                final displayDescription = ReportPdfKit.safeText(
                    (inv.description == null || inv.description!.trim().isEmpty)
                        ? '-'
                        : inv.description!);

                return pw.TableRow(
                  decoration:
                      isAlt ? const pw.BoxDecoration(color: _rowAltBg) : null,
                  children: [
                    _tableCell('${idx + 1}'),
                    _tableCell(DateFormat('dd MMM yyyy').format(inv.date)),
                    _tableCell(typeLabel, color: typeColor, bold: true),
                    _tableCell(displayDescription),
                    _tableCell(_currencyFormat.format(inv.amount), bold: true),
                  ],
                );
              }),
            ],
          ),
        ]);
      };

  static Future<Uint8List> build(
    PdfReportContent content, {
    required String showroomName,
    required String period,
    required String timestamp,
    Uint8List? logoBytes,
  }) {
    final pdf = pw.Document();
    content(
        pdf,
        PdfReportHeader(showroomName, period, timestamp,
            logo: logoBytes == null ? null : pw.MemoryImage(logoBytes)));
    return pdf.save();
  }

  pw.Widget _buildKpiSummary(double revenue, double expenses, double net,
      {bool isRevenue = false}) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
        children: [
          kpiBox(
              'Total Revenue', _currencyFormat.format(revenue), _primaryColor),
          kpiDivider(),
          kpiBox('Total Withdrawals', _currencyFormat.format(expenses),
              _warningColor),
          kpiDivider(),
          kpiBox(
            isRevenue ? 'Hands-On Amount' : 'Net Profit',
            _currencyFormat.format(net),
            _successColor,
          ),
        ],
      ),
    );
  }

  static pw.Widget kpiBox(String label, String value, PdfColor color) {
    return pw.Expanded(
      child: pw.Column(
        children: [
          pw.Text(label,
              style:
                  const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(
                fontSize: 16, fontWeight: pw.FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  static pw.Widget kpiDivider() {
    return pw.Container(width: 1, height: 36, color: PdfColors.grey300);
  }

  // ─── Profit By Brand Table (5 columns) ───────────────────

  pw.Widget _buildProfitTable(Map<String, Map<String, double>> data) {
    double totalAsset = 0, totalCash = 0, totalInstallment = 0, totalEarned = 0;
    for (final v in data.values) {
      totalAsset += v['assetValue'] ?? 0;
      totalCash += v['cash'] ?? 0;
      totalInstallment += v['installment'] ?? 0;
      totalEarned += v['total'] ??
          v['earned'] ??
          ((v['cash'] ?? 0) + (v['installment'] ?? 0));
    }

    final isMultiMonth = data.keys.any((k) => k.contains(' | '));
    final headers = isMultiMonth
        ? [
            'Maker',
            'Total Val.',
            'Base Profit',
            'Markup',
            'Total Profit',
            'Month',
          ]
        : ['Maker', 'Total Val.', 'Base Profit', 'Markup', 'Total Profit'];

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _sectionTitle('Profit By Maker'),
        pw.SizedBox(height: 8),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          columnWidths: isMultiMonth
              ? {
                  0: const pw.FlexColumnWidth(1.5), // Maker
                  1: const pw.FlexColumnWidth(1.2), // Total Val
                  2: const pw.FlexColumnWidth(1.2), // Base Profit
                  3: const pw.FlexColumnWidth(1.2), // Markup
                  4: const pw.FlexColumnWidth(1.2), // Earned
                  5: const pw.FlexColumnWidth(1.2), // Month
                }
              : {
                  0: const pw.FlexColumnWidth(2), // Maker
                  1: const pw.FlexColumnWidth(1.5), // Total Val
                  2: const pw.FlexColumnWidth(1.5), // Base Profit
                  3: const pw.FlexColumnWidth(1.5), // Markup
                  4: const pw.FlexColumnWidth(1.5), // Earned
                },
          children: [
            // Header
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: _headerBg),
              children: headers.map((h) => _tableHeader(h)).toList(),
            ),
            // Data rows
            ...data.entries.toList().asMap().entries.map((e) {
              final brand = e.value;
              final isAlt = e.key.isOdd;
              final installment = brand.value['installment'] ?? 0;

              final displayKey = brand.key.split(' | ');
              final month = displayKey.length > 1 ? displayKey[0] : '';
              final brandName =
                  displayKey.length > 1 ? displayKey[1] : displayKey[0];
              final rowTotal = brand.value['total'] ??
                  brand.value['earned'] ??
                  ((brand.value['cash'] ?? 0) + installment);

              return pw.TableRow(
                decoration:
                    isAlt ? const pw.BoxDecoration(color: _rowAltBg) : null,
                children: [
                  _tableCell(brandName, bold: true),
                  _tableCell(
                      _currencyFormat.format(brand.value['assetValue'] ?? 0)),
                  _tableCell(_currencyFormat.format(brand.value['cash'] ?? 0)),
                  _tableCell(installment == 0
                      ? 'N/A'
                      : _currencyFormat.format(installment)),
                  _tableCell(_currencyFormat.format(rowTotal),
                      color: _successColor, bold: true),
                  if (isMultiMonth) _tableCell(month),
                ],
              );
            }),
            // Total row
            pw.TableRow(
              decoration: const pw.BoxDecoration(
                color: PdfColors.grey200,
                border: pw.Border(
                    top: pw.BorderSide(color: PdfColors.grey500, width: 1.5)),
              ),
              children: [
                _tableCell('TOTAL', bold: true, padding: 8),
                _tableCell(_currencyFormat.format(totalAsset),
                    bold: true, padding: 8),
                _tableCell(_currencyFormat.format(totalCash),
                    bold: true, padding: 8),
                _tableCell(_currencyFormat.format(totalInstallment),
                    bold: true, padding: 8),
                _tableCell(_currencyFormat.format(totalEarned),
                    color: _successColor, bold: true, padding: 8),
                if (isMultiMonth) _tableCell('', padding: 8),
              ],
            ),
          ],
        ),
      ],
    );
  }

  // ─── Yearly Breakdown Table ──────────────────────────────

  pw.Widget _buildYearlyBreakdownTable(List<MapEntry<String, double>> data) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _sectionTitle('Monthly Revenue breakdown'),
        pw.SizedBox(height: 8),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          columnWidths: {
            0: const pw.FlexColumnWidth(3),
            1: const pw.FlexColumnWidth(2),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: _headerBg),
              children: [
                _tableHeader('Month'),
                _tableHeader('Revenue Earned'),
              ],
            ),
            ...data.asMap().entries.map((e) {
              final isAlt = e.key.isOdd;
              final entry = e.value;
              return pw.TableRow(
                decoration:
                    isAlt ? const pw.BoxDecoration(color: _rowAltBg) : null,
                children: [
                  _tableCell(entry.key),
                  _tableCell(_currencyFormat.format(entry.value),
                      color: _successColor, bold: true),
                ],
              );
            }),
          ],
        ),
      ],
    );
  }

  // ─── Stock Distribution ──────────────────────────────────

  pw.Widget _buildStockList(Map<String, int> data) {
    if (data.isEmpty) return pw.SizedBox();

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _sectionTitle('Stock Distribution (by Maker)'),
        pw.SizedBox(height: 8),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(6),
          ),
          child: pw.Wrap(
            spacing: 20,
            runSpacing: 8,
            children: data.entries
                .map((e) => pw.Row(
                      mainAxisSize: pw.MainAxisSize.min,
                      children: [
                        pw.Container(
                            width: 8,
                            height: 8,
                            decoration: pw.BoxDecoration(
                              color: _brandColor(e.key),
                              shape: pw.BoxShape.circle,
                            )),
                        pw.SizedBox(width: 6),
                        pw.Text('${ReportPdfKit.safeText(e.key)}: ',
                            style: pw.TextStyle(
                                fontSize: 11, fontWeight: pw.FontWeight.bold)),
                        pw.Text('${e.value} bikes',
                            style: const pw.TextStyle(fontSize: 11)),
                      ],
                    ))
                .toList(),
          ),
        ),
      ],
    );
  }

  // ─── Expense Category Breakdown ──────────────────────────

  pw.Widget _buildExpenseCategoryBreakdown(List<PdfExpenseRow> expenses) {
    if (expenses.isEmpty) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _sectionTitle('Expense Breakdown by Category'),
          pw.SizedBox(height: 8),
          pw.Text('No expenses recorded this period.',
              style:
                  const pw.TextStyle(fontSize: 11, color: PdfColors.grey500)),
        ],
      );
    }

    // Group by category
    final Map<String, double> categoryTotals = {};
    for (final e in expenses) {
      categoryTotals[e.category] = (categoryTotals[e.category] ?? 0) + e.amount;
    }
    final totalExp = categoryTotals.values.fold(0.0, (a, b) => a + b);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _sectionTitle('Expense Breakdown by Category'),
        pw.SizedBox(height: 8),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          columnWidths: {
            0: const pw.FlexColumnWidth(3),
            1: const pw.FlexColumnWidth(2),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: _headerBg),
              children: [
                _tableHeader('Category'),
                _tableHeader('Amount'),
              ],
            ),
            ...categoryTotals.entries.toList().asMap().entries.map((e) {
              final isAlt = e.key.isOdd;
              return pw.TableRow(
                decoration:
                    isAlt ? const pw.BoxDecoration(color: _rowAltBg) : null,
                children: [
                  _tableCell(e.value.key),
                  _tableCell(_currencyFormat.format(e.value.value),
                      color: _warningColor),
                ],
              );
            }),
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey100),
              children: [
                _tableCell('TOTAL EXPENSES', bold: true),
                _tableCell(_currencyFormat.format(totalExp),
                    bold: true, color: _warningColor),
              ],
            ),
          ],
        ),
      ],
    );
  }

  // ─── Expense Details Table ───────────────────────────────

  pw.Widget _buildExpenseDetailsTable(List<PdfExpenseRow> expenses) {
    if (expenses.isEmpty) return pw.SizedBox();

    final total = expenses.fold(0.0, (sum, e) => sum + e.amount);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _sectionTitle('Expense Details'),
        pw.SizedBox(height: 8),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          columnWidths: {
            0: const pw.FixedColumnWidth(30),
            1: const pw.FlexColumnWidth(2),
            2: const pw.FlexColumnWidth(2),
            3: const pw.FlexColumnWidth(2),
            4: const pw.FlexColumnWidth(2),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: _headerBg),
              children: [
                _tableHeader('#'),
                _tableHeader('Category'),
                _tableHeader('Amount'),
                _tableHeader('Date'),
                _tableHeader('Note'),
              ],
            ),
            ...expenses.asMap().entries.map((e) {
              final idx = e.key;
              final expense = e.value;
              final isAlt = idx.isOdd;
              return pw.TableRow(
                decoration:
                    isAlt ? const pw.BoxDecoration(color: _rowAltBg) : null,
                children: [
                  _tableCell('${idx + 1}'),
                  _tableCell(expense.category),
                  _tableCell(_currencyFormat.format(expense.amount),
                      color: _warningColor),
                  _tableCell(_dateFormat.format(expense.date)),
                  _tableCell(
                      (expense.description == null ||
                              expense.description!.trim().isEmpty)
                          ? '-'
                          : expense.description!,
                      color: PdfColors.grey500),
                ],
              );
            }),
            // Total row
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey100),
              children: [
                _tableCell(''),
                _tableCell(''),
                _tableCell(_currencyFormat.format(total),
                    bold: true, color: _warningColor),
                _tableCell(''),
                _tableCell(''),
              ],
            ),
          ],
        ),
      ],
    );
  }

  // ─── Bottom Line ─────────────────────────────────────────

  pw.Widget _buildBottomLine(double revenue, double expenses, double net) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400),
        borderRadius: pw.BorderRadius.circular(6),
        color: PdfColors.grey50,
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Bottom Line',
              style:
                  pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.Divider(thickness: 0.5, color: PdfColors.grey400),
          pw.SizedBox(height: 8),
          _bottomLineRow(
              'Revenue', _currencyFormat.format(revenue), _primaryColor),
          pw.SizedBox(height: 4),
          _bottomLineRow('Expenses', '- ${_currencyFormat.format(expenses)}',
              _warningColor),
          pw.SizedBox(height: 4),
          pw.Divider(thickness: 1, color: PdfColors.grey600),
          pw.SizedBox(height: 6),
          _bottomLineRow(
              'Hands-On Amount', _currencyFormat.format(net), _successColor,
              bold: true, fontSize: 16),
        ],
      ),
    );
  }

  pw.Widget _bottomLineRow(String label, String value, PdfColor color,
      {bool bold = false, double fontSize = 12}) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label,
            style: pw.TextStyle(
                fontSize: fontSize,
                fontWeight: bold ? pw.FontWeight.bold : null)),
        pw.Text(value,
            style: pw.TextStyle(
                fontSize: fontSize,
                fontWeight: pw.FontWeight.bold,
                color: color)),
      ],
    );
  }

  pw.Widget _sectionTitle(String text) {
    return pw.Text(ReportPdfKit.safeText(text),
        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold));
  }

  pw.Widget _tableHeader(String text, {double padding = 8}) {
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(vertical: padding, horizontal: 6),
      child: pw.Text(ReportPdfKit.safeText(text),
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          )),
    );
  }

  pw.Widget _tableCell(String text,
      {bool bold = false, PdfColor? color, double padding = 6}) {
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(vertical: padding, horizontal: 6),
      child: pw.Text(ReportPdfKit.safeText(text),
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: bold ? pw.FontWeight.bold : null,
            color: color,
          )),
    );
  }

  PdfColor _brandColor(String brand) {
    final colors = {
      'HONDA': const PdfColor.fromInt(0xFFef4444),
      'ROYAL ELITE': const PdfColor.fromInt(0xFF3b82f6),
      'UNITED': const PdfColor.fromInt(0xFF10b981),
      'SUPER POWER': const PdfColor.fromInt(0xFFf59e0b),
    };
    return colors[brand.toUpperCase()] ?? const PdfColor.fromInt(0xFF64748b);
  }

  pw.Widget _buildCustomerBlock(Map<String, dynamic> customer) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(15),
      decoration: pw.BoxDecoration(
        color: _rowAltBg,
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
              ReportPdfKit.safeText(customer['fullName'].toString().toUpperCase()),
              style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: _primaryColor)),
          pw.SizedBox(height: 8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                      ReportPdfKit.safeText('Contact: ${customer['phoneNumber']}'),
                      style: const pw.TextStyle(fontSize: 11)),
                  pw.Text(
                      ReportPdfKit.safeText('CNIC: ${customer['cnicNumber']}'),
                      style: const pw.TextStyle(fontSize: 11)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Address:',
                      style: const pw.TextStyle(
                          fontSize: 10, color: PdfColors.grey600)),
                  pw.Text(
                      ReportPdfKit.safeText(
                          (customer['address'] ?? '').toString()),
                      style: const pw.TextStyle(fontSize: 11)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildCustomerTransactionsTable(
      List<Map<String, dynamic>> transactions) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _sectionTitle('TRANSACTION HISTORY'),
        pw.SizedBox(height: 8),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          columnWidths: {
            0: const pw.FlexColumnWidth(1), // Date
            1: const pw.FlexColumnWidth(2), // Vehicle
            2: const pw.FlexColumnWidth(1), // Type
            3: const pw.FlexColumnWidth(1.5), // Total
            4: const pw.FlexColumnWidth(1.5), // Paid
            5: const pw.FlexColumnWidth(1.5), // Bal
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: _headerBg),
              children: [
                _tableHeader('Date'),
                _tableHeader('Vehicle'),
                _tableHeader('Type'),
                _tableHeader('Total'),
                _tableHeader('Paid'),
                _tableHeader('Balance'),
              ],
            ),
            ...transactions.asMap().entries.map((e) {
              final tx = e.value;
              final isAlt = e.key.isOdd;
              return pw.TableRow(
                decoration:
                    isAlt ? const pw.BoxDecoration(color: _rowAltBg) : null,
                children: [
                  _tableCell(tx['date']),
                  _tableCell(tx['vehicle']),
                  _tableCell(
                      tx['saleTax'] == null
                          ? tx['type']
                          : '${tx['type']}\nTax ${_currencyFormat.format(tx['saleTax'])}',
                      color:
                          tx['type'] == 'Cash' ? _successColor : _warningColor,
                      bold: true),
                  _tableCell(_currencyFormat.format(tx['totalPrice'])),
                  _tableCell(_currencyFormat.format(tx['amountPaid']),
                      color: _successColor),
                  _tableCell(_currencyFormat.format(tx['amountRemaining']),
                      color: tx['amountRemaining'] > 0
                          ? _warningColor
                          : PdfColors.grey600),
                ],
              );
            }),
          ],
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
