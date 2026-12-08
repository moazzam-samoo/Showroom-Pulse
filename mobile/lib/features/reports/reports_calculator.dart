import 'package:intl/intl.dart';
import 'package:showroom_domain/showroom_domain.dart';
import 'package:showroom_pdf/showroom_pdf.dart';

import '../../core/utils/sp_formatters.dart';
import '../../data/fixtures/fixture_ledger_builder.dart';
import '../../data/models/expense_record.dart';
import '../../data/models/pdf_document_spec.dart';
import '../../data/models/sale_record.dart';
import '../../state/app_scenarios.dart';

class ReportChartBucket {
  const ReportChartBucket({
    required this.label,
    required this.periodLabel,
    required this.salesCount,
    required this.salesPaisa,
    required this.grossProfitPaisa,
    required this.expensesPaisa,
    required this.netProfitPaisa,
    required this.isCurrent,
  });

  final String label;
  final String periodLabel;
  final int salesCount;
  final int salesPaisa;
  final int grossProfitPaisa;
  final int expensesPaisa;
  final int netProfitPaisa;
  final bool isCurrent;
}

class ReportPeriodSummary {
  const ReportPeriodSummary({
    required this.range,
    required this.rangeLabel,
    required this.periodSubtitle,
    required this.chartTitleSuffix,
    required this.salesCount,
    required this.salesPaisa,
    required this.grossProfitPaisa,
    required this.expensesPaisa,
    required this.netProfitPaisa,
    required this.taxCollectedPaisa,
    required this.outstandingEmisPaisa,
    required this.activeContractsCount,
    required this.stockValuationPaisa,
    required this.availableBikesCount,
    required this.askingStockPaisa,
    required this.netTaxLiabilityPaisa,
    required this.remittedTaxPaisa,
    required this.buckets,
    this.filteredExpenses = const [],
  });

  final ReportRangeFilter range;
  final String rangeLabel;
  final String periodSubtitle;
  final String chartTitleSuffix;
  final int salesCount;
  final int salesPaisa;
  final int grossProfitPaisa;
  final int expensesPaisa;
  final int netProfitPaisa;
  final int taxCollectedPaisa;
  final int outstandingEmisPaisa;
  final int activeContractsCount;
  final int stockValuationPaisa;
  final int availableBikesCount;
  final int askingStockPaisa;
  final int netTaxLiabilityPaisa;
  final int remittedTaxPaisa;
  final List<ReportChartBucket> buckets;
  final List<ExpenseRecord> filteredExpenses;
}

class _ChartPeriod {
  const _ChartPeriod(this.label, this.caption, this.start, this.end);

  final String label;
  final String caption;
  final DateTime start;
  final DateTime end;

  bool contains(DateTime date) => !date.isBefore(start) && date.isBefore(end);
}

abstract final class ReportsCalculator {
  static String labelForRange(ReportRangeFilter range) {
    switch (range) {
      case ReportRangeFilter.today:
        return 'Today';
      case ReportRangeFilter.thisWeek:
        return 'This Week';
      case ReportRangeFilter.thisMonth:
        return 'This Month';
      case ReportRangeFilter.allTime:
        return 'All Time';
    }
  }

