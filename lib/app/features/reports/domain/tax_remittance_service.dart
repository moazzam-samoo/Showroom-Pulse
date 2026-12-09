import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';

/// Tax paid to the authority (Reports → Taxes). A remittance only lowers the
/// recorded tax liability: cash, pools and sales do not hold the tax, so
/// nothing else changes.
class TaxRemittanceService {
  TaxRemittanceService(this.isar);

  final Isar isar;

  Future<TaxRemittance?> byId(int id) => isar.taxRemittances.get(id);

  /// Adds a new remittance, or saves changes to one loaded with [byId] (its
  /// uid stays, so the cloud copy is updated, not duplicated).
  Future<void> save(TaxRemittance remittance) async {
    SignedLicense.ensureWritable();
    remittance.reference = remittance.reference.trim();
    if (remittance.amountPaisa <= 0) throw ArgumentError('Enter an amount.');
    if (remittance.reference.isEmpty) throw ArgumentError('Enter a payment reference.');
    await isar.writeTxn(() => isar.taxRemittances.put(remittance));
  }

  Future<void> delete(int id) async {
    SignedLicense.ensureWritable();
    await isar.writeTxn(() => isar.taxRemittances.delete(id));
  }

  /// Collections less cancellations and remittances for one classification
  /// (federal or other), leaving out the remittance [excludingId] (the one
  /// being edited).
  Future<int> liability({required bool federal, int? excludingId}) => isar.txn(() async {
        var due = 0;
        for (final receipt in await isar.saleTaxRecords.where().findAll()) {
          for (final line in receipt.lines.where((l) => l.federal == federal)) {
            due += line.amountPaisa;
            if (receipt.cancelledAt != null) due -= line.amountPaisa;
          }
        }
        for (final paid in await isar.taxRemittances.where().findAll()) {
          if (paid.federal == federal && paid.id != excludingId) due -= paid.amountPaisa;
        }
        return due;
      });
}
// Authored by: Moazzam Samoo
