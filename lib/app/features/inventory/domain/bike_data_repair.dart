import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';

/// One-off data fixes for bikes written by older versions. Idempotent.
class BikeDataRepair {
  final Isar isar;
  BikeDataRepair(this.isar);

  /// Older versions saved a batch's "papers received / promised date" into
  /// the CUSTOMER paper fields. Unsold stock cannot have customer papers, so
  /// for available bikes those values belong to the dealer fields.
  Future<int> movePapersToDealerFields() async {
    final stock = await isar.bikes
        .filter()
        .statusEqualTo(BikeStatusEnum.available)
        .group((q) => q
            .isCustomerPapersDeliveredEqualTo(true)
            .or()
            .customerPapersPromisedDateIsNotNull())
        .findAll();
    if (stock.isEmpty) return 0;
    for (final b in stock) {
      b
        ..isDealerPapersCollected = b.isCustomerPapersDelivered
        ..dealerPapersPromisedDate =
            b.isCustomerPapersDelivered ? null : b.customerPapersPromisedDate
        ..isCustomerPapersDelivered = false
        ..customerPapersPromisedDate = null;
    }
    await isar.writeTxn(() => isar.bikes.putAll(stock));
    return stock.length;
  }
}

// Authored by: Moazzam Samoo
