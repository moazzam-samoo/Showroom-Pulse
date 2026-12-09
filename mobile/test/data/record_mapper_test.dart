import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_domain/showroom_domain.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/fixtures/fixture_ledger_builder.dart';
import 'package:showroom_pulse_mobile/data/models/bike_record.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_sync/showroom_sync.dart';

import 'record_samples.dart';

typedef R = RecordSamples;

/// Record → screen field map (plan §C) and the privacy whitelist (§E).
void main() {
  final clock = FixedClock(DateTime(2026, 12, 10, 18));
  final heartbeat = Heartbeat(pcSeenAt: DateTime(2026, 12, 10, 17, 55));

  WorkspaceDataset map(List<SyncRecord> records) =>
      RecordMapper.toDataset(records, workspace: 'ws-1', heartbeat: heartbeat, clock: clock);

  test('maps bike maker and variant', () {
    final ds = map([R.bike('bike-1', maker: 'Honda', variant: 'CG125')]);
    final bike = ds.bikes.single;
    expect(bike.maker, 'Honda');
    expect(bike.variant, 'CG125');
    expect(bike.displayName, 'Honda CG125');
    expect(bike.purchasePricePaisa, 25000000);
    expect(bike.status, BikeStatus.available);
  });

  test('bikes with an unknown status or condition are skipped', () {
    final ds = map([R.bike('bike-1', status: 'stolen'), R.bike('bike-2', condition: 'broken'), R.bike('bike-3')]);
    expect(ds.bikes.map((b) => b.uid), ['bike-3']);
  });

  test('masks phone as 0300-•••4567 and keeps the full phone for Call', () {
    final c = map([R.customer('customer-1', phone: '0300-1234567')]).customers.single;
    expect(c.maskedPhone, '0300-•••4567');
    expect(c.phone, '0300-1234567');
  });

  test('masks CNIC as 35202-•••••••-1 and drops the full CNIC', () {
    final slim = RecordMapper.slim(R.customer('customer-1', cnic: '35202-1234567-1'))!;
    expect(jsonEncode(slim), isNot(contains('35202-1234567-1')));
    expect(jsonEncode(slim), isNot(contains('3520212345671')));
    expect(slim.containsKey('cnicNumber'), isFalse);
    final c = map([R.customer('customer-1', cnic: '35202-1234567-1')]).customers.single;
    expect(c.maskedCnic, '35202-•••••••-1');
    expect(c.searchKeys, contains('352021'));
  });

  test('initials from the first two words', () {
    final ds = map([
      R.customer('customer-1', name: 'ali raza khan'),
      R.customer('customer-2', name: 'Sana'),
      R.customer('customer-3', name: '  '),
    ]);
    expect(ds.customers.map((c) => c.initials), ['AR', 'S', '?']);
  });

  test('customer keeps dateRegistered', () {
    final c = map([R.customer('customer-1', registered: '2026-10-05T12:00:00.000')]).customers.single;
    expect(c.dateRegistered, DateTime(2026, 10, 5, 12));
  });

  test('contract number from number', () {
    final ds = map([
      R.contract('contract-abcdef123', number: 12),
      R.contract('contract-xyz', number: null),
    ]);
    expect(ds.contracts.map((c) => c.contractNumber), ['#12', 'contra']);
  });

  test('last installment from showroom_domain', () {
    final c = map([R.contract('contract-1', total: 20000000, down: 5000000, emi: 2510000, months: 6)])
        .contracts
        .single;
    final expected = (InstallmentCalculator.lastInstallmentFor(loan: 150000, monthlyEMI: 25100, months: 6) * 100)
        .round();
    expect(c.lastInstallmentPaisa, expected);
    expect(c.lastInstallmentPaisa, 2450000);
  });

  test('remaining is total less paid, and 0 when completed or waived', () {
    final ds = map([
      R.contract('contract-1', total: 20000000, paid: 10000000),
      R.contract('contract-2', total: 20000000, paid: 10000000, status: 'completed', waived: true),
    ]);
    expect(ds.contracts.map((c) => c.remainingPaisa), [10000000, 0]);
  });

  test('contract tax from its live tax record; a cancelled one gives 0', () {
    final ds = map([
      R.contract('contract-1'),
      R.contract('contract-2'),
      R.sale('sale-1', type: 'installment', contractUid: 'contract-1'),
      R.sale('sale-2', type: 'installment', contractUid: 'contract-2'),
      R.taxRecord('tax-1', 'sale-1', tax: 300000),
      R.taxRecord('tax-2', 'sale-2', tax: 400000, cancelledAt: '2026-12-11T09:00:00.000', reason: 'Returned'),
    ]);
    expect(ds.contractByUid('contract-1')!.taxPaisa, 300000);
    expect(ds.contractByUid('contract-2')!.taxPaisa, 0);
    expect(ds.sales.firstWhere((s) => s.uid == 'sale-1').taxPaisa, 300000);
  });

  test('tax receipt reads issuedAt and cancellationReason', () {
    final ds = map([
      R.taxRecord('tax-2', 'sale-2', tax: 400000, cancelledAt: '2026-12-11T09:00:00.000', reason: 'Returned'),
    ]);
    final receipt = ds.taxReceipts.single;
    expect(receipt.date, DateTime(2026, 12, 10, 11));
    expect(receipt.cancelledAt, DateTime(2026, 12, 11, 9));
    expect(receipt.cancelReason, 'Returned');
    expect(receipt.isCancelled, isTrue);
  });

  test('expense withdrawnFrom from the return*Paisa fields of its ledger row', () {
    final ds = map([
      R.expense('expense-1', amount: 9000000),
      R.expense('expense-old', amount: 100000),
      R.investment('investment-9',
          type: 'withdrawal', category: 'expense', amount: 9000000, expenseUid: 'expense-1',
          personal: 8000000, partnership: 1000000),
    ]);
    final e = ds.expenses.firstWhere((e) => e.uid == 'expense-1');
    expect(e.withdrawnFrom, {
      InvestmentCategoryEnum.personalCapital: 8000000,
      InvestmentCategoryEnum.partnership: 1000000,
    });
    expect(ds.expenses.firstWhere((e) => e.uid == 'expense-old').withdrawnFrom, isEmpty);
  });

  test("today's sales counts installment down payments", () {
    final ds = map([
      R.bike('bike-1'),
      R.bike('bike-2'),
      R.contract('contract-1', bikeUid: 'bike-2'),
      R.sale('sale-1', received: 29000000),
      R.sale('sale-2', type: 'installment', bikeUid: 'bike-2', contractUid: 'contract-1', received: 5000000),
      R.sale('sale-old', date: '2026-12-09T11:00:00.000', received: 100),
    ]);
    expect(ds.todaySalesCount, 2);
    expect(ds.todaySalesPaisa, 29000000 + 5000000);
  });

  test('invoice number from number, profit by the Reports rule', () {
    final ds = map([R.bike('bike-1', purchase: 25000000), R.sale('sale-1', number: 34, received: 29000000)]);
    final s = ds.sales.single;
    expect(s.invoiceNumber, '#34');
    expect(s.netAmountPaisa, 30000000);
    expect(s.receivedPaisa, 29000000);
    expect(s.profitPaisa, 4000000);
  });

  test('a tombstone removes the row', () {
    final ds = map([
      R.bike('bike-1'),
      R.bike('bike-2'),
      R.rec('bike', 'bike-2', {}, deleted: true),
    ]);
    expect(ds.bikes.map((b) => b.uid), ['bike-1']);
  });

  test('mapper skips unknown types and tolerates nulls', () {
    final ds = map([
      R.rec('hovercraft', 'h-1', {'speed': 9}),
      R.rec('bike', 'bike-null', {'maker': null, 'status': 'available', 'condition': 'newBike'}),
      R.rec('contract', 'contract-null', {'totalAmountPaisa': null}),
      R.rec('customer', 'customer-null', {'fullName': null, 'phoneNumber': null, 'cnicNumber': null}),
      R.rec('settings', 'settings-1', {'showroomName': null}),
    ]);
    expect(ds.bikes.single.maker, '');
    expect(ds.contracts, isEmpty, reason: 'a contract without its dates cannot be scheduled');
    expect(ds.customers.single.maskedPhone, '');
    expect(ds.showroomName, 'Showroom');
  });

  test('settings, branch and sync time', () {
    final ds = map([R.settings()]);
    expect(ds.showroomName, 'Parity Motors');
    expect(ds.ownerName, 'Parity Owner');
    expect(ds.branchName, 'Main branch');
    expect(ds.branchUid, 'branch-main');
    expect(ds.workspaceUid, 'ws-1');
    expect(ds.lastSyncedAt, DateTime(2026, 12, 10, 17, 55));
    expect(ds.taxEnabled, isFalse);
    expect(map([R.rec('taxConfig', 't', {'enabled': true, 'strn': '3277876543210'})]).taxEnabled, isTrue);
  });

  test('slim drops witness, supplier and batch, keeps only enabled from taxConfig, '
      'and drops every non-whitelisted field', () {
    expect(RecordMapper.slim(R.rec('witness', 'w', {'cnicNumber': '1'})), isNull);
    expect(RecordMapper.slim(R.rec('supplier', 's', {'cnic': '1'})), isNull);
    expect(RecordMapper.slim(R.rec('batch', 'b', {'totalUnits': 1})), isNull);
    expect(
        RecordMapper.slim(R.rec('taxConfig', 't', {
          'enabled': true,
          'strn': '3277876543210',
          'mode': 'addOn',
          'rules': [],
        })),
        {'enabled': true});

    final all = [
      R.settings(),
      R.bike('bike-1'),
      R.customer('customer-1'),
      R.contract('contract-1'),
      R.sale('sale-1'),
      R.payment('payment-1', 'contract-1'),
      R.taxRecord('tax-1', 'sale-1'),
      R.expense('expense-1'),
      R.investment('investment-1', type: 'capitalInjection', amount: 100),
    ];
    final cached = jsonEncode([for (final rec in all) RecordMapper.slim(rec)]);
    for (final banned in [
      'cnicNumber',
      'address',
      'fatherName',
      'purchaserCnic',
      'purchaserName',
      'purchaserPhone',
      'alternativePhone',
      'strn',
      'notes',
      'collectorName',
      'showroomAddress',
      '35202-1234567-1',
    ]) {
      expect(cached, isNot(contains(banned)), reason: banned);
    }
  });

  test('a slim record maps to the same dataset as the full one', () {
    final full = [
      R.settings(),
      R.bike('bike-1'),
      R.customer('customer-1'),
      R.contract('contract-1'),
      R.sale('sale-1', type: 'installment', contractUid: 'contract-1'),
      R.payment('payment-1', 'contract-1'),
      R.taxRecord('tax-1', 'sale-1'),
    ];
    final slim = [
      for (final rec in full)
        SyncRecord(type: rec.type, uid: rec.uid, branchId: rec.branchId, data: RecordMapper.slim(rec)!),
    ];
    final a = map(full), b = map(slim);
    expect(b.customers.single.maskedCnic, a.customers.single.maskedCnic);
    expect(b.customers.single.searchKeys, a.customers.single.searchKeys);
    expect(b.contracts.single.taxPaisa, a.contracts.single.taxPaisa);
    expect(b.payments.single.amountPaisa, a.payments.single.amountPaisa);
    expect(b.bikes.single.displayName, a.bikes.single.displayName);
  });

  test('payments of a missing contract are skipped', () {
    final ds = map([R.contract('contract-1'), R.payment('p1', 'contract-1'), R.payment('p2', 'contract-gone')]);
    expect(ds.payments.map((p) => p.uid), ['p1']);
  });

  test('investment keeps description and bikeUid while still dropping banned fields', () {
    final rec = R.rec('investment', 'inv-1', {
      'type': 'bikePurchase',
      'category': 'personalCapital',
      'amountPaisa': 15000000,
      'profitAmountPaisa': 0,
      'date': '2026-12-08T10:00:00.000',
      'description': 'Honda CD70 Red stock',
      'bikeUid': 'bike-1',
      'expenseUid': 'exp-1',
      'notes': 'secret',
      'cnicNumber': '35202-1234567-1',
    });
    final slim = RecordMapper.slim(rec)!;
    expect(slim['description'], 'Honda CD70 Red stock');
    expect(slim['bikeUid'], 'bike-1');
    expect(slim['expenseUid'], 'exp-1');
    expect(slim.containsKey('notes'), isFalse);
    expect(slim.containsKey('cnicNumber'), isFalse);

    final movement = map([rec]).investmentMovements.single;
    expect(movement.description, 'Honda CD70 Red stock');
    expect(movement.bikeUid, 'bike-1');
    expect(movement.expenseUid, 'exp-1');
  });
}
// Authored by: Moazzam Samoo
