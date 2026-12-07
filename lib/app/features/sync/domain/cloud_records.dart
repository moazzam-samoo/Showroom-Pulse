import 'dart:async';

import 'package:isar_community/isar.dart';
import 'package:showroom_sync/showroom_sync.dart';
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

/// What the branch PC publishes to the cloud (R1, read by the owner's phone):
/// one [SyncRecord] per synced row.
///
/// - Money is integer paisa (`purchasePrice` → `purchasePricePaisa`).
/// - References use uids (`bikeId` → `bikeUid`); a missing row gives null.
/// - Dates are local ISO text (`2026-11-03T10:30:00.000`), the showroom's time.
/// - Nothing local to the PC: no photo or file names, folders, theme,
///   users or passwords.
/// - Only plain JSON values, so the same row always gives the same record.
abstract final class CloudRecords {
  static int paisa(double rupees) => (rupees * 100).round();
  static String? _date(DateTime? d) => d?.toIso8601String();

  /// One event per write to a table that [snapshot] publishes (not the
  /// publisher's own `PublishedRecord`/`PublishState`, not users).
  static Stream<void> changes(Isar isar) {
    final sources = <Stream<void>>[
      isar.bikes.watchLazy(),
      isar.customers.watchLazy(),
      isar.installmentContracts.watchLazy(),
      isar.payments.watchLazy(),
      isar.witness.watchLazy(),
      isar.suppliers.watchLazy(),
      isar.purchaseBatchs.watchLazy(),
      isar.sales.watchLazy(),
      isar.expenses.watchLazy(),
      isar.investments.watchLazy(),
      isar.appSettings.watchLazy(),
      isar.taxConfigs.watchLazy(),
      isar.saleTaxRecords.watchLazy(),
      isar.taxRemittances.watchLazy(),
    ];
    late final StreamController<void> out;
    final subs = <StreamSubscription<void>>[];
    out = StreamController<void>(
      onListen: () => subs.addAll(sources.map((s) => s.listen(out.add))),
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }

  static Future<List<SyncRecord>> snapshot(Isar isar) => isar.txn(() async {
        final bikes = await isar.bikes.where().findAll();
        final customers = await isar.customers.where().findAll();
        final contracts = await isar.installmentContracts.where().findAll();
        final payments = await isar.payments.where().findAll();
        final witnesses = await isar.witness.where().findAll();
        final suppliers = await isar.suppliers.where().findAll();
        final batches = await isar.purchaseBatchs.where().findAll();
        final sales = await isar.sales.where().findAll();
        final expenses = await isar.expenses.where().findAll();
        final investments = await isar.investments.where().findAll();
        final settings = await isar.appSettings.where().findAll();
        final taxConfigs = await isar.taxConfigs.where().findAll();
        final taxRecords = await isar.saleTaxRecords.where().findAll();
        final remittances = await isar.taxRemittances.where().findAll();

        Map<int, String> uids(List<SyncKeyed> rows, int Function(SyncKeyed) id) =>
            {for (final r in rows) id(r): r.uid};
        final bikeUid = uids(bikes, (r) => (r as Bike).id);
        final customerUid = uids(customers, (r) => (r as Customer).id);
        final contractUid = uids(contracts, (r) => (r as InstallmentContract).id);
        final supplierUid = uids(suppliers, (r) => (r as Supplier).id);
        final batchUid = uids(batches, (r) => (r as PurchaseBatch).id);
        final saleUid = uids(sales, (r) => (r as Sale).id);
        final expenseUid = uids(expenses, (r) => (r as Expense).id);

        SyncRecord rec(String type, SyncKeyed row, Map<String, Object?> data) =>
            SyncRecord(type: type, uid: row.uid, branchId: row.branchId, data: data);

        final out = <SyncRecord>[];
        for (final s in settings) {
          out.add(rec('settings', s, {
            'showroomName': s.showroomName,
            'showroomAddress': s.showroomAddress,
            'showroomPhone': s.showroomPhone,
            'ownerName': s.ownerName,
            'currencySymbol': s.currencySymbol,
            'dateFormat': s.dateFormat,
          }));
        }
        for (final s in suppliers) {
          out.add(rec('supplier', s, {'name': s.name, 'cnic': s.cnic, 'phone': s.phone}));
        }
        for (final b in batches) {
          await b.supplier.load();
          out.add(rec('batch', b, {
            'supplierUid': b.supplier.value == null ? null : supplierUid[b.supplier.value!.id],
            'purchaseDate': _date(b.purchaseDate),
            'totalAmountPaisa': paisa(b.totalAmount),
            'totalUnits': b.totalUnits,
          }));
        }
        for (final b in bikes) {
          await b.batch.load();
          out.add(rec('bike', b, {
            'engineNumber': b.engineNumber,
            'chassisNumber': b.chassisNumber,
            'maker': b.model, // Bike.model holds the maker (AGENTS.md §7)
            'variant': b.brand, // Bike.brand holds the horse power / variant
            'color': b.color,
            'modelYear': b.modelYear,
            'registrationNumber': b.registrationNumber,
            'status': b.status.name,
            'condition': b.condition.name,
            'purchasePricePaisa': paisa(b.purchasePrice),
            'cashSalePricePaisa': paisa(b.cashSalePrice),
            'investmentAmountPaisa': paisa(b.investmentAmount),
            'fundedByPersonalPaisa': paisa(b.fundedByPersonal),
            'fundedByPartnershipPaisa': paisa(b.fundedByPartnership),
            'fundedByOtherPaisa': paisa(b.fundedByOther),
            'fundedByLoanPaisa': paisa(b.fundedByLoan),
            'batchUid': b.batch.value == null ? null : batchUid[b.batch.value!.id],
            'dateAdded': _date(b.dateAdded),
            'dateSold': _date(b.dateSold),
            'notes': b.notes,
            'purchaserName': b.purchaserName,
            'purchaserPhone': b.purchaserPhone,
            'purchaserCnic': b.purchaserCnic,
            'isDealerPapersCollected': b.isDealerPapersCollected,
            'dealerPapersPromisedDate': _date(b.dealerPapersPromisedDate),
            'isCustomerPapersDelivered': b.isCustomerPapersDelivered,
            'customerPapersPromisedDate': _date(b.customerPapersPromisedDate),
          }));
        }
        for (final c in customers) {
          out.add(rec('customer', c, {
            'fullName': c.fullName,
            'fatherName': c.fatherName,
            'cnicNumber': c.cnicNumber,
            'phoneNumber': c.phoneNumber,
            'alternativePhone': c.alternativePhone,
            'address': c.address,
            'dateRegistered': _date(c.dateRegistered),
            'notes': c.notes,
          }));
        }
        for (final c in contracts) {
          out.add(rec('contract', c, {
            'number': c.id, // shown as "Contract #12", like the PC
            'bikeUid': bikeUid[c.bikeId],
            'customerUid': customerUid[c.customerId],
            'cashPricePaisa': paisa(c.cashPrice),
            'markupType': c.markupType.name,
            'markupValue': c.markupValue,
            'totalMarkupAmountPaisa': paisa(c.totalMarkupAmount),
            'totalAmountPaisa': paisa(c.totalAmount),
            'downPaymentPaisa': paisa(c.downPayment),
            'months': c.months,
            'monthlyEmiPaisa': paisa(c.monthlyEMI),
            'contractDate': _date(c.contractDate),
            'firstDueDate': _date(c.firstDueDate),
            'dayOfMonth': c.dayOfMonth,
            'nextDueDate': _date(c.nextDueDate),
            'lastPaymentDate': _date(c.lastPaymentDate),
            'status': c.status.name,
            'totalPaidPaisa': paisa(c.totalPaid),
            'paymentsMade': c.paymentsMade,
            'discountAmountPaisa': paisa(c.discountAmount),
            'isWaived': c.isWaived,
            'notes': c.notes,
          }));
        }
        for (final p in payments) {
          out.add(rec('payment', p, {
            'contractUid': contractUid[p.contractId],
            'amountPaisa': paisa(p.amount),
            'paymentDate': _date(p.paymentDate),
            'dueDate': _date(p.dueDate),
            'method': p.method.name,
            'collectorName': p.collectorName,
            'isDownPayment': p.isDownPayment,
            'isLateFee': p.isLateFee,
            'receiptNumber': p.receiptNumber,
            'notes': p.notes,
          }));
        }
        for (final w in witnesses) {
          // contractId is the contract for installments and minus the sale id for cash sales.
          out.add(rec('witness', w, {
            'contractUid': w.contractId > 0 ? contractUid[w.contractId] : null,
            'saleUid': w.contractId < 0 ? saleUid[-w.contractId] : null,
            'fullName': w.fullName,
            'cnicNumber': w.cnicNumber,
            'phoneNumber': w.phoneNumber,
            'relationship': w.relationship,
            'address': w.address,
            'isPrimary': w.isPrimary,
          }));
        }
        for (final s in sales) {
          out.add(rec('sale', s, {
            'number': s.id, // shown as "Invoice #34", like the PC
            'saleType': s.saleType.name,
            'saleDate': _date(s.saleDate),
            'bikeUid': bikeUid[s.bikeId],
            'customerUid': customerUid[s.customerId],
            'contractUid': s.installmentContractId == null ? null : contractUid[s.installmentContractId],
            'totalAmountPaisa': paisa(s.totalAmount),
            'receivedAmountPaisa': paisa(s.receivedAmount),
            'discountAmountPaisa': paisa(s.discountAmount),
            'notes': s.notes,
          }));
        }
        for (final e in expenses) {
          out.add(rec('expense', e, {
            'category': e.category,
            'amountPaisa': paisa(e.amount),
            'date': _date(e.date),
            'description': e.description,
          }));
        }
        for (final i in investments) {
          out.add(rec('investment', i, {
            'type': i.type.name,
            'category': i.category.name,
            'amountPaisa': paisa(i.amount),
            'profitAmountPaisa': paisa(i.profitAmount),
            'date': _date(i.date),
            'description': i.description,
            'bikeUid': i.bikeId == null ? null : bikeUid[i.bikeId],
            'purchaseBatchUid': i.purchaseBatchId == null ? null : batchUid[i.purchaseBatchId],
            'saleUid': i.saleId == null ? null : saleUid[i.saleId],
            'contractUid': i.installmentContractId == null ? null : contractUid[i.installmentContractId],
            'expenseUid': i.expenseId == null ? null : expenseUid[i.expenseId],
            'returnPersonalPaisa': paisa(i.returnPersonal),
            'returnPartnershipPaisa': paisa(i.returnPartnership),
            'returnOtherPaisa': paisa(i.returnOther),
            'returnLoanPaisa': paisa(i.returnLoan),
          }));
        }
        for (final t in taxConfigs) {
          out.add(rec('taxConfig', t, {
            'enabled': t.enabled,
            'mode': t.mode?.name,
            'strn': t.strn,
            'rules': [for (final r in t.rules) r.toJson()],
          }));
        }
        for (final t in taxRecords) {
          final json = t.toJson()
            ..remove('uid')
            ..remove('branchId')
            ..remove('saleId')
            ..remove('saleUid');
          // The stable uid; an old receipt without it uses the local id only
          // while it is not cancelled (a cancelled sale's id may be reused).
          final sale = t.saleUid.isNotEmpty ? t.saleUid : t.cancelledAt == null ? saleUid[t.saleId] : null;
          out.add(rec('taxRecord', t, {'saleUid': sale, ...json}));
        }
        for (final t in remittances) {
          final json = t.toJson()
            ..remove('uid')
            ..remove('branchId');
          out.add(rec('taxRemittance', t, json));
        }
        return out;
      });
}
// Authored by: Moazzam Samoo
