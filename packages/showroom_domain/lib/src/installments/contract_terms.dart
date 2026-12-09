import 'contract_enums.dart';

/// The parts of an installment contract that the schedule math reads.
/// The app's Isar `InstallmentContract` implements this; other clients can
/// use [ContractSnapshot].
abstract interface class ContractTerms {
  double get totalAmount;
  double get downPayment;
  double get totalPaid;
  int get months;
  double get monthlyEMI;
  DateTime get firstDueDate;
  ContractStatusEnum get status;
}

/// A plain, immutable [ContractTerms].
class ContractSnapshot implements ContractTerms {
  const ContractSnapshot({
    required this.totalAmount,
    required this.downPayment,
    required this.totalPaid,
    required this.months,
    required this.monthlyEMI,
    required this.firstDueDate,
    this.status = ContractStatusEnum.active,
  });

  @override
  final double totalAmount;
  @override
  final double downPayment;
  @override
  final double totalPaid;
  @override
  final int months;
  @override
  final double monthlyEMI;
  @override
  final DateTime firstDueDate;
  @override
  final ContractStatusEnum status;
}
// Authored by: Moazzam Samoo
