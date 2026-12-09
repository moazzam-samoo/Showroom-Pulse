import 'package:showroom_domain/showroom_domain.dart';

class ScheduleSlot {
  const ScheduleSlot({
    required this.installmentNumber,
    required this.dueDate,
    required this.amountPaisa,
    required this.isPaid,
    required this.isOverdue,
    required this.isDueToday,
    this.isWaived = false,
  });

  final int installmentNumber;
  final DateTime dueDate;
  final int amountPaisa;
  final bool isPaid;
  final bool isOverdue;
  final bool isDueToday;
  final bool isWaived;

  String get statusLabel {
    if (isPaid) return 'Paid';
    if (isWaived) return 'Waived';
    if (isOverdue) return 'Overdue';
    return isDueToday ? 'Due today' : 'Upcoming';
  }
}

class ContractRecord {
  const ContractRecord({
    required this.uid,
    required this.branchId,
    required this.contractNumber,
    required this.bikeUid,
    required this.customerUid,
    required this.contractDate,
    required this.firstDueDate,
    required this.cashPricePaisa,
    required this.markupType,
    required this.markupPaisa,
    required this.totalAmountPaisa,
    required this.downPaymentPaisa,
    required this.taxPaisa,
    required this.months,
    required this.monthlyEmiPaisa,
    required this.lastInstallmentPaisa,
    required this.totalPaidPaisa,
    required this.status,
    this.isWaived = false,
  });

  final String uid;
  final String branchId;
  final String contractNumber;
  final String bikeUid;
  final String customerUid;
  final DateTime contractDate;
  final DateTime firstDueDate;
  final int cashPricePaisa;
  final MarkupType markupType;
  final int markupPaisa;
  final int totalAmountPaisa;
  final int downPaymentPaisa;
  final int taxPaisa;
  final int months;
  final int monthlyEmiPaisa;
  final int lastInstallmentPaisa;
  final int totalPaidPaisa;
  final ContractStatusEnum status;
  final bool isWaived;

  int get grossPaisa => totalAmountPaisa + taxPaisa;
  int get upfrontPaisa => downPaymentPaisa + taxPaisa;

  /// Nothing is left on a completed or waived contract.
  int get remainingPaisa => status == ContractStatusEnum.completed || isWaived
      ? 0
      : (totalAmountPaisa - totalPaidPaisa).clamp(0, totalAmountPaisa);

  ContractSnapshot toContractSnapshot() => ContractSnapshot(
        totalAmount: totalAmountPaisa / 100.0,
        downPayment: downPaymentPaisa / 100.0,
        totalPaid: totalPaidPaisa / 100.0,
        months: months,
        monthlyEMI: monthlyEmiPaisa / 100.0,
        firstDueDate: firstDueDate,
        status: isWaived ? ContractStatusEnum.completed : status,
      );

  ContractStatusEnum derivedStatus(DateTime now) =>
      InstallmentSchedule.statusFor(toContractSnapshot(), now);

  DateTime? nextDueDate(DateTime now) => remainingPaisa == 0
      ? null
      : InstallmentSchedule.nextDueDate(toContractSnapshot());

  int coveredInstallments() =>
      InstallmentSchedule.coveredInstallments(toContractSnapshot());

  int remainingInstallments() =>
      InstallmentSchedule.remainingInstallments(toContractSnapshot());

  int amountDueNowPaisa(DateTime now) => remainingPaisa == 0
      ? 0
      : (InstallmentSchedule.amountDueBy(toContractSnapshot(), now) * 100)
          .round();

  List<ScheduleSlot> buildSchedule(DateTime now) {
    final covered = coveredInstallments();
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(months, (i) {
      final due = InstallmentSchedule.dueDateFor(firstDueDate, i);
      final dueDay = DateTime(due.year, due.month, due.day);
      final isPaid = i < covered;
      final isDueToday = !isPaid && !isWaived && dueDay == today;
      final isOverdue = !isPaid && !isWaived && dueDay.isBefore(today);
      final amount = i == months - 1 ? lastInstallmentPaisa : monthlyEmiPaisa;
      return ScheduleSlot(
        installmentNumber: i + 1,
        dueDate: due,
        amountPaisa: amount,
        isPaid: isPaid,
        isOverdue: isOverdue,
        isDueToday: isDueToday,
        isWaived: !isPaid && isWaived,
      );
    });
  }
}
// Authored by: Moazzam Samoo
