import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/core/utils/sp_formatters.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/features/reports/reports_calculator.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_sync/showroom_sync.dart';

import '../../data/record_samples.dart';

void main() {
  const parity = '../test/fixtures/parity';
  final expected = jsonDecode(File('$parity/expected.json').readAsStringSync())
      as Map<String, dynamic>;
  final records = [
    for (final row
        in jsonDecode(File('$parity/records.json').readAsStringSync()) as List)
      SyncRecord(
          type: row['type'] as String,
          uid: row['uid'] as String,
          branchId: row['branchId'] as String,
          data: (row['data'] as Map).cast<String, Object?>(),
          deleted: row['deleted'] as bool),
  ];
  final clock = FixedClock(DateTime.parse(expected['now'] as String));
  final fixture = RecordMapper.toDataset(records,
      workspace: 'parity', heartbeat: const Heartbeat(), clock: clock);

  for (final (period, range) in [
    ('month', ReportRangeFilter.thisMonth),
    ('allTime', ReportRangeFilter.allTime)
  ]) {
    test('$period report totals and PDF summary match Windows', () {
      final want = expected['reports'][period] as Map<String, dynamic>;
      final summary = ReportsCalculator.compute(fixture, range);
      expect(summary.grossProfitPaisa, want['profitPaisa']);
      expect(summary.expensesPaisa, want['expensesPaisa']);
      expect(summary.netProfitPaisa, want['netPaisa']);
      final rows = ReportsCalculator.summaryRowsFor(
          summary, ReportSectionKind.salesAndProfit);
      expect(rows.first.$2, SpFormatters.formatPkr(want['salesPaisa'] as int));
      final pdf = ReportsCalculator.buildPdfSpec(
          ds: fixture,
          range: range,
          section: ReportSectionKind.salesAndProfit,
          asOf: clock.now());
      expect(pdf.summaryRows.map((row) => row.value),
          [for (final row in rows) row.$2]);
    });
  }

  test(
      'running installments count their received down payment, with zero report profit',
      () {
    final data = RecordMapper.toDataset([
      RecordSamples.bike('bike-1'),
      RecordSamples.contract('c1'),
      RecordSamples.sale('s1',
          type: 'installment',
          contractUid: 'c1',
          total: 20000000,
          received: 5000000),
    ], workspace: 'test', heartbeat: const Heartbeat());
    final summary = ReportsCalculator.compute(data, ReportRangeFilter.today);
    expect(summary.grossProfitPaisa, 0);
    expect(
        ReportsCalculator.summaryRowsFor(
                summary, ReportSectionKind.salesAndProfit)
            .first,
        ('Total sales (1 bike)', 'Rs 50,000'));
    expect(
        summary.buckets.fold<int>(0, (sum, b) => sum + b.salesPaisa), 5000000);
  });

  test('week buckets follow the business clock across a year boundary', () {
    const jan = FixedClock.of(2027, 1, 3, 12);
    final sales = [
      RecordSamples.sale('outside', date: '2026-12-27', received: 10),
      RecordSamples.sale('first', date: '2026-12-28', received: 100),
      RecordSamples.sale('second', date: '2026-12-31', received: 200),
      RecordSamples.sale('third', date: '2027-01-02', received: 300),
      RecordSamples.sale('today', date: '2027-01-03', received: 400),
    ];
    final data = RecordMapper.toDataset(sales,
        workspace: 'test', heartbeat: const Heartbeat(), clock: jan);
    final week = ReportsCalculator.compute(data, ReportRangeFilter.thisWeek);
    expect(week.buckets.map((b) => b.salesPaisa), [100, 200, 300, 400]);
    expect(week.buckets.first.periodLabel, '28–29 Dec 2026');
    expect(week.buckets.last.periodLabel, '03 Jan 2027');
    final today = ReportsCalculator.compute(data, ReportRangeFilter.today);
    expect(today.chartTitleSuffix, '03 Jan 2027');
    final month = ReportsCalculator.compute(data, ReportRangeFilter.thisMonth);
    expect(month.buckets.first.periodLabel, '01–07 Jan 2027');
    expect(month.buckets.fold<int>(0, (sum, b) => sum + b.salesPaisa), 700);
  });

  test(
      'All Time chart shows the last four calendar months, while totals include earlier history',
      () {
    final data = RecordMapper.toDataset([
      RecordSamples.sale('old', date: '2025-12-03', received: 100),
      RecordSamples.sale('year-end', date: '2026-12-03', received: 200),
      RecordSamples.sale('current', date: '2027-01-03', received: 300),
    ],
        workspace: 'test',
        heartbeat: const Heartbeat(),
        clock: const FixedClock.of(2027, 1, 4));
    final summary = ReportsCalculator.compute(data, ReportRangeFilter.allTime);
    expect(summary.buckets.map((b) => b.periodLabel),
        ['Oct 2026', 'Nov 2026', 'Dec 2026', 'Jan 2027']);
    expect(summary.buckets.map((b) => b.salesPaisa), [0, 0, 200, 300]);
    expect(
        ReportsCalculator.summaryRowsFor(
                summary, ReportSectionKind.salesAndProfit)
            .first
            .$2,
        'Rs 6');
  });
}
// Authored by: Moazzam Samoo
