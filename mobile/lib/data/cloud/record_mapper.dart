import 'package:showroom_domain/showroom_domain.dart';
import 'package:showroom_sync/showroom_sync.dart';

import '../../core/utils/sp_formatters.dart';
import '../app_clock.dart';
import '../fixtures/fixture_ledger_builder.dart';
import '../models/bike_record.dart';
import '../models/contract_record.dart';
import '../models/customer_record.dart';
import '../models/expense_record.dart';
import '../models/investment_record.dart';
import '../models/payment_record.dart';
import '../models/sale_record.dart';
import '../models/tax_record.dart';
import '../workspace_source.dart';

/// The PC's records → the phone's models (plan §C), and the privacy
/// whitelist (§E): the phone keeps only what it shows.
abstract final class RecordMapper {
  /// Fields kept per type. Everything else is dropped on arrival.
  static const _keep = <String, Set<String>>{
    'settings': {'showroomName', 'ownerName'},
    'bike': {
      'engineNumber', 'chassisNumber', 'maker', 'variant', 'color', 'modelYear', 'registrationNumber', //
      'status', 'condition', 'purchasePricePaisa', 'cashSalePricePaisa',
      'fundedByPersonalPaisa', 'fundedByPartnershipPaisa', 'fundedByOtherPaisa', 'fundedByLoanPaisa',
      'dateAdded', 'dateSold', 'isDealerPapersCollected', 'dealerPapersPromisedDate',
      'isCustomerPapersDelivered', 'customerPapersPromisedDate',
    },
    'customer': {'fullName', 'phoneNumber', 'dateRegistered'},
    'contract': {
      'number', 'bikeUid', 'customerUid', 'cashPricePaisa', 'markupType', 'totalMarkupAmountPaisa', //
      'totalAmountPaisa', 'downPaymentPaisa', 'months', 'monthlyEmiPaisa', 'contractDate', 'firstDueDate',
      'status', 'totalPaidPaisa', 'discountAmountPaisa', 'isWaived',
    },
    'payment': {'contractUid', 'amountPaisa', 'paymentDate', 'method', 'isDownPayment'},
    'sale': {
      'number', 'saleType', 'saleDate', 'bikeUid', 'customerUid', 'contractUid', //
      'totalAmountPaisa', 'receivedAmountPaisa', 'discountAmountPaisa',
    },
    'expense': {'category', 'amountPaisa', 'date', 'description'},
    'investment': {
      'type', 'category', 'amountPaisa', 'profitAmountPaisa', 'date', 'description', //
      'bikeUid', 'expenseUid', 'returnPersonalPaisa', 'returnPartnershipPaisa', //
      'returnOtherPaisa', 'returnLoanPaisa',
    },
    'taxConfig': {'enabled'},
    'taxRecord': {
      'saleUid', 'receiptNumber', 'issuedAt', 'cancelledAt', 'cancellationReason', //
      'netPaisa', 'grossPaisa', 'taxPaisa', 'upfrontPaisa',
    },
    'taxRemittance': {'date', 'federal', 'amountPaisa', 'reference'},
  };

  /// The slim copy of [r] the phone keeps; null for a type it never keeps
  /// (witness, supplier, batch, anything unknown). A customer's CNIC is
  /// kept only masked and as search digits.
  static Map<String, Object?>? slim(SyncRecord r) {
    final keep = _keep[r.type];
    if (keep == null) return null;
    final out = <String, Object?>{
      for (final e in r.data.entries)
        if (keep.contains(e.key)) e.key: e.value,
    };
    if (r.type == 'customer') {
      final cnic = r.data['cnicNumber'] is String ? r.data['cnicNumber'] as String : null;
      if (cnic != null) {
        out['maskedCnic'] = maskCnic(cnic);
        out['cnicSearch'] = cnicSearch(cnic);
      } else {
        if (r.data['maskedCnic'] != null) out['maskedCnic'] = r.data['maskedCnic'];
        if (r.data['cnicSearch'] != null) out['cnicSearch'] = r.data['cnicSearch'];
      }
    }
    return out;
  }

