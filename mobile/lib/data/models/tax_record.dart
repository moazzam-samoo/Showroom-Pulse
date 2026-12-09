class TaxReceiptRecord {
  const TaxReceiptRecord({
    required this.uid,
    required this.receiptNumber,
    required this.saleUid,
    required this.date,
    required this.netPaisa,
    required this.taxPaisa,
    required this.grossPaisa,
    this.cancelledAt,
    this.cancelReason,
  });

  final String uid;
  final String receiptNumber;
  final String saleUid;
  final DateTime date;
  final int netPaisa;
  final int taxPaisa;
  final int grossPaisa;
  final DateTime? cancelledAt;
  final String? cancelReason;

  bool get isCancelled => cancelledAt != null;
}

class TaxRemittanceRecord {
  const TaxRemittanceRecord({
    required this.uid,
    required this.date,
    required this.federal,
    required this.amountPaisa,
    required this.reference,
  });

  final String uid;
  final DateTime date;
  final bool federal;
  final int amountPaisa;
  final String reference;
}
// Authored by: Moazzam Samoo
