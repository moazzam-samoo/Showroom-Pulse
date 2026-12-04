import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/app_settings.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/purchase_batch.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/data/models/supplier.dart';
import 'package:tahir_showroom/app/data/models/sync_key.dart';
import 'package:tahir_showroom/app/data/models/witness.dart';

/// Startup repair for R0.2, run on every start right after the database
/// opens (also covers restored backups and checkpoints):
/// 1. makes sure the settings row has a main branch uid, and makes it the
///    branch of new records ([SyncKeys.branchId]);
/// 2. gives every row saved before R0.2 a uid and the main branch.
/// It only fills empty fields, so running it again changes nothing.
/// `AppSettings.syncKeysVersion` records that a database had its one full pass.
class SyncKeyRepair {
  SyncKeyRepair(this.isar);

  final Isar isar;

  /// Returns the number of rows it filled.
  Future<int> run() => isar.writeTxn(() async {
        final settings = await isar.appSettings.where().findFirst() ?? AppSettings();
        if (settings.mainBranchUid.isEmpty) {
          settings.mainBranchUid = SyncKeys.newUid();
          await isar.appSettings.put(settings);
        }
        final main = settings.mainBranchUid;
        SyncKeys.branchId = main;

        // Rows saved before R0.2 do not have the fields at all (null in the
        // file), which a query for '' does not find. So the first run on a
        // database reads every row once; later runs only look for ''.
        final full = settings.syncKeysVersion < 1;
        var filled = 0;
        filled += await _fill(
            isar.appSettings,
            main,
            full
                ? await isar.appSettings.where().findAll()
                : await isar.appSettings.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.bikes,
            main,
            full
                ? await isar.bikes.where().findAll()
                : await isar.bikes.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.customers,
            main,
            full
                ? await isar.customers.where().findAll()
                : await isar.customers.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.installmentContracts,
            main,
            full
                ? await isar.installmentContracts.where().findAll()
                : await isar.installmentContracts.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.payments,
            main,
            full
                ? await isar.payments.where().findAll()
                : await isar.payments.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.witness,
            main,
            full
                ? await isar.witness.where().findAll()
                : await isar.witness.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.suppliers,
            main,
            full
                ? await isar.suppliers.where().findAll()
                : await isar.suppliers.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.purchaseBatchs,
            main,
            full
                ? await isar.purchaseBatchs.where().findAll()
                : await isar.purchaseBatchs.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.sales,
            main,
            full
                ? await isar.sales.where().findAll()
                : await isar.sales.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.expenses,
            main,
            full
                ? await isar.expenses.where().findAll()
                : await isar.expenses.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.investments,
            main,
            full
                ? await isar.investments.where().findAll()
                : await isar.investments.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.taxConfigs,
            main,
            full
                ? await isar.taxConfigs.where().findAll()
                : await isar.taxConfigs.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.saleTaxRecords,
            main,
            full
                ? await isar.saleTaxRecords.where().findAll()
                : await isar.saleTaxRecords.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        filled += await _fill(
            isar.taxRemittances,
            main,
            full
                ? await isar.taxRemittances.where().findAll()
                : await isar.taxRemittances.filter().uidIsEmpty().or().branchIdIsEmpty().findAll());
        // Version 2, once per database: two rows of one table with the same
        // uid would be one record in the cloud. The oldest row keeps it.
        // Tax receipts saved before saleUid get it while their sale is live.
        if (settings.syncKeysVersion < 2) {
          filled += await _unique(isar.appSettings, await isar.appSettings.where().findAll(), (r) => r.id);
          filled += await _unique(isar.bikes, await isar.bikes.where().findAll(), (r) => r.id);
          filled += await _unique(isar.customers, await isar.customers.where().findAll(), (r) => r.id);
          filled += await _unique(
              isar.installmentContracts, await isar.installmentContracts.where().findAll(), (r) => r.id);
          filled += await _unique(isar.payments, await isar.payments.where().findAll(), (r) => r.id);
          filled += await _unique(isar.witness, await isar.witness.where().findAll(), (r) => r.id);
          filled += await _unique(isar.suppliers, await isar.suppliers.where().findAll(), (r) => r.id);
          filled += await _unique(isar.purchaseBatchs, await isar.purchaseBatchs.where().findAll(), (r) => r.id);
          filled += await _unique(isar.sales, await isar.sales.where().findAll(), (r) => r.id);
          filled += await _unique(isar.expenses, await isar.expenses.where().findAll(), (r) => r.id);
          filled += await _unique(isar.investments, await isar.investments.where().findAll(), (r) => r.id);
          filled += await _unique(isar.taxConfigs, await isar.taxConfigs.where().findAll(), (r) => r.id);
          filled += await _unique(isar.saleTaxRecords, await isar.saleTaxRecords.where().findAll(), (r) => r.id);
          filled += await _unique(isar.taxRemittances, await isar.taxRemittances.where().findAll(), (r) => r.id);

          final receipts = await isar.saleTaxRecords.filter().saleUidIsEmpty().cancelledAtIsNull().findAll();
          final linked = <SaleTaxRecord>[];
          for (final t in receipts) {
            final sale = await isar.sales.get(t.saleId);
            if (sale != null && sale.uid.isNotEmpty) linked.add(t..saleUid = sale.uid);
          }
          await isar.saleTaxRecords.putAll(linked);
        }
        if (settings.syncKeysVersion < 2) {
          final current = (await isar.appSettings.where().findFirst())!..syncKeysVersion = 2;
          await isar.appSettings.put(current);
        }
        return filled;
      });

  /// Gives a new uid to every row whose uid an older row of [collection] has.
  Future<int> _unique<T extends SyncKeyed>(IsarCollection<T> collection, List<T> rows, int Function(T) id) async {
    rows.sort((a, b) => id(a).compareTo(id(b)));
    final seen = <String>{};
    final changed = <T>[];
    for (final r in rows) {
      if (seen.add(r.uid)) continue;
      r.uid = SyncKeys.newUid();
      seen.add(r.uid);
      changed.add(r);
    }
    await collection.putAll(changed);
    return changed.length;
  }

  Future<int> _fill<T extends SyncKeyed>(IsarCollection<T> collection, String main, List<T> found) async {
    final rows = found.where((r) => r.uid.isEmpty || r.branchId.isEmpty).toList();
    if (rows.isEmpty) return 0;
    for (final row in rows) {
      if (row.uid.isEmpty) row.uid = SyncKeys.newUid();
      if (row.branchId.isEmpty) row.branchId = main;
    }
    await collection.putAll(rows);
    return rows.length;
  }
}
// Authored by: Moazzam Samoo
