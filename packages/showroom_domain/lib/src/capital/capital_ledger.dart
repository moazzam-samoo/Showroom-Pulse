import 'capital_pools.dart';

/// The PC's Investment row types (`InvestmentTypeEnum` names).
enum LedgerKind {
  capitalInjection,
  bikePurchase,
  withdrawal,
  bikeSale,
  installmentPayment,
  other;

  static LedgerKind parse(Object? name) =>
      values.firstWhere((k) => k.name == name, orElse: () => other);
}

/// One capital ledger row in paisa (the PC's `Investment`).
class LedgerEntry {
  const LedgerEntry({
    required this.kind,
    required this.category,
    required this.amountPaisa,
    this.returnPersonalPaisa = 0,
    this.returnPartnershipPaisa = 0,
    this.returnOtherPaisa = 0,
    this.returnLoanPaisa = 0,
  });

  final LedgerKind kind;
  final InvestmentCategoryEnum category;
  final int amountPaisa;
  final int returnPersonalPaisa;
  final int returnPartnershipPaisa;
  final int returnOtherPaisa;
  final int returnLoanPaisa;

  int returnFor(InvestmentCategoryEnum pool) => switch (pool) {
        InvestmentCategoryEnum.personalCapital => returnPersonalPaisa,
        InvestmentCategoryEnum.partnership => returnPartnershipPaisa,
        InvestmentCategoryEnum.other => returnOtherPaisa,
        InvestmentCategoryEnum.loan => returnLoanPaisa,
        _ => 0,
      };

  bool get _hasSplit =>
      returnPersonalPaisa != 0 || returnPartnershipPaisa != 0 || returnOtherPaisa != 0 || returnLoanPaisa != 0;
}

/// One capital pool's totals in paisa.
class PoolTotals {
  const PoolTotals({
    required this.injectedPaisa,
    required this.withdrawnPaisa,
    required this.allocatedPaisa,
    required this.returnedPaisa,
  });

  final int injectedPaisa;
  final int withdrawnPaisa;
  final int allocatedPaisa; // Σ bike.fundedBy<pool>
  final int returnedPaisa;

  int get availablePaisa => injectedPaisa - withdrawnPaisa - allocatedPaisa + returnedPaisa;
}

/// The capital pools as the PC computes them
/// (`InvestmentService.getCategoryFinancials`, all time).
abstract final class CapitalLedger {
  static Map<InvestmentCategoryEnum, PoolTotals> pools({
    required Iterable<LedgerEntry> entries,
    required Iterable<Map<InvestmentCategoryEnum, int>> bikeFunding,
  }) {
    return {
      for (final pool in CapitalPools.order)
        pool: () {
          var injected = 0, withdrawn = 0, returned = 0, allocated = 0;
          for (final e in entries) {
            if (e.kind == LedgerKind.capitalInjection && e.category == pool) {
              injected += e.amountPaisa;
            } else if (e.kind == LedgerKind.withdrawal) {
              final split = e.returnFor(pool);
              if (split > 0) {
                withdrawn += split;
              } else if (e.category == pool && !e._hasSplit) {
                withdrawn += e.amountPaisa; // an old withdrawal without a split
              }
            }
            if (e.kind == LedgerKind.bikeSale || e.kind == LedgerKind.installmentPayment) {
              returned += e.returnFor(pool);
            }
          }
          for (final funding in bikeFunding) {
            allocated += funding[pool] ?? 0;
          }
          return PoolTotals(
            injectedPaisa: injected,
            withdrawnPaisa: withdrawn,
            allocatedPaisa: allocated,
            returnedPaisa: returned,
          );
        }(),
    };
  }
}

/// The Reports profit of one sale (`ReportsRepository._saleProfit`):
/// a cash sale counts what was received (or its total when nothing was
/// recorded) less the purchase price; an installment sale counts only once
/// its contract is completed, as total paid less the purchase price.
/// Null: the sale does not count yet.
abstract final class SaleProfit {
  static int? profitPaisa({
    required bool cash,
    required int receivedPaisa,
    required int totalPaisa,
    required int purchasePaisa,
    bool contractCompleted = false,
    int contractPaidPaisa = 0,
  }) {
    if (cash) return (receivedPaisa > 0 ? receivedPaisa : totalPaisa) - purchasePaisa;
    if (!contractCompleted) return null;
    return contractPaidPaisa - purchasePaisa;
  }
}
// Authored by: Moazzam Samoo
