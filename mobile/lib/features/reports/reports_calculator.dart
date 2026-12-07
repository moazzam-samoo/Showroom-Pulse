import '../../data/fixtures/fixture_clock.dart';
import '../../data/fixtures/fixture_ledger_builder.dart';
import '../../data/models/expense_record.dart';
import '../../data/models/pdf_document_spec.dart';
import '../../data/models/sale_record.dart';
import '../../state/app_scenarios.dart';
import '../../core/utils/sp_formatters.dart';

class ReportChartBucket {
  const ReportChartBucket({
    required this.label,
    required this.periodLabel,
    required this.cashSalesCount,
    required this.salesPaisa,
    required this.grossProfitPaisa,
    required this.expensesPaisa,
    required this.netProfitPaisa,
    required this.isCurrent,
  });

  final String label;
  final String periodLabel;
  final int cashSalesCount;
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
    required this.cashSalesCount,
    required this.cashSalesPaisa,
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
  final int cashSalesCount;
  final int cashSalesPaisa;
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
    final now = FixtureClock.now;
    final today = FixtureClock.today;
    final weekStart = today.subtract(const Duration(days: 6));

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
    final filteredCashSales =
        filteredSales.where((s) => s.saleType == SaleType.cash).toList();
    final filteredExpenses = ds.expenses.where((e) => inRange(e.date)).toList();
    final filteredTax = ds.taxReceipts
        .where((r) => !r.isCancelled && inRange(r.date))
        .toList();

