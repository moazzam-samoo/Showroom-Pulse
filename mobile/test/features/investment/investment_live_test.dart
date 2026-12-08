import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/core/utils/sp_formatters.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/fixtures/fixture_ledger_builder.dart';
import 'package:showroom_pulse_mobile/data/pin_store.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/features/home/owner_home_screen.dart';
import 'package:showroom_pulse_mobile/features/investment/investment_screen.dart';
import 'package:showroom_pulse_mobile/features/pdf/pdf_preview_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';
import 'package:showroom_sync/showroom_sync.dart';

import '../../data/record_samples.dart';
import '../../helpers/pump_app.dart';

void main() {
  final beat = Heartbeat(pcSeenAt: AppClock.fixture.now());
  const path = '../test/fixtures/parity';
  final expected = jsonDecode(File('$path/expected.json').readAsStringSync())
      as Map<String, dynamic>;
  final records = [
    for (final r
        in jsonDecode(File('$path/records.json').readAsStringSync()) as List)
      SyncRecord(
          type: r['type'] as String,
          uid: r['uid'] as String,
          branchId: r['branchId'] as String,
          deleted: r['deleted'] as bool,
          data: (r['data'] as Map).cast<String, Object?>()),
  ];

  WorkspaceDataset map(Iterable<SyncRecord> records) => RecordMapper.toDataset([
        for (final record in records)
          if (RecordMapper.slim(record) case final data?)
            SyncRecord(
                type: record.type,
                uid: record.uid,
                branchId: record.branchId,
                deleted: record.deleted,
                data: data),
      ], workspace: 'ws-1', heartbeat: beat);

  late _Source source;
  Future<MockAppController> owner(
      WidgetTester tester, WorkspaceDataset? cache) async {
    late MockAppController controller;
    await tester.runAsync(() async {
      source = _Source(cache);
      final sessions = SessionStore.memory();
      await sessions.setSession(const SavedSession(
          ws: 'ws-1', showroom: 'Parity Motors', phoneName: 'Test phone'));
      controller = MockAppController(
          sessions: sessions,
          pin: PinStore.memory(),
          ownerSourceFor: (_) => source);
      await controller.resumeAtStart();
    });
    addTearDown(controller.dispose);
    return controller;
  }

  Finder metric(String label, int paisa) => find.descendant(
        of: find
            .ancestor(of: find.text(label), matching: find.byType(Row))
            .first,
        matching: find.text(SpFormatters.formatPkr(paisa)),
      );

  testWidgets('each live pool shows all five Windows fixture amounts',
      (tester) async {
    final controller = await owner(tester, map(records));
    await pumpMobileWidget(tester,
        controller: controller, child: const InvestmentScreen());
    final pools = expected['pools'] as Map<String, dynamic>;
    for (final pool in pools.entries) {
      final row = find.byKey(ValueKey('capital-pool-${pool.key}'));
      await tester.scrollUntilVisible(row, 180);
      final balances = pool.value as Map<String, dynamic>;
      for (final (heading, field) in [
        ('Injected', 'injectedPaisa'),
        ('Withdrawn', 'withdrawnPaisa'),
        ('Allocated', 'allocatedPaisa'),
        ('Returned', 'returnedPaisa'),
        ('Available', 'availablePaisa'),
      ]) {
        final label = find.descendant(of: row, matching: find.text(heading));
        expect(label, findsOneWidget);
        final fields =
            find.ancestor(of: label, matching: find.byType(Column)).first;
        expect(
            find.descendant(
                of: fields,
                matching:
                    find.text(SpFormatters.formatPkr(balances[field] as int))),
            findsOneWidget);
      }
    }
  });

  testWidgets(
      'Available Cash on Home and Investment display the same exact amount',
      (tester) async {
    final controller = await owner(tester, map(records));
    final amount = expected['availableCashPaisa'] as int;
    await pumpMobileWidget(tester,
        controller: controller, child: const OwnerHomeScreen());
    expect(find.text(SpFormatters.formatPkr(amount)), findsOneWidget);
    await pumpMobileWidget(tester,
        controller: controller, child: const InvestmentScreen());
    expect(find.text(SpFormatters.formatPkr(amount)), findsWidgets);
  });

  testWidgets(
      'tax totals match the PC fixture even with tax off and old receipts',
      (tester) async {
    final controller = await owner(tester, map(records));
    await pumpMobileWidget(tester,
        controller: controller, child: const InvestmentScreen());
    await tester.scrollUntilVisible(find.text('Tax Liability'), 180);
    final tax = expected['tax'] as Map<String, dynamic>;
    expect(metric('Net Tax Liability', tax['liabilityPaisa'] as int),
        findsOneWidget);
    expect(
        metric('Tax collected (active)',
            (tax['collectedPaisa'] as int) - (tax['cancelledPaisa'] as int)),
        findsOneWidget);
    expect(metric('Remitted to authority', tax['remittedPaisa'] as int),
        findsOneWidget);
  });

  testWidgets(
      'tax off and empty hides the tax section in the screen and PDF preview',
      (tester) async {
    final controller = await owner(tester, map([RecordSamples.settings()]));
    await pumpMobileWidget(tester,
        controller: controller, child: const InvestmentScreen());
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Tax Liability'), findsNothing);
    expect(find.text('Net Tax Liability'), findsNothing);
    expect(find.text('Remitted to authority'), findsNothing);
    await tester.tap(find.text('Download PDF'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final spec =
        tester.widget<PdfPreviewScreen>(find.byType(PdfPreviewScreen)).spec;
    expect(
        spec.sections.any((s) => s.heading.contains('Tax Liability')), isFalse);
  });

  testWidgets(
      'saved amounts survive offline and failed refresh, then a pull updates the totals',
      (tester) async {
    final data = map(records);
    final controller = await owner(tester, data);
    source.next = Offline(data);
    await tester.runAsync(controller.refreshOwner);
    await pumpMobileWidget(tester,
        controller: controller, child: const InvestmentScreen());
    expect(find.textContaining('Offline. Showing saved capital summary'),
        findsOneWidget);
    expect(find.text(SpFormatters.formatPkr(data.totalInvestedPaisa)),
        findsWidgets);

    source.next = Failed('busy', data);
    await tester.runAsync(controller.refreshOwner);
    await tester.pump();
    expect(find.text('Could not refresh. Showing the last saved copy.'),
        findsOneWidget);
    final updated = map([
      ...records,
      RecordSamples.investment('extra', type: 'capitalInjection', amount: 50000)
    ]);
    source.next = Loaded(updated, beat, null);
    await tester.drag(find.byType(ListView), const Offset(0, 420));
    await tester.pumpAndSettle();
    expect(find.text(SpFormatters.formatPkr(data.totalInvestedPaisa + 50000)),
        findsWidgets);
    expect(find.text('Could not refresh. Showing the last saved copy.'),
        findsNothing);
  });
}

class _Source implements WorkspaceSource {
  _Source(this.cache);

  final WorkspaceDataset? cache;
  late WorkspaceLoad next;

  @override
  Future<WorkspaceDataset?> cached() async => cache;

  @override
  Future<bool> hasNews() async => false;

  @override
  Future<WorkspaceLoad> refresh() async => next;
}
// Authored by: Moazzam Samoo
