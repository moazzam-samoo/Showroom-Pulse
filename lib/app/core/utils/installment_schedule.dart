import 'dart:math' as math;

import '../../data/models/installment_contract.dart';

/// Installment schedule math.
///
/// The schedule is anchored on [InstallmentContract.firstDueDate]: slot `i`
/// is due `i` months later (day clamped to the month's last day). Progress
/// is derived from the outstanding balance, so late, partial, double and
/// discounted payments all land on the right slot.
class InstallmentSchedule {
  InstallmentSchedule._();

  /// Amounts below this are treated as fully paid (floating point noise).
  static const double _epsilon = 0.5;

  /// Due date of installment [index] (0-based).
  static DateTime dueDateFor(DateTime firstDueDate, int index) {
    final monthIndex = firstDueDate.month - 1 + index;
    final year = firstDueDate.year + (monthIndex ~/ 12);
    final month = monthIndex % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, math.min(firstDueDate.day, lastDay));
  }

  /// Number of installments still owed (a partly paid one counts as owed).
  static int remainingInstallments(InstallmentContract c) {
    final remaining = c.totalAmount - c.totalPaid;
    if (remaining <= _epsilon) return 0;
    if (c.monthlyEMI <= 0) return math.max(1, math.min(1, c.months));
    final slots = ((remaining - _epsilon) / c.monthlyEMI).ceil();
    return slots.clamp(1, math.max(1, c.months));
  }

  /// Installments fully paid so far (for "4/12" progress displays).
  static int coveredInstallments(InstallmentContract c) =>
      math.max(0, c.months - remainingInstallments(c));

  /// The date the next unpaid installment is due, or null when fully paid.
  static DateTime? nextDueDate(InstallmentContract c) {
    final left = remainingInstallments(c);
    if (left == 0) return null;
    final index = math.max(0, c.months - left);
    return dueDateFor(c.firstDueDate, index);
  }

  /// Amount the customer should pay now: every installment due on or before
  /// [now] that is still unpaid, or the next EMI when nothing is late.
  static double amountDueBy(InstallmentContract c, DateTime now) {
    final remaining = c.totalAmount - c.totalPaid;
    if (remaining <= _epsilon) return 0;
    final today = DateTime(now.year, now.month, now.day);
    var dueSlots = 0;
    while (dueSlots < c.months &&
        !dueDateFor(c.firstDueDate, dueSlots).isAfter(today)) {
      dueSlots++;
    }
    final expectedByNow =
        math.min(c.totalAmount, c.downPayment + c.monthlyEMI * dueSlots);
    final owedNow = expectedByNow - c.totalPaid;
    if (owedNow > _epsilon) return math.min(owedNow, remaining);
    return math.min(c.monthlyEMI, remaining);
  }

  /// Status derived from balance and schedule. Defaulted and already
  /// completed contracts keep their status.
  static ContractStatusEnum statusFor(InstallmentContract c, DateTime now) {
    if (c.status == ContractStatusEnum.defaulted ||
        c.status == ContractStatusEnum.completed) {
      return c.status;
    }
    final next = nextDueDate(c);
    if (next == null) return ContractStatusEnum.completed;
    final today = DateTime(now.year, now.month, now.day);
    if (next.isBefore(today)) return ContractStatusEnum.overdue;
    if (c.totalPaid > c.downPayment + _epsilon) {
      return ContractStatusEnum.partiallyPaid;
    }
    return ContractStatusEnum.active;
  }
}

// Authored by: Moazzam Samoo
