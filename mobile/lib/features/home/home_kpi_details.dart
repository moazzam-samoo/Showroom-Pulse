import 'package:flutter/material.dart';
import 'package:showroom_domain/showroom_domain.dart';

import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_bottom_sheet.dart';
import '../../data/fixtures/fixture_ledger_builder.dart';
import '../../data/models/home_kpi.dart';
import '../../data/models/investment_record.dart';

class HomeKpiDetails {
  HomeKpiDetails(this.kpi, WorkspaceDataset dataset)
      : rows = dataset.investmentMovements.where(_filter(kpi));

  final HomeKpi kpi;
  final Iterable<InvestmentMovement> rows;

  static bool Function(InvestmentMovement) _filter(HomeKpi kpi) =>
      switch (kpi) {
        HomeKpi.totalProfit => (row) => row.isRevenue,
        HomeKpi.totalExpenses => (row) => row.isSpending,
        HomeKpi.maintenanceSpend => (row) => row.isMaintenance,
        _ => throw ArgumentError.value(kpi),
      };

  int? amountFor(InvestmentMovement row) =>
      kpi == HomeKpi.totalProfit ? row.profitPaisa : row.amountPaisa;

  String get totalLabel {
    var sum = 0;
    for (final row in rows) {
      final amount = amountFor(row);
      if (amount == null) return 'Sync to load';
      sum += amount;
    }
    return SpFormatters.formatPkr(sum);
  }

  String get heading => switch (kpi) {
        HomeKpi.totalProfit => 'Profit details',
        HomeKpi.totalExpenses => 'Expense details',
        HomeKpi.maintenanceSpend => 'Maintenance details',
        _ => throw StateError('Expected a financial KPI'),
      };

  static String _rowLabel(InvestmentMovement row) => switch (row.kind) {
        LedgerKind.bikeSale => 'Cash sale',
        LedgerKind.installmentPayment => 'Installment payment',
        _ => switch (row.category) {
            InvestmentCategoryEnum.maintenance => 'Maintenance',
            InvestmentCategoryEnum.personalUse => 'Personal use',
            _ => 'Expense',
          },
      };

  Future<void> show(BuildContext context) async {
    final sorted = rows.where((row) => amountFor(row) != 0).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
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
              const Text('All time', style: SpTypography.labelSm),
              const SizedBox(height: SpTokens.space4),
              SpAmountText(totalLabel,
                  style: SpTypography.displayLg, textAlign: TextAlign.start),
              const SizedBox(height: SpTokens.space12),
              if (sorted.isEmpty)
                const Text('No transactions yet.')
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: sorted.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, index) {
                      final row = sorted[index];
                      final amount = amountFor(row);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(_rowLabel(row)),
                        subtitle: Text(SpFormatters.formatDate(row.date)),
                        trailing: Text(
                            amount == null
                                ? '—'
                                : SpFormatters.formatPkr(amount),
                            style: SpTypography.bodyStrong),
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