  static ReportPeriodSummary compute(
    WorkspaceDataset ds,
    ReportRangeFilter range,
  ) {
    final now = ds.clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = _shiftDay(today, -6);
    final monthStart = DateTime(now.year, now.month);
    final monthEnd = DateTime(now.year, now.month + 1, 0);

    final bounds = _bounds(range, now);
    bool inRange(DateTime dt) => bounds?.contains(dt) ?? true;

    final filteredSales = ds.sales.where((s) => inRange(s.saleDate)).toList();
    final filteredExpenses = ds.expenses.where((e) => inRange(e.date)).toList();
    final filteredTax =
        ds.taxReceipts.where((r) => !r.isCancelled && inRange(r.date)).toList();

    final salesPaisa = filteredSales.fold<int>(
      0,
      (sum, s) => sum + s.receivedPaisa,
    );
    final grossProfitPaisa = filteredSales.fold<int>(
      0,
      (sum, s) => sum + s.profitPaisa,
    );
    final expensesPaisa = filteredExpenses.fold<int>(
      0,
      (sum, e) => sum + e.amountPaisa,
    );
    final netProfitPaisa = grossProfitPaisa - expensesPaisa;
    final taxCollectedPaisa = filteredTax.fold<int>(
      0,
      (sum, r) => sum + r.taxPaisa,
    );

    final (String periodSubtitle, String chartSuffix) = switch (range) {
      ReportRangeFilter.today => (
          SpFormatters.formatDate(today),
          SpFormatters.formatDate(today),
        ),
      ReportRangeFilter.thisWeek => (
          SpFormatters.formatDateRange(weekStart, today),
          'This Week',
        ),
      ReportRangeFilter.thisMonth => (
          SpFormatters.formatDateRange(monthStart, monthEnd),
          SpFormatters.formatMonthYear(now),
        ),
      ReportRangeFilter.allTime => (
          'All recorded history',
          'All Time',
        ),
    };

    final buckets = _buildBuckets(
      range: range,
      now: now,
      sales: filteredSales,
      expenses: filteredExpenses,
    );

    return ReportPeriodSummary(
      range: range,
      rangeLabel: labelForRange(range),
      periodSubtitle: periodSubtitle,
      chartTitleSuffix: chartSuffix,
      salesCount: filteredSales.length,
      salesPaisa: salesPaisa,
      grossProfitPaisa: grossProfitPaisa,
      expensesPaisa: expensesPaisa,
      netProfitPaisa: netProfitPaisa,
      taxCollectedPaisa: taxCollectedPaisa,
      outstandingEmisPaisa: ds.totalVerifiedRemainingPaisa,
      activeContractsCount: ds.activeContracts.length,
      stockValuationPaisa: ds.availableStockCostPaisa,
      availableBikesCount: ds.availableBikes.length,
      askingStockPaisa: ds.availableStockAskingPaisa,
      netTaxLiabilityPaisa: ds.netTaxLiabilityPaisa,
      remittedTaxPaisa: ds.totalRemittancesPaisa,
      buckets: buckets,
      filteredExpenses: [...filteredExpenses]
        ..sort((a, b) => b.date.compareTo(a.date)),
    );
  }

  static List<ReportChartBucket> _buildBuckets({
    required ReportRangeFilter range,
    required DateTime now,
    required List<SaleRecord> sales,
    required List<ExpenseRecord> expenses,
  }) {
    final periods = _chartPeriods(range, now);
    final salesCounts = List<int>.filled(periods.length, 0);
    final salesTotals = List<int>.filled(periods.length, 0);
    final grossTotals = List<int>.filled(periods.length, 0);
    final expTotals = List<int>.filled(periods.length, 0);

    for (final s in sales) {
      final idx = periods.indexWhere((p) => p.contains(s.saleDate));
      if (idx == -1) continue;
      salesCounts[idx] += 1;
      salesTotals[idx] += s.receivedPaisa;
      grossTotals[idx] += s.profitPaisa;
    }
    for (final e in expenses) {
      final idx = periods.indexWhere((p) => p.contains(e.date));
      if (idx != -1) expTotals[idx] += e.amountPaisa;
    }

    return [
      for (final (index, period) in periods.indexed)
        ReportChartBucket(
          label: period.label,
          periodLabel: period.caption,
          salesCount: salesCounts[index],
          salesPaisa: salesTotals[index],
          grossProfitPaisa: grossTotals[index],
          expensesPaisa: expTotals[index],
          netProfitPaisa: grossTotals[index] - expTotals[index],
          isCurrent: period.contains(now),
        ),
    ];
  }

