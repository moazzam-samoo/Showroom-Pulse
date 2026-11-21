
import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/utils/installment_calculator.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';

void main() {
  group('InstallmentCalculator', () {
    test('Calculates Percentage Markup Correctly (40%)', () {
      // Cash Price = 100,000
      // Markup = 40%
      // Total should be 140,000
      // Down Payment = 20,000
      // Loan Amount = 120,000
      // Months = 12
      // EMI = 10,000
      final result = InstallmentCalculator.calculate(
        originalPrice: 100000,
        cashPrice: 100000,
        markupType: MarkupType.percentage,
        markupValue: 40.0,
        downPayment: 20000,
        months: 12,
      );

      expect(result.totalMarkup, 40000);
      expect(result.grandTotal, 140000);
      expect(result.monthlyEMI, 10000);
    });

    test('Calculates Fixed Markup Correctly (Rs 15,000)', () {
      // Cash Price = 100,000
      // Markup = 15,000 (Fixed)
      // Total should be 115,000
      // Down Payment = 15,000
      // Loan Amount = 100,000
      // Months = 10
      // EMI = 10,000
      final result = InstallmentCalculator.calculate(
        originalPrice: 100000,
        cashPrice: 100000,
        markupType: MarkupType.fixed,
        markupValue: 15000,
        downPayment: 15000,
        months: 10,
      );

      expect(result.totalMarkup, 15000);
      expect(result.grandTotal, 115000);
      expect(result.monthlyEMI, 10000);
    });

    test('Handles Zero Down Payment', () {
      // Total 140,000
      // Down Payment 0
      // Loan 140,000
      // Months 10
      // EMI 14,000
      final result = InstallmentCalculator.calculate(
        originalPrice: 100000,
        cashPrice: 100000,
        markupType: MarkupType.percentage,
        markupValue: 40.0,
        downPayment: 0,
        months: 10,
      );

      expect(result.monthlyEMI, 14000);
    });

    test('EMI x months always covers the loan (no residual balance)', () {
      // loan 100,000 / 12 = 8,333.33 -> old code rounded to 8,300 (Rs 400 left over)
      final result = InstallmentCalculator.calculate(
        originalPrice: 100000,
        cashPrice: 100000,
        markupType: MarkupType.fixed,
        markupValue: 10000,
        downPayment: 10000,
        months: 12,
      );
      expect(result.monthlyEMI, 8400);
      expect(result.monthlyEMI * 12, greaterThanOrEqualTo(100000));
      expect(result.lastInstallment, 7600);
    });

    test('EMI rounding never makes the plan shorter than the months chosen', () {
      for (final loan in [1000.0, 5500.0, 99999.0, 250000.0]) {
        for (final months in [3, 6, 12, 24, 36]) {
          final r = InstallmentCalculator.calculate(
            originalPrice: loan,
            cashPrice: loan,
            markupType: MarkupType.fixed,
            markupValue: 0,
            downPayment: 0,
            months: months,
          );
          expect(r.monthlyEMI * (months - 1), lessThan(loan),
              reason: 'loan $loan over $months months');
          expect(r.lastInstallment, greaterThan(0));
          expect(r.monthlyEMI * (months - 1) + r.lastInstallment, closeTo(loan, 0.001));
        }
      }
    });

    test('down payment above the total gives a zero EMI', () {
      final r = InstallmentCalculator.calculate(
        originalPrice: 1000,
        cashPrice: 1000,
        markupType: MarkupType.fixed,
        markupValue: 0,
        downPayment: 5000,
        months: 5,
      );
      expect(r.monthlyEMI, 0);
      expect(r.lastInstallment, 0);
    });

    test('Throws Error on Zero Months', () {
      expect(
        () => InstallmentCalculator.calculate(
          originalPrice: 10000,
          cashPrice: 10000,
          markupType: MarkupType.percentage,
          markupValue: 10,
          downPayment: 0,
          months: 0,
        ),
        throwsArgumentError,
      );
    });
  });
}
