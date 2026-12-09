import 'package:flutter/material.dart';
import 'package:showroom_domain/showroom_domain.dart';

import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_bottom_sheet.dart';
import '../../data/fixtures/fixture_ledger_builder.dart';
import '../../data/models/expense_record.dart';
import '../../data/models/home_kpi.dart';
import '../../data/models/investment_record.dart';

class _DetailRow {
  const _DetailRow({
    required this.date,
    required this.title,
    required this.amountPaisa,
    this.note = '',
    this.isDeduction = false,
  });

  final DateTime date;
  final String title;
  final int? amountPaisa;
  final String note;
  final bool isDeduction;
}

class HomeKpiDetails {
  HomeKpiDetails(this.kpi, this.dataset)
      : rows = dataset.investmentMovements.where(_filter(kpi));

  final HomeKpi kpi;
  final WorkspaceDataset dataset;
  final Iterable<InvestmentMovement> rows;

  static bool Function(InvestmentMovement) _filter(HomeKpi kpi) =>
      switch (kpi) {
        HomeKpi.totalProfit => (row) => row.isRevenue,
        HomeKpi.totalExpenses => (row) => row.isSpending,
        HomeKpi.maintenanceSpend => (row) => row.isMaintenance,
        _ => throw ArgumentError.value(kpi),
      };

  static String _movementSpendingLabel(InvestmentMovement row) =>
      switch (row.category) {
        InvestmentCategoryEnum.maintenance => 'Maintenance',
        InvestmentCategoryEnum.personalUse => 'Personal use',
        _ => 'Expense',
      };

  List<_DetailRow> _buildExpenseRows() {
    final expenseUids = {for (final e in dataset.expenses) e.uid};
    final items = <_DetailRow>[
      for (final e in dataset.expenses)
        _DetailRow(
          date: e.date,
          title: e.category.isEmpty ? 'Expense' : e.category,
          note: e.description,
          amountPaisa: e.amountPaisa,
        ),
      for (final row in dataset.investmentMovements.where((r) => r.isSpending))
        if (row.expenseUid == null || !expenseUids.contains(row.expenseUid))
          _DetailRow(
            date: row.date,
            title: _movementSpendingLabel(row),
            note: row.description,
            amountPaisa: row.amountPaisa,
          ),
    ]..sort((a, b) => b.date.compareTo(a.date));
    return items;
  }

  List<_DetailRow> _buildDetailRows() {
    switch (kpi) {
      case HomeKpi.totalProfit:
        final items = <_DetailRow>[
          for (final row in rows)
            if (row.profitPaisa != 0)
              _DetailRow(
                date: row.date,
                title: row.kind == LedgerKind.bikeSale
                    ? 'Cash sale'
                    : 'Installment payment',
                amountPaisa: row.profitPaisa,
              ),
          for (final exp in dataset.expenses)
            if (exp.amountPaisa != 0)
              _DetailRow(
                date: exp.date,
                title: exp.category.isEmpty
                    ? 'Expense'
                    : 'Expense · ${exp.category}',
                note: exp.description,
                amountPaisa: -exp.amountPaisa,
                isDeduction: true,
              ),
        ]..sort((a, b) => b.date.compareTo(a.date));
        return items;
      case HomeKpi.totalExpenses:
        return _buildExpenseRows().where((r) => r.amountPaisa != 0).toList();
      case HomeKpi.maintenanceSpend:
        final items = [
          for (final row in rows)
            if (row.amountPaisa != 0)
              _DetailRow(
                date: row.date,
                title: 'Maintenance',
                note: row.description,
                amountPaisa: row.amountPaisa,
              ),
        ]..sort((a, b) => b.date.compareTo(a.date));
        return items;
      default:
        throw StateError('Expected a financial KPI');
    }
  }

  int? get _grossProfitPaisa {
    var sum = 0;
    for (final row in rows) {
      final p = row.profitPaisa;
      if (p == null) return null;
      sum += p;
    }
    return sum;
  }