  static DateTime _shiftDay(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  static _ChartPeriod? _bounds(ReportRangeFilter range, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = _shiftDay(today, 1);
    return switch (range) {
      ReportRangeFilter.today => _ChartPeriod('', '', today, tomorrow),
      ReportRangeFilter.thisWeek =>
        _ChartPeriod('', '', _shiftDay(today, -6), tomorrow),
      ReportRangeFilter.thisMonth => _ChartPeriod('', '',
          DateTime(now.year, now.month), DateTime(now.year, now.month + 1)),
      ReportRangeFilter.allTime => null,
    };
  }

  static _ChartPeriod _days(String label, DateTime start, DateTime end) {
    final last = _shiftDay(end, -1);
    final caption = start == last
        ? SpFormatters.formatDate(start)
        : SpFormatters.formatDateRange(start, last);
    return _ChartPeriod(label, caption, start, end);
  }

  static List<_ChartPeriod> _chartPeriods(
      ReportRangeFilter range, DateTime now) {
    DateTime day(int day) => DateTime(now.year, now.month, day);
    DateTime hour(int hour) => DateTime(now.year, now.month, now.day, hour);
    DateTime month(int offset) => DateTime(now.year, now.month + offset);
    String pad(int hour) => hour.toString().padLeft(2, '0');
    final start = day(now.day - 6);
    return switch (range) {
      ReportRangeFilter.today => [
          for (final (from, to) in [(0, 11), (11, 13), (13, 15), (15, 24)])
            _ChartPeriod('${pad(from)}–${pad(to)}',
                '${pad(from)}:00–${pad(to - 1)}:59', hour(from), hour(to)),
        ],
      ReportRangeFilter.thisWeek => [
          _days('D1–2', start, _shiftDay(start, 2)),
          _days('D3–4', _shiftDay(start, 2), _shiftDay(start, 4)),
          _days('D5–6', _shiftDay(start, 4), _shiftDay(start, 6)),
          _days('Today', _shiftDay(start, 6), _shiftDay(start, 7)),
        ],
      ReportRangeFilter.thisMonth => [
          _days('W1', day(1), day(8)),
          _days('W2', day(8), day(15)),
          _days('W3', day(15), day(22)),
          _days('W4', day(22), month(1)),
        ],
      ReportRangeFilter.allTime => [
          for (var offset = -3; offset <= 0; offset++)
            _ChartPeriod(
                SpFormatters.formatMonthYear(month(offset)).split(' ').first,
                SpFormatters.formatMonthYear(month(offset)),
                month(offset),
                month(offset + 1)),
        ],
    };
  }

  static List<(String, String)> summaryRowsFor(
    ReportPeriodSummary summary,
    ReportSectionKind section, {
    ReportChartBucket? salesBucket,
  }) {
    String pkr(int amountPaisa) => SpFormatters.formatPkr(amountPaisa);

    switch (section) {
      case ReportSectionKind.salesAndProfit:
        final bikes = salesBucket?.salesCount ?? summary.salesCount;
        final bikeLabel = bikes == 1 ? 'bike' : 'bikes';
        return [
          (
            'Total sales ($bikes $bikeLabel)',
            pkr(salesBucket?.salesPaisa ?? summary.salesPaisa)
          ),
          (
            'Gross profit',
            pkr(salesBucket?.grossProfitPaisa ?? summary.grossProfitPaisa)
          ),
          (
            'Expenses',
            pkr(salesBucket?.expensesPaisa ?? summary.expensesPaisa)
          ),
          (
            'Net profit',
            pkr(salesBucket?.netProfitPaisa ?? summary.netProfitPaisa)
          ),
        ];
      case ReportSectionKind.outstandingEmis:
        return [
          ('Active contracts', '${summary.activeContractsCount}'),
          ('Verified remaining balance', pkr(summary.outstandingEmisPaisa)),
        ];
      case ReportSectionKind.stockValuation:
        return [
          ('Bikes in stock', '${summary.availableBikesCount}'),
          ('Purchase cost', pkr(summary.stockValuationPaisa)),
          ('Cash asking total', pkr(summary.askingStockPaisa)),
        ];
      case ReportSectionKind.taxSummary:
        return [
          ('Collected (${summary.rangeLabel})', pkr(summary.taxCollectedPaisa)),
          ('Remitted to authority', pkr(summary.remittedTaxPaisa)),
          ('Net tax liability', pkr(summary.netTaxLiabilityPaisa)),
        ];
    }
  }

  static PdfDocumentSpec buildPdfSpec({
    required WorkspaceDataset ds,
    required ReportRangeFilter range,
    required ReportSectionKind section,
    required DateTime asOf,
    ReportChartBucket? salesBucket,
  }) {
    final summary = compute(ds, range);
    final activeBucket =
        section == ReportSectionKind.salesAndProfit ? salesBucket : null;
    final now = ds.clock.now();
    var bounds = _bounds(range, now);
    if (activeBucket != null) {
      for (final period in _chartPeriods(range, now)) {
        if (period.caption == activeBucket.periodLabel) bounds = period;
      }
    }
    final periodLabel = activeBucket == null
        ? '${summary.rangeLabel} (${summary.periodSubtitle})'
        : '${summary.rangeLabel} · ${activeBucket.periodLabel}';
    final (title, sections) = switch (section) {
      ReportSectionKind.salesAndProfit => (
          'Sales & Profit Summary',
          [
            PdfSection(
              heading: 'Period Breakdown',
              items: [
                for (final bucket
                    in activeBucket == null ? summary.buckets : [activeBucket])
                  PdfLineItem(
                    label: bucket.periodLabel,
                    value: SpFormatters.formatPkr(bucket.salesPaisa),
                    sublabel:
                        'Net profit: ${SpFormatters.formatPkr(bucket.netProfitPaisa)}',
                  ),
              ],
            ),
          ],
        ),
      ReportSectionKind.outstandingEmis => (
          'Outstanding EMIs Report',
          [
            PdfSection(
              heading: 'Active Contracts',
              items: [
                for (final contract in ds.activeContracts)
                  PdfLineItem(
                    label: contract.contractNumber,
                    value: SpFormatters.formatPkr(contract.remainingPaisa),
                    sublabel: [
                      if (ds.bikeByUid(contract.bikeUid) case final bike?)
                        bike.displayName,
                      if (contract.nextDueDate(now) case final due?)
                        'Next due ${SpFormatters.formatDate(due)}',
                    ].join(' · '),
                  ),
              ],
            ),
          ],
        ),
      ReportSectionKind.stockValuation => (
          'Stock Valuation Report',
          [
            PdfSection(
              heading: 'Available Bikes',
              items: [
                for (final bike in ds.availableBikes)
                  PdfLineItem(
                    label: '${bike.displayName} · ${bike.modelYear}',
                    value: SpFormatters.formatPkr(bike.purchasePricePaisa),
                    sublabel:
                        'Asking ${SpFormatters.formatPkr(bike.cashSalePricePaisa)}',
                  ),
              ],
            ),
          ],
        ),
      ReportSectionKind.taxSummary => (
          'Sales Tax Summary',
          const <PdfSection>[]
        ),
    };

    return PdfDocumentSpec(
      kind: PdfDocumentKind.reports,
      title: title,
      showroomName: ds.showroomName,
      branchName: ds.branchName,
      periodLabel: periodLabel,
      asOfLabel: 'As of ${SpFormatters.formatShortDateTime(asOf)}',
      pageCount: 1,
      suggestedFileName:
          'ShowroomPulse_${ds.branchName}_${section.name}_${range.name}.pdf',
      summaryRows: [
        for (final (label, value) in section == ReportSectionKind.taxSummary
            ? _taxPdfRows(ds, bounds)
            : summaryRowsFor(summary, section, salesBucket: activeBucket))
          PdfLineItem(label: label, value: value),
      ],
      sections: sections,
      reportContent: section == ReportSectionKind.salesAndProfit
          ? _profitPdfContent(ds, range, bounds, summary, activeBucket)
          : null,
    );
  }

  static List<(String, String)> _taxPdfRows(
      WorkspaceDataset ds, _ChartPeriod? bounds) {
    var opening = 0;
    var collected = 0;
    var cancelled = 0;
    var remitted = 0;
    bool isBefore(DateTime date) =>
        bounds != null && date.isBefore(bounds.start);
    bool includes(DateTime date) => bounds?.contains(date) ?? true;
    for (final receipt in ds.taxReceipts) {
      if (isBefore(receipt.date)) opening += receipt.taxPaisa;
      if (includes(receipt.date)) collected += receipt.taxPaisa;
      if (receipt.cancelledAt case final date?) {
        if (isBefore(date)) opening -= receipt.taxPaisa;
        if (includes(date)) cancelled += receipt.taxPaisa;
      }
    }
    for (final payment in ds.taxRemittances) {
      if (isBefore(payment.date)) opening -= payment.amountPaisa;
      if (includes(payment.date)) remitted += payment.amountPaisa;
    }
    return [
      ('Opening liability', SpFormatters.formatPkr(opening)),
      ('Collections', SpFormatters.formatPkr(collected)),
      ('Cancellations', SpFormatters.formatPkr(cancelled)),
      ('Net collected', SpFormatters.formatPkr(collected - cancelled)),
      ('Remittances', SpFormatters.formatPkr(remitted)),
      (
        'Closing liability',
        SpFormatters.formatPkr(opening + collected - cancelled - remitted)
      ),
    ];
  }

  static PdfReportContent _profitPdfContent(
    WorkspaceDataset ds,
    ReportRangeFilter range,
    _ChartPeriod? bounds,
    ReportPeriodSummary summary,
    ReportChartBucket? bucket,
  ) {
    bool includes(DateTime date) => bounds?.contains(date) ?? true;
    final byModel = <String, Map<String, double>>{};
    final month = DateFormat('MMM yyyy');
    for (final sale in ds.sales.where((sale) => includes(sale.saleDate))) {
      final bike = ds.bikeByUid(sale.bikeUid);
      if (bike == null) continue;
      final contract = ds.contractByUid(sale.contractUid ?? '');
      final installment = sale.saleType == SaleType.installment;
      if (installment && contract?.status != ContractStatusEnum.completed) {
        continue;
      }
      final paid = installment
          ? contract!.totalPaidPaisa
          : (sale.receivedPaisa > 0 ? sale.receivedPaisa : sale.netAmountPaisa);
      final basePrice = (contract?.cashPricePaisa ?? paid) - sale.discountPaisa;
      final markup = installment && paid > basePrice ? paid - basePrice : 0;
      final name =
          '${bike.displayName.trim().toUpperCase()} MODEL ${bike.modelYear}';
      final key = range == ReportRangeFilter.allTime
          ? '${month.format(sale.saleDate)} | $name'
          : name;
      final row = byModel.putIfAbsent(
          key,
          () => {
                'assetValue': 0,
                'cash': 0,
                'installment': 0,
                'earned': 0,
                'total': 0,
              });
      row['assetValue'] = row['assetValue']! + paid / 100;
      row['cash'] = row['cash']! + (sale.profitPaisa - markup) / 100;
      row['installment'] = row['installment']! + markup / 100;
      row['earned'] = row['earned']! + sale.profitPaisa / 100;
      row['total'] = row['total']! + sale.profitPaisa / 100;
    }
    final stock = <String, int>{};
    for (final bike in ds.availableBikes) {
      stock.update(bike.displayName, (count) => count + 1, ifAbsent: () => 1);
    }
    return DesktopReports().profit(
      totalRevenue:
          (bucket?.grossProfitPaisa ?? summary.grossProfitPaisa) / 100,
      totalExpenses: (bucket?.expensesPaisa ?? summary.expensesPaisa) / 100,
      netProfit: (bucket?.netProfitPaisa ?? summary.netProfitPaisa) / 100,
      profitByBrand: byModel,
      stockDistribution: stock,
      expenses: [
        for (final expense in ds.expenses.where((e) => includes(e.date)))
          PdfExpenseRow(expense.category, expense.amountPaisa / 100,
              expense.date, expense.description),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
