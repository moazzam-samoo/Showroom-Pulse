import 'package:isar_community/isar.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/sync/domain/cloud_records.dart';

/// One line of the "Upload & check" table.
class TotalsRow {
  const TotalsRow(this.label, this.pc, this.cloud, {this.money = true});
  final String label;
  final int pc;
  final int cloud;

  /// Paisa or a count. Both must be equal: the PC rounds each record to the
  /// paisa the same way the cloud copy does (plan §12, exact reconciliation).
  final bool money;

  bool get matches => pc == cloud;

  @override
  String toString() => '$label: PC $pc, cloud $cloud';
}

/// The figures the owner checks after the first upload (Go Online, plan
/// §4.6): stock, installments still to collect, cash per pool and sales tax
/// due. [ofPc] takes them from the app's own sources (the numbers the owner
/// knows from the screens); [fromRecords] works them out again from what is
/// in the cloud, so a record that did not arrive, or arrived wrong, shows.
class CloudTotals {
  const CloudTotals({
    required this.bikesInStock,
    required this.openContracts,
    required this.outstandingPaisa,
    required this.poolsPaisa,
    required this.taxDuePaisa,
  });

  final int bikesInStock;

  /// Contracts not completed or defaulted (the dashboard's pending set).
  final int openContracts;
  final int outstandingPaisa;

  /// Available cash per pool, keyed by `InvestmentCategoryEnum.name`.
  final Map<String, int> poolsPaisa;

  /// Collections less cancellations and remittances (Reports → tax).
  final int taxDuePaisa;

  static const pools = {
    'personalCapital': 'Personal',
    'partnership': 'Partnership',
    'other': 'Other',
    'loan': 'Loan',
  };

  static int _paisa(double rupees) => CloudRecords.paisa(rupees);

  /// The cash of a pool as the PC shows it ([app], from
  /// `InvestmentService`), unless it differs from the same pool added up
  /// row by row in paisa ([perRow], what the cloud does) only by the rounding
  /// of each row (under one rupee): then the per-row figure, so the PC and a
  /// complete cloud copy agree to the paisa. A bigger gap keeps the app's
  /// figure, so a formula that drifted from the app's shows as a difference.
  static int _poolOnPc(int app, int perRow) => (app - perRow).abs() < 100 ? perRow : app;

  static Future<CloudTotals> ofPc(Isar isar, InvestmentService investment) async {
    final stock = await isar.bikes.filter().statusEqualTo(BikeStatusEnum.available).count();
    final open = await isar.installmentContracts
        .filter()
        .not()
        .statusEqualTo(ContractStatusEnum.completed)
        .and()
        .not()
        .statusEqualTo(ContractStatusEnum.defaulted)
        .findAll();
    // Each contract rounded to the paisa on its own, as its cloud record is.
    final outstanding = open.fold<int>(0, (s, c) => s + _paisa(c.totalAmount) - _paisa(c.totalPaid));
    final financials = await investment.getCategoryFinancials();
    final perRow = fromRecords(await CloudRecords.snapshot(isar)).poolsPaisa;
    final receipts = await isar.saleTaxRecords.where().findAll();
    final remittances = await isar.taxRemittances.where().findAll();
    var tax = 0;
    for (final r in receipts) {
      final sum = r.lines.fold<int>(0, (s, l) => s + l.amountPaisa);
      tax += r.cancelledAt == null ? sum : 0;
    }
    for (final r in remittances) {
      tax -= r.amountPaisa;
    }
    return CloudTotals(
      bikesInStock: stock,
      openContracts: open.length,
      outstandingPaisa: outstanding,
      poolsPaisa: {
        for (final f in financials)
          if (pools.containsKey(f.category.name))
            f.category.name: _poolOnPc(_paisa(f.available), perRow[f.category.name] ?? 0),
      },
      taxDuePaisa: tax,
    );
  }

  /// The same figures from cloud records (`CloudRecords` layout). Tombstones
  /// are skipped. The pool formula is `InvestmentService.getCategoryFinancials`.
  static CloudTotals fromRecords(Iterable<SyncRecord> records) {
    int n(Object? v) => v is int ? v : 0;
    var stock = 0, open = 0, outstanding = 0, tax = 0;
    final cash = {for (final p in pools.keys) p: 0};
    const returnField = {
      'personalCapital': 'returnPersonalPaisa',
      'partnership': 'returnPartnershipPaisa',
      'other': 'returnOtherPaisa',
      'loan': 'returnLoanPaisa',
    };
    const fundedField = {
      'personalCapital': 'fundedByPersonalPaisa',
      'partnership': 'fundedByPartnershipPaisa',
      'other': 'fundedByOtherPaisa',
      'loan': 'fundedByLoanPaisa',
    };

    for (final r in records) {
      if (r.deleted) continue;
      final d = r.data;
      switch (r.type) {
        case 'bike':
          if (d['status'] == BikeStatusEnum.available.name) stock++;
          for (final p in pools.keys) {
            cash[p] = cash[p]! - n(d[fundedField[p]]);
          }
        case 'contract':
          final status = d['status'];
          if (status != ContractStatusEnum.completed.name && status != ContractStatusEnum.defaulted.name) {
            open++;
            outstanding += n(d['totalAmountPaisa']) - n(d['totalPaidPaisa']);
          }
        case 'investment':
          final type = d['type'];
          final noSplit = returnField.values.every((f) => n(d[f]) == 0);
          for (final p in pools.keys) {
            final share = n(d[returnField[p]]);
            if (type == InvestmentTypeEnum.capitalInjection.name && d['category'] == p) {
              cash[p] = cash[p]! + n(d['amountPaisa']);
            } else if (type == InvestmentTypeEnum.withdrawal.name) {
              // Older withdrawals have no per-pool split: their category pays.
              if (share > 0) {
                cash[p] = cash[p]! - share;
              } else if (noSplit && d['category'] == p) {
                cash[p] = cash[p]! - n(d['amountPaisa']);
              }
            }
            if (type == InvestmentTypeEnum.bikeSale.name || type == InvestmentTypeEnum.installmentPayment.name) {
              cash[p] = cash[p]! + share;
            }
          }
        case 'taxRecord':
          if (d['cancelledAt'] == null) {
            for (final l in (d['lines'] as List? ?? const [])) {
              if (l is Map) tax += n(l['amountPaisa']);
            }
          }
        case 'taxRemittance':
          tax -= n(d['amountPaisa']);
      }
    }
    return CloudTotals(
      bikesInStock: stock,
      openContracts: open,
      outstandingPaisa: outstanding,
      poolsPaisa: cash,
      taxDuePaisa: tax,
    );
  }

  /// The table rows, PC next to cloud.
  static List<TotalsRow> compare(CloudTotals pc, CloudTotals cloud) => [
        TotalsRow('Bikes in stock', pc.bikesInStock, cloud.bikesInStock, money: false),
        TotalsRow('Open installment contracts', pc.openContracts, cloud.openContracts, money: false),
        TotalsRow('Outstanding installments', pc.outstandingPaisa, cloud.outstandingPaisa),
        for (final p in pools.entries)
          TotalsRow('Cash: ${p.value}', pc.poolsPaisa[p.key] ?? 0, cloud.poolsPaisa[p.key] ?? 0),
        TotalsRow('Sales tax due', pc.taxDuePaisa, cloud.taxDuePaisa),
      ];
}
// Authored by: Moazzam Samoo
