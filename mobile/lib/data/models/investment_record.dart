import 'package:showroom_domain/showroom_domain.dart';

class PoolSummary {
  const PoolSummary({
    required this.category,
    required this.label,
    required this.subtitle,
    required this.injectedPaisa,
    required this.withdrawnPaisa,
    required this.allocatedPaisa,
    required this.returnedPaisa,
  });

  final InvestmentCategoryEnum category;
  final String label;
  final String subtitle;
  final int injectedPaisa;
  final int withdrawnPaisa;
  final int allocatedPaisa;
  final int returnedPaisa;

  int get availablePaisa =>
      injectedPaisa - withdrawnPaisa - allocatedPaisa + returnedPaisa;
}
// Authored by: Moazzam Samoo
