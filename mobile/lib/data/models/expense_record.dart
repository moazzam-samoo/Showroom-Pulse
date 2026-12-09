import 'package:showroom_domain/showroom_domain.dart';

class ExpenseRecord {
  const ExpenseRecord({
    required this.uid,
    required this.branchId,
    required this.category,
    required this.description,
    required this.amountPaisa,
    required this.date,
    required this.withdrawnFrom,
  });

  final String uid;
  final String branchId;
  final String category;
  final String description;
  final int amountPaisa;
  final DateTime date;
  final Map<InvestmentCategoryEnum, int> withdrawnFrom;
}
// Authored by: Moazzam Samoo
