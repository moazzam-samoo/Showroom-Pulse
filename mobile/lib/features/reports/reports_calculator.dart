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

    bool inRange(DateTime dt) {
      final d = DateTime(dt.year, dt.month, dt.day);
      switch (range) {
        case ReportRangeFilter.today:
          return d == today;
        case ReportRangeFilter.thisWeek:
          return !d.isBefore(weekStart) && !d.isAfter(today);
        case ReportRangeFilter.thisMonth:
          return dt.year == now.year && dt.month == now.month;
        case ReportRangeFilter.allTime:
          return true;
      }
    }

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
                    sublabel: ds.bikeByUid(contract.bikeUid)?.displayName,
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
        for (final (label, value)
            in summaryRowsFor(summary, section, salesBucket: activeBucket))
          PdfLineItem(label: label, value: value),
      ],
      sections: sections,
    );
  }
}
// Authored by: Moazzam Samoo
