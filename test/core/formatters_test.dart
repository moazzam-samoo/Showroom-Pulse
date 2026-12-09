import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/utils/cnic_input_formatter.dart';
import 'package:tahir_showroom/app/core/utils/financial_calculator.dart';
import 'package:tahir_showroom/app/core/utils/formatters.dart';
import 'package:tahir_showroom/app/core/utils/phone_number_input_formatter.dart';
import 'package:tahir_showroom/app/core/utils/thousands_separator_input_formatter.dart';

TextEditingValue type(TextInputFormatter f, String text, {String old = ''}) => f.formatEditUpdate(
      TextEditingValue(text: old, selection: TextSelection.collapsed(offset: old.length)),
      TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length)),
    );

void main() {
  group('Formatters currency', () {
    test('formatCurrency rounds and groups', () {
      expect(Formatters.formatCurrency(250000), 'Rs 250,000');
      expect(Formatters.formatCurrency(1499.6), 'Rs 1,500');
    });
    test('formatCurrencyWithDecimal keeps 2 decimals', () {
      expect(Formatters.formatCurrencyWithDecimal(250000.5), 'Rs 250,000.50');
    });
    test('formatCompactCurrency uses K and M', () {
      expect(Formatters.formatCompactCurrency(1250000), 'Rs 1.25M');
      expect(Formatters.formatCompactCurrency(15500), 'Rs 15.5K');
      expect(Formatters.formatCompactCurrency(950), 'Rs 950');
    });
  });

  group('Formatters CNIC / phone', () {
    test('formatCNIC adds dashes to 13 digits only', () {
      expect(Formatters.formatCNIC('3520112345678'), '35201-1234567-8');
      expect(Formatters.formatCNIC('35201-1234567-8'), '35201-1234567-8');
      expect(Formatters.formatCNIC('123'), '123');
    });
    test('isValidCNIC needs exactly 13 digits', () {
      expect(Formatters.isValidCNIC('35201-1234567-8'), isTrue);
      expect(Formatters.isValidCNIC('35201-1234567'), isFalse);
      expect(Formatters.isValidCNIC('3520A-1234567-8'), isFalse);
    });
    test('formatPhone uses +92', () {
      expect(Formatters.formatPhone('03001234567'), '+92 3001234567');
      expect(Formatters.formatPhone('3001234567'), '+92 3001234567');
      expect(Formatters.formatPhone('+923001234567'), '+923001234567');
    });
  });

  group('Formatters dates and numbers', () {
    final d = DateTime(2026, 3, 5, 14, 7);
    test('date formats', () {
      expect(Formatters.formatDate(d), '05/03/2026');
      expect(Formatters.formatDateLong(d), 'March 05, 2026');
      expect(Formatters.formatDateMedium(d), '05 Mar 2026');
      expect(Formatters.formatDateTime(d), '05/03/2026 14:07');
      expect(Formatters.formatTime(d), '14:07');
    });
    test('relative dates', () {
      final now = DateTime.now();
      expect(Formatters.formatRelativeDate(now), 'Just now');
      expect(Formatters.formatRelativeDate(now.subtract(const Duration(minutes: 5))), '5 min ago');
      expect(Formatters.formatRelativeDate(now.subtract(const Duration(days: 1, hours: 1))), 'Yesterday');
      expect(Formatters.formatRelativeDate(now.subtract(const Duration(days: 3))), '3 days ago');
    });
    test('percentages and numbers', () {
      expect(Formatters.formatPercentage(0.75), '75%');
      expect(Formatters.formatPercentageWithDecimal(0.756), '75.6%');
      expect(Formatters.formatNumber(1234567), '1,234,567');
      expect(Formatters.formatEngineNumber('ab12c'), 'AB12C');
      expect(Formatters.formatChassisNumber('xy9'), 'XY9');
    });
  });

  group('FinancialCalculator', () {
    test('markup and total', () {
      expect(FinancialCalculator.calculateMarkupAmount(100000), 40000);
      expect(FinancialCalculator.calculateTotalWithMarkup(100000, markupPercentage: 25), 125000);
    });
    test('EMI, balance, progress and late fee', () {
      expect(FinancialCalculator.calculateMonthlyEMI(140000, 20000, 12), 10000);
      expect(FinancialCalculator.calculateMonthlyEMI(140000, 20000, 0), 0);
      expect(FinancialCalculator.calculateRemainingBalance(140000, 50000), 90000);
      expect(FinancialCalculator.calculatePaymentProgress(140000, 70000), 0.5);
      expect(FinancialCalculator.calculatePaymentProgress(140000, 200000), 1.0);
      expect(FinancialCalculator.calculatePaymentProgress(0, 10), 0);
      expect(FinancialCalculator.calculateLateFee(10000, 5), 500);
    });
    test('installment summary', () {
      final s = FinancialCalculator.getInstallmentSummary(
          cashPrice: 100000, downPayment: 20000, months: 12);
      expect(s['totalAmount'], 140000);
      expect(s['financedAmount'], 120000);
      expect(s['monthlyEMI'], 10000);
    });
  });

  group('CnicInputFormatter', () {
    final f = CnicInputFormatter();
    test('adds dashes while typing', () {
      expect(type(f, '35201').text, '35201');
      expect(type(f, '352011').text, '35201-1');
      expect(type(f, '3520112345678').text, '35201-1234567-8');
    });
    test('drops letters and extra digits', () {
      expect(type(f, '35a201-12345678999').text, '35201-1234567-8');
      expect(type(f, 'abc').text, '');
    });
    test('cursor ends after the last digit', () {
      final v = type(f, '3520112345678');
      expect(v.selection.baseOffset, v.text.length);
    });
  });

  group('PhoneNumberInputFormatter', () {
    final f = PhoneNumberInputFormatter();
    test('formats as 0300-1234567 and limits to 11 digits', () {
      expect(type(f, '0300').text, '0300');
      expect(type(f, '03001234567').text, '0300-1234567');
      expect(type(f, '030012345678999').text, '0300-1234567');
    });
  });

  group('ThousandsSeparatorInputFormatter', () {
    final f = ThousandsSeparatorInputFormatter();
    test('groups digits with commas', () {
      expect(type(f, '1500000').text, '1,500,000');
      expect(type(f, '1,500,0001').text, '15,000,001');
    });
    test('strips non digits and keeps empty input empty', () {
      expect(type(f, 'abc').text, '');
      expect(type(f, '').text, '');
    });
  });
}
