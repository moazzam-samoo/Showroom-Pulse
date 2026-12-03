/// Ledger categories of the capital ledger. The first four are capital
/// pools; the rest label withdrawals. Stored by the app's database, so never
/// reorder or remove values.
enum InvestmentCategoryEnum {
  personalCapital,
  loan,
  partnership,
  other,
  maintenance,
  personalUse,
  expense,
}

/// An amount divided over the four capital pools.
typedef PoolSplit = ({
  double personal,
  double partnership,
  double other,
  double loan,
});

class CapitalPools {
  CapitalPools._();

  /// Spending priority of the pools.
  static const order = [
    InvestmentCategoryEnum.personalCapital,
    InvestmentCategoryEnum.partnership,
    InvestmentCategoryEnum.other,
    InvestmentCategoryEnum.loan,
  ];

  /// Splits [amount] over the pools in spending priority:
  /// Personal -> Partnership -> Other -> Loan. Pools with no cash are
  /// skipped; a pool never gives more than it holds.
  static PoolSplit split(
    double amount,
    Map<InvestmentCategoryEnum, double> available,
  ) {
    var left = amount;
    double take(InvestmentCategoryEnum c) {
      final have = (available[c] ?? 0) > 0 ? available[c]! : 0.0;
      final t = left < have ? left : have;
      left -= t;
      return t;
    }

    final personal = take(InvestmentCategoryEnum.personalCapital);
    final partnership = take(InvestmentCategoryEnum.partnership);
    final other = take(InvestmentCategoryEnum.other);
    final loan = take(InvestmentCategoryEnum.loan);
    return (
      personal: personal,
      partnership: partnership,
      other: other,
      loan: loan,
    );
  }
}
// Authored by: Moazzam Samoo
