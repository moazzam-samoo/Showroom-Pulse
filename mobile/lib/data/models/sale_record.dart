enum SaleType { cash, installment }

class SaleRecord {
  const SaleRecord({
    required this.uid,
    required this.branchId,
    required this.invoiceNumber,
    required this.saleType,
    required this.saleDate,
    required this.bikeUid,
    required this.customerUid,
    required this.netAmountPaisa,
    required this.receivedPaisa,
    required this.taxPaisa,
    required this.profitPaisa,
    this.contractUid,
  });

  final String uid;
  final String branchId;
  final String invoiceNumber;
  final SaleType saleType;
  final DateTime saleDate;
  final String bikeUid;
  final String customerUid;
  final int netAmountPaisa;
  final int receivedPaisa;
  final int taxPaisa;
  final int profitPaisa;
  final String? contractUid;
}
// Authored by: Moazzam Samoo
