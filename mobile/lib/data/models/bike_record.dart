import 'package:showroom_domain/showroom_domain.dart';

enum BikeStatus { available, installment, sold }

enum BikeCondition { newBike, usedBike }

class BikeRecord {
  const BikeRecord({
    required this.uid,
    required this.branchId,
    required this.maker,
    required this.variant,
    required this.modelYear,
    required this.color,
    required this.engineNumber,
    required this.chassisNumber,
    required this.status,
    required this.condition,
    required this.purchasePricePaisa,
    required this.cashSalePricePaisa,
    required this.papersSummary,
    this.registrationNumber,
    this.fundedBy = const {},
  });

  final String uid;
  final String branchId;
  final String maker;
  final String variant;
  final int modelYear;
  final String color;
  final String engineNumber;
  final String chassisNumber;
  final BikeStatus status;
  final BikeCondition condition;
  final int purchasePricePaisa;
  final int cashSalePricePaisa;
  final String papersSummary;
  final String? registrationNumber;
  final Map<InvestmentCategoryEnum, int> fundedBy;

  String get displayName => '$maker $variant';
  String get conditionLabel =>
      condition == BikeCondition.newBike ? 'New' : 'Used';
  String get statusLabel {
    switch (status) {
      case BikeStatus.available:
        return 'Available';
      case BikeStatus.installment:
        return 'Installment';
      case BikeStatus.sold:
        return 'Sold';
    }
  }
}
// Authored by: Moazzam Samoo