  int get _expensesTableTotalPaisa =>
      dataset.expenses.fold<int>(0, (sum, e) => sum + e.amountPaisa);

  String get totalLabel {
    switch (kpi) {
      case HomeKpi.totalProfit:
        final gross = _grossProfitPaisa;
        if (gross == null) return 'Sync to load';
        return SpFormatters.formatPkr(gross - _expensesTableTotalPaisa);
      case HomeKpi.totalExpenses:
        final sum = _buildExpenseRows()
            .fold<int>(0, (total, r) => total + (r.amountPaisa ?? 0));
        return SpFormatters.formatPkr(sum);
      case HomeKpi.maintenanceSpend:
        final sum =
            rows.fold<int>(0, (total, r) => total + r.amountPaisa);
        return SpFormatters.formatPkr(sum);
      default:
        throw ArgumentError.value(kpi);
    }
  }

  String get heading => switch (kpi) {
        HomeKpi.totalProfit => 'Profit details',
        HomeKpi.totalExpenses => 'Expense details',
        HomeKpi.maintenanceSpend => 'Maintenance details',
        _ => throw StateError('Expected a financial KPI'),
      };

  String get _periodCaption {
    if (kpi == HomeKpi.totalProfit && _expensesTableTotalPaisa > 0) {
      final gross = _grossProfitPaisa;
      if (gross != null) {
        return 'All time · Gross ${SpFormatters.formatPkr(gross)} − expenses ${SpFormatters.formatPkr(_expensesTableTotalPaisa)}';
      }
    }
    return 'All time';
  }

  Future<void> show(BuildContext context) async {
    final sorted = _buildDetailRows();
    await _showRowsSheet(
      context,
      heading: heading,
      caption: _periodCaption,
      totalLabel: totalLabel,
      rows: sorted,
    );
  }

  static Future<void> showPeriodExpenses(
    BuildContext context, {
    required String periodLabel,
    required List<ExpenseRecord> expenses,
  }) async {
    final total = expenses.fold<int>(0, (s, e) => s + e.amountPaisa);
    final sorted = [...expenses]..sort((a, b) => b.date.compareTo(a.date));
    await _showRowsSheet(
      context,
      heading: 'Expenses',
      caption: periodLabel,
      totalLabel: SpFormatters.formatPkr(total),
      rows: [
        for (final e in sorted)
          _DetailRow(
            date: e.date,
            title: e.category.isEmpty ? 'Expense' : e.category,
            note: e.description,
            amountPaisa: e.amountPaisa,
          ),
      ],
    );
  }

  static Future<void> _showRowsSheet(
    BuildContext context, {
    required String heading,
    required String caption,
    required String totalLabel,
    required List<_DetailRow> rows,
  }) async {
    await SpBottomSheet.show<void>(
      context,
      builder: (sheet) => ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.8),
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text(heading, style: SpTypography.headlineMd)),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(sheet),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(caption, style: SpTypography.labelSm),
              const SizedBox(height: SpTokens.space4),
              SpAmountText(totalLabel,
                  style: SpTypography.displayLg, textAlign: TextAlign.start),
              const SizedBox(height: SpTokens.space12),
              if (rows.isEmpty)
                const Text('No transactions yet.')
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, index) {
                      final row = rows[index];
                      final amount = row.amountPaisa;
                      final amountText = amount == null
                          ? '—'
                          : amount < 0
                              ? '-${SpFormatters.formatPkr(-amount)}'
                              : SpFormatters.formatPkr(amount);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(row.title),
                        subtitle: row.note.isEmpty
                            ? Text(SpFormatters.formatDate(row.date))
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(row.note),
                                  Text(SpFormatters.formatDate(row.date)),
                                ],
                              ),
                        trailing: Text(
                          amountText,
                          style: SpTypography.bodyStrong.copyWith(
                            color: row.isDeduction ? SpColors.errorText : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