  // ---- text rules (§C) ----

  static String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

  /// `0300-1234567` → `0300-•••4567`.
  static String maskPhone(String phone) {
    final d = _digits(phone);
    if (d.length < 8) return d.isEmpty ? '' : '•••${d.substring(d.length > 4 ? d.length - 4 : 0)}';
    return '${d.substring(0, 4)}-•••${d.substring(d.length - 4)}';
  }

  /// `35202-1234567-1` → `35202-•••••••-1`.
  static String maskCnic(String cnic) {
    final d = _digits(cnic);
    if (d.length < 6) return '';
    return '${d.substring(0, 5)}-•••••••-${d.substring(d.length - 1)}';
  }

  /// The CNIC's first 5 and last digit (search without the full CNIC).
  static String cnicSearch(String cnic) {
    final d = _digits(cnic);
    if (d.length < 6) return '';
    return '${d.substring(0, 5)}${d.substring(d.length - 1)}';
  }

  static String initials(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
    final text = words.map((w) => w[0].toUpperCase()).join();
    return text.isEmpty ? '?' : text;
  }

  // ---- values ----

  static String _str(Object? v) => v is String ? v : '';
  static int _int(Object? v) => v is int ? v : (v is num ? v.round() : 0);
  static bool _bool(Object? v) => v == true;
  static DateTime? _date(Object? v) => BusinessTime.parse(v);
  static String _paperStatus({
    required String completedLabel,
    required bool completed,
    required DateTime? promised,
    required DateTime now,
  }) {
    if (completed) return completedLabel;
    if (promised == null) return 'pending';
    final status = promised.isBefore(now) ? 'overdue since' : 'due';
    return '$status ${SpFormatters.formatDate(promised)}';
  }

  static String _papersSummary(
    Map<String, Object?> data,
    BikeStatus status,
    DateTime now,
  ) {
    final dealer = _paperStatus(
      completedLabel: 'collected',
      completed: _bool(data['isDealerPapersCollected']),
      promised: _date(data['dealerPapersPromisedDate']),
      now: now,
    );
    if (status == BikeStatus.available) return 'Dealer papers $dealer';

    final customer = _paperStatus(
      completedLabel: 'delivered',
      completed: _bool(data['isCustomerPapersDelivered']),
      promised: _date(data['customerPapersPromisedDate']),
      now: now,
    );
    return 'Dealer papers $dealer · Customer papers $customer';
  }

  static String _number(Object? n, String uid) =>
      n is int ? '#$n' : (uid.length > 6 ? uid.substring(0, 6) : uid);

  static T? _enum<T extends Enum>(List<T> values, Object? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }

  static const _poolLabels = {
    InvestmentCategoryEnum.personalCapital: ('Personal', 'Owner equity'),
    InvestmentCategoryEnum.partnership: ('Partnership', 'Partner equity'),
    InvestmentCategoryEnum.other: ('Other', 'Reserve capital'),
    InvestmentCategoryEnum.loan: ('Borrowed Capital', 'Short-term facility'),
  };

