import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/utils/installment_schedule.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';

InstallmentContract contract({
  double total = 130000,
  double down = 10000,
  double paid = 10000,
  int months = 12,
  double emi = 10000,
  DateTime? firstDue,
  ContractStatusEnum status = ContractStatusEnum.active,
}) {
  final f = firstDue ?? DateTime(2026, 1, 31);
  return InstallmentContract()
    ..totalAmount = total
    ..downPayment = down
    ..totalPaid = paid
    ..months = months
    ..monthlyEMI = emi
    ..firstDueDate = f
    ..dayOfMonth = f.day
    ..status = status;
}

void main() {
  group('dueDateFor', () {
    test('adds months keeping the anchor day', () {
      expect(InstallmentSchedule.dueDateFor(DateTime(2026, 1, 10), 2), DateTime(2026, 3, 10));
    });

    test('clamps day 31 to the last day of shorter months', () {
      final first = DateTime(2026, 1, 31);
      expect(InstallmentSchedule.dueDateFor(first, 1), DateTime(2026, 2, 28));
      expect(InstallmentSchedule.dueDateFor(first, 2), DateTime(2026, 3, 31));
      expect(InstallmentSchedule.dueDateFor(first, 3), DateTime(2026, 4, 30));
    });

    test('rolls over the year', () {
      expect(InstallmentSchedule.dueDateFor(DateTime(2026, 11, 15), 3), DateTime(2027, 2, 15));
    });
  });

  group('remainingInstallments', () {
    test('counts full and partial EMIs still owed', () {
      expect(InstallmentSchedule.remainingInstallments(contract(paid: 10000)), 12);
      expect(InstallmentSchedule.remainingInstallments(contract(paid: 40000)), 9);
      expect(InstallmentSchedule.remainingInstallments(contract(paid: 45000)), 9); // half EMI paid
      expect(InstallmentSchedule.remainingInstallments(contract(paid: 130000)), 0);
    });

    test('never exceeds the contract months', () {
      expect(InstallmentSchedule.remainingInstallments(contract(paid: 0)), 12);
    });

    test('a smaller final installment still counts as one', () {
      // loan 100,000 / 12 -> EMI 8,400, last installment 7,600
      final c = contract(total: 110000, down: 10000, emi: 8400, paid: 10000 + 8400 * 11);
      expect(InstallmentSchedule.remainingInstallments(c), 1);
    });
  });

  group('nextDueDate', () {
    test('first due date when nothing is paid yet', () {
      expect(InstallmentSchedule.nextDueDate(contract()), DateTime(2026, 1, 31));
    });

    test('a late payment does not skip the missed month', () {
      // only one EMI paid by May -> next due is the 2nd slot (Feb), not June
      final c = contract(paid: 20000);
      expect(InstallmentSchedule.nextDueDate(c), DateTime(2026, 2, 28));
    });

    test('a partial payment does not move the due date', () {
      // down + first EMI + half of the second -> second slot still due
      expect(InstallmentSchedule.nextDueDate(contract(paid: 25000)), DateTime(2026, 2, 28));
      // half of the first EMI -> first slot still due
      expect(InstallmentSchedule.nextDueDate(contract(paid: 15000)), DateTime(2026, 1, 31));
    });

    test('paying two EMIs at once moves two months', () {
      expect(InstallmentSchedule.nextDueDate(contract(paid: 30000)), DateTime(2026, 3, 31));
    });

    test('null when fully paid', () {
      expect(InstallmentSchedule.nextDueDate(contract(paid: 130000)), isNull);
    });

    test('after a discount the remaining balance spreads over remaining months', () {
      // 4 paid, 8 left: remaining 80,000 discounted to 70,000 => EMI 8,750
      final c = contract(paid: 50000, total: 120000, emi: 8750);
      expect(InstallmentSchedule.remainingInstallments(c), 8);
      expect(InstallmentSchedule.nextDueDate(c), DateTime(2026, 5, 31));
    });
  });

  group('coveredInstallments', () {
    test('counts fully paid installments, not payment records', () {
      expect(InstallmentSchedule.coveredInstallments(contract(paid: 10000)), 0);
      expect(InstallmentSchedule.coveredInstallments(contract(paid: 25000)), 1); // 1.5 EMIs
      expect(InstallmentSchedule.coveredInstallments(contract(paid: 130000)), 12);
    });
  });

  group('amountDueBy', () {
    // first due 31 Jan, EMI 10,000
    test('one EMI when the next installment is not late', () {
      expect(InstallmentSchedule.amountDueBy(contract(), DateTime(2026, 1, 20)), 10000);
    });

    test('adds up every missed installment', () {
      // Jan, Feb, Mar due by 1 April, nothing paid
      expect(InstallmentSchedule.amountDueBy(contract(), DateTime(2026, 4, 1)), 30000);
    });

    test('subtracts what was partly paid', () {
      // 1.5 EMIs paid, 3 due -> 15,000 owed
      expect(InstallmentSchedule.amountDueBy(contract(paid: 25000), DateTime(2026, 4, 1)), 15000);
    });

    test('never more than the remaining balance', () {
      final c = contract(paid: 125000);
      expect(InstallmentSchedule.amountDueBy(c, DateTime(2027, 6, 1)), 5000);
    });

    test('zero for a paid-off contract', () {
      expect(InstallmentSchedule.amountDueBy(contract(paid: 130000), DateTime(2027)), 0);
    });
  });

  group('statusFor', () {
    final now = DateTime(2026, 3, 15);

    test('completed when nothing remains', () {
      expect(InstallmentSchedule.statusFor(contract(paid: 130000), now), ContractStatusEnum.completed);
    });

    test('overdue when the next due date has passed', () {
      expect(InstallmentSchedule.statusFor(contract(paid: 20000), now), ContractStatusEnum.overdue);
    });

    test('partiallyPaid when installments were paid and nothing is late', () {
      expect(InstallmentSchedule.statusFor(contract(paid: 40000), now), ContractStatusEnum.partiallyPaid);
    });

    test('active when only the down payment is in and the first EMI is not due', () {
      expect(
        InstallmentSchedule.statusFor(contract(firstDue: DateTime(2026, 4, 1)), now),
        ContractStatusEnum.active,
      );
    });

    test('keeps defaulted and completed contracts as they are', () {
      expect(
        InstallmentSchedule.statusFor(contract(status: ContractStatusEnum.defaulted), now),
        ContractStatusEnum.defaulted,
      );
      expect(
        InstallmentSchedule.statusFor(contract(paid: 50000, status: ContractStatusEnum.completed), now),
        ContractStatusEnum.completed,
      );
    });
  });
}
