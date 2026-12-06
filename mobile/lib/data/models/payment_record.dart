class PaymentRecord {
  const PaymentRecord({
    required this.uid,
    required this.contractUid,
    required this.amountPaisa,
    required this.paymentDate,
    required this.method,
    required this.isDownPayment,
    this.taxIncludedPaisa = 0,
  });

  final String uid;
  final String contractUid;
  final int amountPaisa;
  final DateTime paymentDate;
  final String method;
  final bool isDownPayment;
  final int taxIncludedPaisa;
}
// Authored by: Moazzam Samoo