  /// The dataset of [records] (full or slim; tombstones are skipped).
  static WorkspaceDataset toDataset(
    List<SyncRecord> records, {
    required String workspace,
    required Heartbeat heartbeat,
    AppClock clock = AppClock.fixture,
    Map<String, Object?>? subscription,
  }) {
    final live = <String, SyncRecord>{};
    for (final r in records) {
      if (r.deleted) {
        live.remove(r.key);
      } else {
        live[r.key] = r;
      }
    }
    Iterable<SyncRecord> of(String type) => live.values.where((r) => r.type == type);

    final settings = of('settings').firstOrNull;
    final taxConfig = of('taxConfig').firstOrNull;

    // Live tax receipts by sale.
    final liveTaxBySale = <String, int>{};
    final taxReceipts = <TaxReceiptRecord>[];
    for (final r in of('taxRecord')) {
      final d = r.data;
      final issued = _date(d['issuedAt']);
      if (issued == null) continue;
      final cancelledAt = _date(d['cancelledAt']);
      final saleUid = _str(d['saleUid']);
      if (cancelledAt == null && saleUid.isNotEmpty) {
        liveTaxBySale[saleUid] = (liveTaxBySale[saleUid] ?? 0) + _int(d['taxPaisa']);
      }
      taxReceipts.add(TaxReceiptRecord(
        uid: r.uid,
        receiptNumber: _str(d['receiptNumber']),
        saleUid: saleUid,
        date: issued,
        netPaisa: _int(d['netPaisa']),
        taxPaisa: _int(d['taxPaisa']),
        grossPaisa: _int(d['grossPaisa']),
        cancelledAt: cancelledAt,
        cancelReason: d['cancellationReason'] is String ? d['cancellationReason'] as String : null,
      ));
    }

    // Bikes.
    final papersNow = clock.now();
    final bikes = <BikeRecord>[];
    final fundings = <Map<InvestmentCategoryEnum, int>>[];
    for (final r in of('bike')) {
      final d = r.data;
      final funded = <InvestmentCategoryEnum, int>{
        InvestmentCategoryEnum.personalCapital: _int(d['fundedByPersonalPaisa']),
        InvestmentCategoryEnum.partnership: _int(d['fundedByPartnershipPaisa']),
        InvestmentCategoryEnum.other: _int(d['fundedByOtherPaisa']),
        InvestmentCategoryEnum.loan: _int(d['fundedByLoanPaisa']),
      }..removeWhere((_, v) => v == 0);
      fundings.add(funded); // the PC counts every bike's funding, even one it cannot show
      final status = _enum(BikeStatus.values, d['status']);
      final condition = _enum(BikeCondition.values, d['condition']);
      if (status == null || condition == null) continue;
      final registration = _str(d['registrationNumber']).trim();
      bikes.add(BikeRecord(
        uid: r.uid,
        branchId: r.branchId,
        maker: _str(d['maker']),
        variant: _str(d['variant']),
        modelYear: _int(d['modelYear']),
        color: _str(d['color']),
        engineNumber: _str(d['engineNumber']),
        chassisNumber: _str(d['chassisNumber']),
        status: status,
        condition: condition,
        purchasePricePaisa: _int(d['purchasePricePaisa']),
        cashSalePricePaisa: _int(d['cashSalePricePaisa']),
        papersSummary: _papersSummary(d, status, papersNow),
        registrationNumber: registration.isEmpty ? null : registration,
        fundedBy: funded,
      ));
    }
    final purchaseByBike = {for (final b in bikes) b.uid: b.purchasePricePaisa};

    // Customers.
    final customers = <CustomerRecord>[
      for (final r in of('customer'))
        () {
          final d = r.data;
          final slimmed = slim(r)!;
          final name = _str(d['fullName']);
          final phone = _str(d['phoneNumber']);
          return CustomerRecord(
            uid: r.uid,
            branchId: r.branchId,
            fullName: name,
            initials: initials(name),
            maskedPhone: maskPhone(phone),
            maskedCnic: _str(slimmed['maskedCnic']),
            phone: phone,
            dateRegistered: _date(d['dateRegistered']),
            searchKeys: [name.toLowerCase(), _digits(phone), _str(slimmed['cnicSearch'])]
                .where((s) => s.isNotEmpty)
                .join(' '),
          );
        }(),
    ];

    // Sales (needed for the contracts' tax).
    final saleByContract = <String, String>{};
    for (final r in of('sale')) {
      final c = r.data['contractUid'];
      if (c is String) saleByContract[c] = r.uid;
    }

    // Contracts.
    final contracts = <ContractRecord>[];
    for (final r in of('contract')) {
      final d = r.data;
      final contractDate = _date(d['contractDate']);
      final firstDue = _date(d['firstDueDate']);
      if (contractDate == null || firstDue == null) continue;
      final total = _int(d['totalAmountPaisa']);
      final down = _int(d['downPaymentPaisa']);
      final months = _int(d['months']);
      final emi = _int(d['monthlyEmiPaisa']);
      final last = (InstallmentCalculator.lastInstallmentFor(
                  loan: (total - down) / 100, monthlyEMI: emi / 100, months: months) *
              100)
          .round();
      final saleUid = saleByContract[r.uid];
      contracts.add(ContractRecord(
        uid: r.uid,
        branchId: r.branchId,
        contractNumber: _number(d['number'], r.uid),
        bikeUid: _str(d['bikeUid']),
        customerUid: _str(d['customerUid']),
        contractDate: contractDate,
        firstDueDate: firstDue,
        cashPricePaisa: _int(d['cashPricePaisa']),
        markupType: _enum(MarkupType.values, d['markupType']) ?? MarkupType.fixed,
        markupPaisa: _int(d['totalMarkupAmountPaisa']),
        totalAmountPaisa: total,
        downPaymentPaisa: down,
        taxPaisa: saleUid == null ? 0 : (liveTaxBySale[saleUid] ?? 0),
        months: months,
        monthlyEmiPaisa: emi,
        lastInstallmentPaisa: last < 0 ? 0 : last,
        totalPaidPaisa: _int(d['totalPaidPaisa']),
        status: _enum(ContractStatusEnum.values, d['status']) ?? ContractStatusEnum.active,
        isWaived: _bool(d['isWaived']),
      ));
    }
    final contractByUid = {for (final c in contracts) c.uid: c};

    final sales = <SaleRecord>[];
    for (final r in of('sale')) {
      final d = r.data;
      final date = _date(d['saleDate']);
      final type = _enum(SaleType.values, d['saleType']);
      if (date == null || type == null) continue;
      final contractUid = d['contractUid'] is String ? d['contractUid'] as String : null;
      final contract = contractUid == null ? null : contractByUid[contractUid];
      final purchase = purchaseByBike[_str(d['bikeUid'])];
      final profit = purchase == null
          ? null
          : SaleProfit.profitPaisa(
              cash: type == SaleType.cash,
              receivedPaisa: _int(d['receivedAmountPaisa']),
              totalPaisa: _int(d['totalAmountPaisa']),
              purchasePaisa: purchase,
              contractCompleted: contract?.status == ContractStatusEnum.completed,
              contractPaidPaisa: contract?.totalPaidPaisa ?? 0,
            );
      sales.add(SaleRecord(
        uid: r.uid,
        branchId: r.branchId,
        invoiceNumber: _number(d['number'], r.uid),
        saleType: type,
        saleDate: date,
        bikeUid: _str(d['bikeUid']),
        customerUid: _str(d['customerUid']),
        netAmountPaisa: _int(d['totalAmountPaisa']),
        receivedPaisa: _int(d['receivedAmountPaisa']),
        taxPaisa: liveTaxBySale[r.uid] ?? 0,
        profitPaisa: profit ?? 0,
        contractUid: contractUid,
        discountPaisa: _int(d['discountAmountPaisa']),
      ));
    }

    final payments = <PaymentRecord>[];
    for (final r in of('payment')) {
      final d = r.data;
      final contractUid = _str(d['contractUid']);
      final date = _date(d['paymentDate']);
      if (!contractByUid.containsKey(contractUid) || date == null) continue;
      payments.add(PaymentRecord(
        uid: r.uid,
        contractUid: contractUid,
        amountPaisa: _int(d['amountPaisa']),
        paymentDate: date,
        method: _str(d['method']),
        isDownPayment: _bool(d['isDownPayment']),
      ));
    }

    // Capital ledger and the expenses' pool split.
    final entries = <LedgerEntry>[];
    final investmentMovements = <InvestmentMovement>[];
    final splitByExpense = <String, Map<InvestmentCategoryEnum, int>>{};
    for (final r in of('investment')) {
      final d = r.data;
      final category = _enum(InvestmentCategoryEnum.values, d['category']);
      if (category == null) continue;
      final entry = LedgerEntry(
        kind: LedgerKind.parse(d['type']),
        category: category,
        amountPaisa: _int(d['amountPaisa']),
        returnPersonalPaisa: _int(d['returnPersonalPaisa']),
        returnPartnershipPaisa: _int(d['returnPartnershipPaisa']),
        returnOtherPaisa: _int(d['returnOtherPaisa']),
        returnLoanPaisa: _int(d['returnLoanPaisa']),
      );
      entries.add(entry);
      final date = _date(d['date']);
      if (date != null) {
        final movement = InvestmentMovement(
          date: date,
          kind: entry.kind,
          category: category,
          amountPaisa: entry.amountPaisa,
          profitPaisa: d['profitAmountPaisa'] is num ? _int(d['profitAmountPaisa']) : null,
          description: _str(d['description']).trim(),
          bikeUid: d['bikeUid'] is String ? d['bikeUid'] as String : null,
          expenseUid: d['expenseUid'] is String ? d['expenseUid'] as String : null,
        );
        investmentMovements.add(movement);
      }
      final expenseUid = d['expenseUid'];
      if (category == InvestmentCategoryEnum.expense && expenseUid is String) {
        splitByExpense[expenseUid] = {
          for (final pool in CapitalPools.order)
            if (entry.returnFor(pool) != 0) pool: entry.returnFor(pool),
        };
      }
    }
    final pools = CapitalLedger.pools(entries: entries, bikeFunding: fundings);
    final poolSummaries = [
      for (final p in pools.entries)
        PoolSummary(
          category: p.key,
          label: _poolLabels[p.key]!.$1,
          subtitle: _poolLabels[p.key]!.$2,
          injectedPaisa: p.value.injectedPaisa,
          withdrawnPaisa: p.value.withdrawnPaisa,
          allocatedPaisa: p.value.allocatedPaisa,
          returnedPaisa: p.value.returnedPaisa,
        ),
    ];

    final expenses = <ExpenseRecord>[];
    for (final r in of('expense')) {
      final d = r.data;
      final date = _date(d['date']);
      if (date == null) continue;
      expenses.add(ExpenseRecord(
        uid: r.uid,
        branchId: r.branchId,
        category: _str(d['category']),
        description: _str(d['description']),
        amountPaisa: _int(d['amountPaisa']),
        date: date,
        withdrawnFrom: splitByExpense[r.uid] ?? const {},
      ));
    }

    final remittances = <TaxRemittanceRecord>[];
    for (final r in of('taxRemittance')) {
      final d = r.data;
      final date = _date(d['date']);
      if (date == null) continue;
      remittances.add(TaxRemittanceRecord(
        uid: r.uid,
        date: date,
        federal: _bool(d['federal']),
        amountPaisa: _int(d['amountPaisa']),
        reference: _str(d['reference']),
      ));
    }

    final showroom = _str(settings?.data['showroomName']).trim();
    return WorkspaceDataset(
      workspaceUid: workspace,
      showroomName: showroom.isEmpty ? 'Showroom' : showroom,
      branchUid: settings?.branchId ?? '',
      branchName: 'Main branch',
      branchCode: '',
      ownerName: _str(settings?.data['ownerName']),
      lastSyncedAt: heartbeat.pcSeenAt ?? DateTime(2000),
      customers: customers,
      bikes: bikes,
      contracts: contracts,
      payments: payments,
      sales: sales,
      expenses: expenses,
      poolSummaries: poolSummaries,
      taxReceipts: taxReceipts,
      taxRemittances: remittances,
      alerts: const [],
      investmentMovements: investmentMovements,
      subscriptionFields: subscription,
      paymentProofState: heartbeat.proofState,
      taxEnabled: _bool(taxConfig?.data['enabled']),
      clock: clock,
    );
  }
}
// Authored by: Moazzam Samoo
