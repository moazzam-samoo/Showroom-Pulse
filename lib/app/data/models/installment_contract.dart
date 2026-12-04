import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/sync_key.dart';
import 'package:showroom_domain/showroom_domain.dart';

export 'package:showroom_domain/showroom_domain.dart'
    show ContractStatusEnum, MarkupType;

part 'installment_contract.g.dart';

/// Installment Contract Collection - Represents an installment sale agreement
@collection
class InstallmentContract with SyncKeyed implements ContractTerms {
  Id id = Isar.autoIncrement;

  /// ID of the bike being sold
  late int bikeId;

  /// ID of the customer
  late int customerId;

  /// Cash price of the bike
  late double cashPrice;

  /// Type of markup applied
  @enumerated
  MarkupType markupType = MarkupType.percentage;

  /// Value of the markup
  /// If percentage: e.g. 40.0 (40%)
  /// If fixed: e.g. 15000.0 (Rs 15,000)
  double markupValue = 40.0;

  /// The actual calculated markup amount in currency
  late double totalMarkupAmount;

  /// Total amount after markup
  @override
  late double totalAmount;

  /// Down payment amount
  @override
  late double downPayment;

  /// Number of months for installment
  @override
  late int months;

  /// Monthly EMI amount
  @override
  late double monthlyEMI;

  /// Contract date
  DateTime contractDate = DateTime.now();

  /// First EMI due date
  @override
  late DateTime firstDueDate;

  /// Day of month when payment is due (e.g., 15 = 15th of each month)
  int dayOfMonth = 1;

  /// Next due date for payment (computed or stored for quick queries)
  DateTime? nextDueDate;

  /// Date of last payment received
  DateTime? lastPaymentDate;

  /// Contract status
  @enumerated
  @override
  ContractStatusEnum status = ContractStatusEnum.active;

  /// Total amount paid so far
  @override
  double totalPaid = 0;

  /// Number of payments made
  int paymentsMade = 0;

  /// Is late fee enabled?
  bool lateFeeEnabled = false;

  /// Late fee percentage
  double lateFeePercentage = 0;

  /// Notes
  String? notes;

  /// Discount given on the cash price (Amount in Currency)
  double discountAmount = 0.0;

  /// Discount given on the cash price (Percentage)
  double discountPercentage = 0.0;

  /// Calculate remaining balance
  double get remainingBalance => totalAmount - totalPaid;

  /// Calculate payment progress (0.0 to 1.0)
  double get paymentProgress {
    if (totalAmount <= 0) return 0;
    return (totalPaid / totalAmount).clamp(0.0, 1.0);
  }

  /// Get the number of payments remaining
  int get paymentsRemaining => status == ContractStatusEnum.completed
      ? 0
      : InstallmentSchedule.remainingInstallments(this);

  /// Whether remaining balance was waived (not collected)
  bool isWaived = false;

  /// Check if contract is overdue
  bool get isOverdue {
    if (nextDueDate == null) return false;
    return DateTime.now().isAfter(nextDueDate!) && status != ContractStatusEnum.completed;
  }
}

// Authored by: Moazzam Samoo
