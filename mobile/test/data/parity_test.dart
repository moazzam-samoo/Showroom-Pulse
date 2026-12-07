import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_domain/showroom_domain.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/models/sale_record.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_sync/showroom_sync.dart';

/// The phone shows the PC's figures paisa by paisa.
///
/// `test/fixtures/parity/` (repo root) is written by the Windows test
/// `parity_fixture_test.dart` from a real showroom made with the PC's own
/// services: `records.json` is what the PC publishes, `expected.json` the
/// figures the PC shows. Each figure gets its own `expect`.
void main() {
  final dir = '../test/fixtures/parity';
  final records = [
    for (final r in jsonDecode(File('$dir/records.json').readAsStringSync()) as List)
      SyncRecord(
        type: r['type'] as String,
        uid: r['uid'] as String,
        branchId: r['branchId'] as String,
        deleted: r['deleted'] as bool,
        data: (r['data'] as Map).cast<String, Object?>(),
      ),
  ];
  final expected = jsonDecode(File('$dir/expected.json').readAsStringSync()) as Map<String, dynamic>;
  final now = DateTime.parse(expected['now'] as String);
  final clock = FixedClock(now);

  // The phone keeps only slim records (§E): map those, as the app does.
  final slim = [
    for (final r in records)
      if (RecordMapper.slim(r) case final data?)
        SyncRecord(type: r.type, uid: r.uid, branchId: r.branchId, data: data, deleted: r.deleted),
  ];
  final ds = RecordMapper.toDataset(slim, workspace: 'ws-parity', heartbeat: Heartbeat(pcSeenAt: now), clock: clock);

  bool inMonth(DateTime d) => d.year == now.year && d.month == now.month;
  int received(Iterable<SaleRecord> sales) => sales.fold(0, (s, e) => s + e.receivedPaisa);
  int profit(Iterable<SaleRecord> sales) => sales.fold(0, (s, e) => s + e.profitPaisa);
  int expenses(bool Function(DateTime) when) =>
      ds.expenses.where((e) => when(e.date)).fold(0, (s, e) => s + e.amountPaisa);

  group('every figure in expected.json equals the mapper\'s dataset', () {
    final dash = expected['dashboard'] as Map<String, dynamic>;
    test('Dashboard: today\'s sales', () => expect(ds.todaySalesPaisa, dash['todaySalesPaisa']));
    test('Dashboard: this month\'s sales', () => expect(ds.thisMonthSalesPaisa, dash['monthSalesPaisa']));
    test('Dashboard: pending installments',
        () => expect(ds.totalVerifiedRemainingPaisa, dash['pendingInstallmentsPaisa']));
    test('Dashboard: overdue contracts', () => expect(ds.contractsOverdue.length, dash['overdueCount']));
    test('Dashboard: active contracts', () => expect(ds.activeContracts.length, dash['activeContracts']));
    test('Available cash', () => expect(ds.availableCashPaisa, expected['availableCashPaisa']));

    final pools = expected['pools'] as Map<String, dynamic>;
    for (final entry in pools.entries) {
      final want = entry.value as Map<String, dynamic>;
      final category = InvestmentCategoryEnum.values.byName(entry.key);
      final have = ds.poolSummaries.singleWhere((p) => p.category == category);
      test('Pool ${entry.key}: injected', () => expect(have.injectedPaisa, want['injectedPaisa']));
      test('Pool ${entry.key}: withdrawn', () => expect(have.withdrawnPaisa, want['withdrawnPaisa']));
      test('Pool ${entry.key}: allocated', () => expect(have.allocatedPaisa, want['allocatedPaisa']));
      test('Pool ${entry.key}: returned', () => expect(have.returnedPaisa, want['returnedPaisa']));
      test('Pool ${entry.key}: available', () => expect(have.availablePaisa, want['availablePaisa']));
    }

    final contracts = expected['contracts'] as Map<String, dynamic>;
    for (final entry in contracts.entries) {
      final want = entry.value as Map<String, dynamic>;
      final have = ds.contractByUid(entry.key);
      test('Contract ${entry.key}: status', () => expect(have!.derivedStatus(now).name, want['status']));
      test('Contract ${entry.key}: remaining', () => expect(have!.remainingPaisa, want['remainingPaisa']));
      test('Contract ${entry.key}: next due date', () {
        final next = have!.derivedStatus(now) == ContractStatusEnum.completed ? null : have.nextDueDate(now);
        expect(next?.toIso8601String(), want['nextDueDate']);
      });
    }

    final reports = expected['reports'] as Map<String, dynamic>;
    final month = reports['month'] as Map<String, dynamic>;
    final monthSales = ds.sales.where((s) => inMonth(s.saleDate));
    test('Reports this month: sales', () => expect(received(monthSales), month['salesPaisa']));
    test('Reports this month: profit', () => expect(ds.thisMonthGrossProfitPaisa, month['profitPaisa']));
    test('Reports this month: profit (sum)', () => expect(profit(monthSales), month['profitPaisa']));
    test('Reports this month: expenses', () => expect(ds.thisMonthExpensesPaisa, month['expensesPaisa']));
    test('Reports this month: expenses (sum)', () => expect(expenses(inMonth), month['expensesPaisa']));
    test('Reports this month: net', () => expect(ds.thisMonthNetProfitPaisa, month['netPaisa']));
    final all = reports['allTime'] as Map<String, dynamic>;
    test('Reports all time: sales', () => expect(received(ds.sales), all['salesPaisa']));
    test('Reports all time: profit', () => expect(profit(ds.sales), all['profitPaisa']));
    test('Reports all time: expenses', () => expect(expenses((_) => true), all['expensesPaisa']));
    test('Reports all time: net',
        () => expect(profit(ds.sales) - expenses((_) => true), all['netPaisa']));

    final tax = expected['tax'] as Map<String, dynamic>;
    test('Tax collected', () => expect(ds.activeTaxCollectedPaisa + ds.cancelledTaxPaisa, tax['collectedPaisa']));
    test('Tax cancelled', () => expect(ds.cancelledTaxPaisa, tax['cancelledPaisa']));
    test('Tax remitted', () => expect(ds.totalRemittancesPaisa, tax['remittedPaisa']));
    test('Tax liability', () => expect(ds.netTaxLiabilityPaisa, tax['liabilityPaisa']));
  });
}
// Authored by: Moazzam Samoo
