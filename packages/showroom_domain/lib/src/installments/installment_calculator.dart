
import 'contract_enums.dart';

class InstallmentCalculationResult {
  final double originalPrice;
  final double cashPrice;
  final double totalMarkup;
  final double grandTotal;
  final double monthlyEMI;

  /// Amount of the final installment (may be smaller than [monthlyEMI]).
  final double lastInstallment;

  InstallmentCalculationResult({
    required this.originalPrice,
    required this.cashPrice,
    required this.totalMarkup,
    required this.grandTotal,
    required this.monthlyEMI,
    required this.lastInstallment,
  });

  @override
  String toString() => 'Price: $cashPrice, Markup: $totalMarkup, Total: $grandTotal, EMI: $monthlyEMI';
}

class InstallmentCalculator {
  /// Calculate installment plan details
  /// [cashPrice]: The base price of the bike
  /// [markupType]: Percentage or Fixed
  /// [markupValue]: The value (e.g. 40.0 for 40%, or 5000.0 for Rs 5k)
  /// [downPayment]: Amount paid upfront
  /// [months]: Duration in months
  static InstallmentCalculationResult calculate({
    required double originalPrice,
    required double cashPrice,
    required MarkupType markupType,
    required double markupValue,
    required double downPayment,
    required int months,
    bool roundMarkupToPaisa = false,
  }) {
    if (months <= 0) {
      throw ArgumentError('Months must be greater than 0');
    }

    double totalMarkup = 0;

    if (markupType == MarkupType.percentage) {
      // Formula: CashPrice + (CashPrice * %)
      totalMarkup = cashPrice * (markupValue / 100);
    } else {
      // Formula: CashPrice + FixedAmount
      totalMarkup = markupValue;
    }

    if (roundMarkupToPaisa && totalMarkup.isFinite) {
      totalMarkup = (totalMarkup * 100).round() / 100;
    }
    double grandTotal = cashPrice + totalMarkup;
    double loanAmount = grandTotal - downPayment;
    
    // Ensure loan amount isn't negative (edge case where down payment > total)
    if (loanAmount < 0) loanAmount = 0;

    // EMI is rounded UP to a round figure so that `months` installments
    // always cover the loan; the final installment absorbs the difference
    // (it is never larger than the EMI). Rounding down left a residual
    // balance after the last month and the contract never closed.
    double monthlyEMI = _roundUpEmi(loanAmount, months);
    double lastInstallment =
        lastInstallmentFor(loan: loanAmount, monthlyEMI: monthlyEMI, months: months);
    if (loanAmount <= 0) {
      monthlyEMI = 0;
      lastInstallment = 0;
    }

    return InstallmentCalculationResult(
      originalPrice: originalPrice,
      cashPrice: cashPrice,
      totalMarkup: totalMarkup,
      grandTotal: grandTotal,
      monthlyEMI: monthlyEMI,
      lastInstallment: lastInstallment,
    );
  }

  /// The final installment: the loan less the other months' EMIs (the whole
  /// loan for a one-month plan, 0 when nothing is owed).
  static double lastInstallmentFor(
      {required double loan, required double monthlyEMI, required int months}) {
    if (loan <= 0) return 0;
    return months <= 1 ? loan : loan - monthlyEMI * (months - 1);
  }

  /// Largest of the "nice" steps (100, 50, 10, 1) whose rounded-up EMI still
  /// leaves a positive final installment.
  static double _roundUpEmi(double loan, int months) {
    if (loan <= 0) return 0;
    final raw = loan / months;
    for (final step in const [100.0, 50.0, 10.0, 1.0]) {
      final emi = (raw / step).ceil() * step;
      if (emi * (months - 1) < loan) return emi;
    }
    return raw;
  }
}

// Authored by: Moazzam Samoo