    final cashSalesPaisa = filteredCashSales.fold<int>(
      0,
      (sum, s) => sum + s.netAmountPaisa,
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
          '10 Dec',
        ),
      ReportRangeFilter.thisWeek => (
          SpFormatters.formatDateRange(weekStart, today),
          'This Week',
        ),
      ReportRangeFilter.thisMonth => (
          SpFormatters.formatDateRange(DateTime(now.year, now.month, 1), today),
          SpFormatters.formatMonthYear(now),
        ),
      ReportRangeFilter.allTime => (
          'All recorded history',
          'All Time',
        ),
    };

    final buckets = _buildBuckets(
      range: range,
      sales: filteredSales,
      expenses: filteredExpenses,
    );

    return ReportPeriodSummary(
      range: range,
      rangeLabel: labelForRange(range),
      periodSubtitle: periodSubtitle,
      chartTitleSuffix: chartSuffix,
      cashSalesCount: filteredCashSales.length,
      cashSalesPaisa: cashSalesPaisa,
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
    required List<SaleRecord> sales,
    required List<ExpenseRecord> expenses,
  }) {
    final specs = switch (range) {
      ReportRangeFilter.today => const [
          ('9–11', '09–11 AM', 0),
          ('11–1', '11–01 PM', 1),
          ('1–3', '01–03 PM', 2),
          ('Now', '03–04 PM', 3),
        ],
      ReportRangeFilter.thisWeek => const [
          ('D1–2', '04–05 Dec', 0),
          ('D3–4', '06–07 Dec', 1),
          ('D5–6', '08–09 Dec', 2),
          ('Now', '10 Dec', 3),
        ],
      ReportRangeFilter.thisMonth => const [
          ('W1', '01–07 Dec', 0),
          ('W2', '08 Dec', 1),
          ('W3', '09 Dec', 2),
          ('Now', '10 Dec', 3),
        ],
      ReportRangeFilter.allTime => const [
          ('Sep', 'Sep 2026', 0),
          ('Oct', 'Oct 2026', 1),
          ('Nov', 'Nov 2026', 2),
          ('Now', 'Dec 2026', 3),
        ],
    };

    int bucketIndex(DateTime dt) {
      switch (range) {
        case ReportRangeFilter.today:
          if (dt.hour < 11) return 0;
          if (dt.hour < 13) return 1;
          if (dt.hour < 15) return 2;
          return 3;
        case ReportRangeFilter.thisWeek:
          if (dt.day <= 5) return 0;
          if (dt.day <= 7) return 1;
          if (dt.day <= 9) return 2;
          return 3;
        case ReportRangeFilter.thisMonth:
          if (dt.day <= 7) return 0;
          if (dt.day == 8) return 1;
          if (dt.day == 9) return 2;
          return 3;
        case ReportRangeFilter.allTime:
          if (dt.month <= 9) return 0;
          if (dt.month == 10) return 1;
          if (dt.month == 11) return 2;
          return 3;
      }
    }

    final cashCounts = List<int>.filled(4, 0);
    final salesTotals = List<int>.filled(4, 0);
    final grossTotals = List<int>.filled(4, 0);
    final expTotals = List<int>.filled(4, 0);

    for (final s in sales) {
      final idx = bucketIndex(s.saleDate);
      if (s.saleType == SaleType.cash) {
        cashCounts[idx] += 1;
        salesTotals[idx] += s.netAmountPaisa;
      }
      grossTotals[idx] += s.profitPaisa;
    }
    for (final e in expenses) {
      final idx = bucketIndex(e.date);
      expTotals[idx] += e.amountPaisa;
    }

    return [
      for (final spec in specs)
        ReportChartBucket(
          label: spec.$1,
          periodLabel: spec.$2,
          cashSalesCount: cashCounts[spec.$3],
          salesPaisa: salesTotals[spec.$3],
          grossProfitPaisa: grossTotals[spec.$3],
          expensesPaisa: expTotals[spec.$3],
          netProfitPaisa: grossTotals[spec.$3] - expTotals[spec.$3],
          isCurrent: spec.$3 == 3,
        ),
    ];
  }

  static PdfDocumentSpec buildPdfSpec({
    required WorkspaceDataset ds,
    required ReportRangeFilter range,
    required ReportSectionKind section,
    required DateTime asOf,
  }) {
    final summary = compute(ds, range);
    final sectionTitle = switch (section) {
      ReportSectionKind.salesAndProfit => 'Sales & Profit Summary',
      ReportSectionKind.outstandingEmis => 'Outstanding EMIs Report',
      ReportSectionKind.stockValuation => 'Stock Valuation Report',
      ReportSectionKind.taxSummary => 'Sales Tax Summary',
    };

    return PdfDocumentSpec(
      kind: PdfDocumentKind.reports,
      title: sectionTitle,
      showroomName: ds.showroomName,
      branchName: ds.branchName,
      periodLabel: '${summary.rangeLabel} (${summary.periodSubtitle})',
      asOfLabel: 'As of ${SpFormatters.formatShortDateTime(asOf)}',
      pageCount: 2,
      suggestedFileName:
          'ShowroomPulse_${ds.branchName}_Report_${range.name}.pdf',
      summaryRows: [
        PdfLineItem(
          label: 'Total sales (${summary.cashSalesCount} bikes)',
          value: SpFormatters.formatPkr(summary.cashSalesPaisa),
        ),
        PdfLineItem(
          label: 'Net profit',
          value: SpFormatters.formatPkr(summary.netProfitPaisa),
        ),
        PdfLineItem(
          label: 'Outstanding EMIs (${summary.activeContractsCount} contracts)',
          value: SpFormatters.formatPkr(summary.outstandingEmisPaisa),
        ),
        PdfLineItem(
          label: 'Stock valuation (${summary.availableBikesCount} bikes)',
          value: SpFormatters.formatPkr(summary.stockValuationPaisa),
        ),
        PdfLineItem(
          label: 'Tax collected (period)',
          value: SpFormatters.formatPkr(summary.taxCollectedPaisa),
          sublabel:
              'Net tax liability: ${SpFormatters.formatPkr(summary.netTaxLiabilityPaisa)}',
        ),
      ],
      sections: [
        PdfSection(
          heading: 'Period Breakdown',
          items: [
            for (final b in summary.buckets)
              PdfLineItem(
                label: b.periodLabel,
                value: SpFormatters.formatPkr(b.salesPaisa),
                sublabel:
                    'Net profit: ${SpFormatters.formatPkr(b.netProfitPaisa)}',
              ),
          ],
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
