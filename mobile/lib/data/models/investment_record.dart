import 'package:showroom_domain/showroom_domain.dart';

class InvestmentMovement {
  const InvestmentMovement({
    required this.date,
    required this.kind,
    required this.category,
    required this.amountPaisa,
    this.profitPaisa,
    this.description = '',
    this.bikeUid,
    this.expenseUid,
  });

  final DateTime date;
  final LedgerKind kind;
  final InvestmentCategoryEnum category;
  final int amountPaisa;

  /// Missing in snapshots made before the phone kept the PC's profit amount.
  final int? profitPaisa;
  final String description;
  final String? bikeUid;
  final String? expenseUid;

  bool get isRevenue =>
      kind == LedgerKind.bikeSale || kind == LedgerKind.installmentPayment;

  bool get isSpending =>
      kind == LedgerKind.withdrawal &&
      (category == InvestmentCategoryEnum.maintenance ||
          category == InvestmentCategoryEnum.expense ||
          category == InvestmentCategoryEnum.personalUse);

  bool get isMaintenance =>
      kind == LedgerKind.withdrawal &&
      category == InvestmentCategoryEnum.maintenance;
}

class PoolSummary {
  const PoolSummary({
    required this.category,
    required this.label,
    required this.subtitle,
    required this.injectedPaisa,
    required this.withdrawnPaisa,
    required this.allocatedPaisa,
    required this.returnedPaisa,
  });

  final InvestmentCategoryEnum category;
  final String label;
  final String subtitle;
  final int injectedPaisa;
  final int withdrawnPaisa;
  final int allocatedPaisa;
  final int returnedPaisa;

  int get availablePaisa =>
      injectedPaisa - withdrawnPaisa - allocatedPaisa + returnedPaisa;
}
// Authored by: Moazzam Samoo
