import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_status_badge.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_sync_subtitle.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/fixtures/fixture_ledger_builder.dart';
import 'package:showroom_pulse_mobile/data/pin_store.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/features/installments/contract_detail_screen.dart';
import 'package:showroom_pulse_mobile/features/installments/installments_screen.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';
import 'package:showroom_sync/showroom_sync.dart';

import '../../data/record_samples.dart';
import '../../helpers/pump_app.dart';

void main() {
  final heartbeat = Heartbeat(pcSeenAt: AppClock.fixture.now());
  final overdue =
      RecordSamples.contract('overdue', number: 74, firstDueDate: '2026-12-05');
  final due = RecordSamples.contract('today', firstDueDate: '2026-12-10');
  final upcoming =
      RecordSamples.contract('upcoming', firstDueDate: '2026-12-14');
  final waived = RecordSamples.contract('waived', waived: true);
  final down =
      RecordSamples.payment('down', 'overdue', date: '2026-10-05', down: true);

  WorkspaceDataset map(List<SyncRecord> records) => RecordMapper.toDataset(
        [RecordSamples.settings(), ...records],
        workspace: 'ws-1',
        heartbeat: heartbeat,
      );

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

  testWidgets(
      'live pill counts exclude waived plans and show the overdue day count and missing links',
      (tester) async {
    final controller =
        await owner(tester, map([overdue, due, upcoming, waived]));
    controller.setInstallmentFilter(InstallmentFilter.overdue);
    await pumpMobileWidget(tester,
        controller: controller, child: const InstallmentsScreen());

    for (final label in [
      'Today (1)',
      'Overdue (1)',
      'This Week (2)',
      'All (3)'
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Overdue 5d'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(
        find.textContaining('— · Main branch · 05 Dec 2026'), findsOneWidget);
  });

  testWidgets(
      'installment status chips use dark fills with readable white text',
      (tester) async {
    final controller =
        await owner(tester, map([overdue, due, upcoming, waived]));
    controller.setInstallmentFilter(InstallmentFilter.overdue);
    await pumpMobileWidget(tester,
        controller: controller, child: const InstallmentsScreen());

    void expectChip(String label, Color fill) {
      final badge = find.widgetWithText(SpStatusBadge, label);
      final inside = find.descendant(of: badge, matching: find.text(label));
      expect(tester.widget<Text>(inside).style?.color, Colors.white);
      final box =
          find.descendant(of: badge, matching: find.byType(Container)).first;
      expect((tester.widget<Container>(box).decoration! as BoxDecoration).color,
          fill);
    }

    expectChip('Overdue 5d', const Color(0xFF991B1B));
    await pumpMobileWidget(tester,
        controller: controller,
        child: const ContractDetailScreen(contractUid: 'waived'));
    expectChip('Completed', const Color(0xFF166534));
  });

  testWidgets(
      'pull refresh updates list counts and retains the selected filter',
      (tester) async {
    final controller = await owner(tester, map([overdue]));
    controller.setInstallmentFilter(InstallmentFilter.overdue);
    await pumpMobileWidget(tester,
        controller: controller, child: const InstallmentsScreen());
    expect(find.text('Overdue (1)'), findsOneWidget);

    final paid = RecordSamples.rec(
        'contract', overdue.uid, {...overdue.data, 'totalPaidPaisa': 7500000});
    source.next = Loaded(map([paid]), heartbeat, null);
    await tester.drag(find.byType(ListView), const Offset(0, 420));
    await tester.pumpAndSettle();
    expect(source.refreshes, 1);
    expect(find.text('Overdue (0)'), findsOneWidget);
    expect(find.text('No contracts in this filter'), findsOneWidget);
    expect(controller.currentWorkspace.installmentFilter,
        InstallmentFilter.overdue);
  });

  testWidgets(
      'pull on Contract Detail shows the PC number, revised balance, next slot and newest payment first',
      (tester) async {
    final controller = await owner(tester, map([overdue, down]));
    await pumpMobileWidget(tester,
        controller: controller,
        child: const ContractDetailScreen(contractUid: 'overdue'));
    expect(find.text('Contract #74'), findsOneWidget);
    expect(find.text('Rs 1,50,000'), findsOneWidget);
    expect(find.byType(SpSyncSubtitle), findsOneWidget);

    final paid = RecordSamples.rec(
        'contract', overdue.uid, {...overdue.data, 'totalPaidPaisa': 7500000});
    source.next = Loaded(
        map([
          paid,
          down,
          RecordSamples.payment('today-payment', 'overdue',
              date: '2026-12-10', amount: 2500000),
        ]),
        heartbeat,
        null);
    await tester.drag(find.byType(ListView), const Offset(0, 420));
    await tester.pumpAndSettle();
    expect(source.refreshes, 1);
    expect(find.text('Rs 1,25,000'), findsOneWidget);
    expect(find.text('05 Jan 2027'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Payment History'), 300);
    await tester.scrollUntilVisible(find.text('Down Payment'), 230);
    expect(tester.getTopLeft(find.text('Installment Payment')).dy,
        lessThan(tester.getTopLeft(find.text('Down Payment')).dy));
  });

  testWidgets('saved contract stays available offline or when sync fails',
      (tester) async {
    final data = map([overdue]);
    final controller = await owner(tester, data);
    source.next = Offline(data);
    await tester.runAsync(controller.refreshOwner);
    await pumpMobileWidget(tester,
        controller: controller,
        child: const ContractDetailScreen(contractUid: 'overdue'));
    expect(find.textContaining('Offline cached'), findsOneWidget);
    expect(find.text('Rs 1,50,000'), findsOneWidget);

    source.next = Failed('busy', data);
    await tester.runAsync(controller.refreshOwner);
    await tester.pump();
    expect(find.text('Could not refresh. Showing the last saved copy.'),
        findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Rs 1,50,000'), findsOneWidget);
  });

  testWidgets(
      'no saved contract shows offline and waiting for first upload states',
      (tester) async {
    final controller = await owner(tester, null);
    source.next = const Offline(null);
    await tester.runAsync(controller.refreshOwner);
    await pumpMobileWidget(tester,
        controller: controller,
        child: const ContractDetailScreen(contractUid: 'overdue'));
    expect(find.text('Offline: No saved data'), findsOneWidget);
    expect(find.text('Verified Remaining Balance'), findsNothing);

    source.next = const WaitingFirstUpload(null);
    await tester.runAsync(controller.refreshOwner);
    await tester.pump();
    expect(find.text('Waiting for your PC'), findsOneWidget);
    expect(find.text('Check Again'), findsOneWidget);
  });

  test(
      'a waived contract has zero balance and no due date even with an older status',
      () {
    final contract = map([waived]).contracts.single;
    final now = AppClock.fixture.now();
    expect(contract.remainingPaisa, 0);
    expect(contract.nextDueDate(now), isNull);
    expect(contract.buildSchedule(now).any((slot) => slot.isOverdue), isFalse);
  });
}

class _Source implements WorkspaceSource {
  _Source(this.cache);

  final WorkspaceDataset? cache;
  late WorkspaceLoad next;
  int refreshes = 0;

  @override
  Future<WorkspaceDataset?> cached() async => cache;

  @override
  Future<bool> hasNews() async => false;

  @override
  Future<WorkspaceLoad> refresh() async {
    refreshes++;
    return next;
  }
}
// Authored by: Moazzam Samoo
