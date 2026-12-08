import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/fixtures/fixture_ledger_builder.dart';
import 'package:showroom_pulse_mobile/data/pin_store.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/data/sync_status.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';
import 'package:showroom_pulse_mobile/features/home/owner_home_screen.dart';

import 'package:showroom_pulse_mobile/core/theme/sp_colors.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_sync_subtitle.dart';

import '../../helpers/pump_app.dart';

import '../../data/record_samples.dart';

/// Plan Task 4: 11 Owner Home on live data. Every refresh result goes
/// through `SyncStatusResolver` (§B), so the chip, banners and blocked
/// states come from one value.
void main() {
  const session = SavedSession(ws: 'ws-1', showroom: 'Parity Motors', phoneName: 'SM-A175F');
  final now = AppClock.fixture.now();
  final dataset = RecordMapper.toDataset([RecordSamples.settings()],
      workspace: 'ws-1', heartbeat: Heartbeat(pcSeenAt: now), clock: AppClock.fixture);

  late _Source source;

  Future<MockAppController> owner({bool cached = true}) async {
    source = _Source(cached ? dataset : null);
    final sessions = SessionStore.memory();
    await sessions.setSession(session);
    final c = MockAppController(
      sessions: sessions,
      pin: PinStore.memory(),
      ownerSourceFor: (s) => source,
      deleteLogin: () async {},
      signOutLogin: () async {},
      clearCache: () async {},
    );
    await c.resumeAtStart();
    return c;
  }

  Future<MockAppController> after(WorkspaceLoad load, {bool cached = true}) async {
    final c = await owner(cached: cached);
    source.next = load;
    await c.refreshOwner();
    return c;
  }

  group('§B rows on the controller', () {
    test('row 10: a fresh pull is Synced with pcSeenAt as the time', () async {
      final seen = now.subtract(const Duration(minutes: 3));
      final beat = Heartbeat(pcSeenAt: seen, pcCloudOn: true);
      final fresh = RecordMapper.toDataset([RecordSamples.settings()],
          workspace: 'ws-1', heartbeat: beat, clock: AppClock.fixture);
      final c = await after(Loaded(fresh, beat, null));
      expect(c.syncScenario, SyncScenario.synced);
      expect(c.currentWorkspace.lastUpdated, seen);
    });

    test('row 8: pcCloudOn false is Cloud off on PC', () async {
      final c = await after(Loaded(dataset, Heartbeat(pcSeenAt: now, pcCloudOn: false), null));
      expect(c.syncScenario, SyncScenario.cloudTurnedOff);
    });

    test('row 9: pcSeenAt older than 24 h is stale', () async {
      final c = await after(
          Loaded(dataset, Heartbeat(pcSeenAt: now.subtract(const Duration(hours: 25)), pcCloudOn: true), null));
      expect(c.syncScenario, SyncScenario.staleOverOneDay);
    });

    test('row 5: offline with a cache keeps the data', () async {
      final c = await after(Offline(dataset));
      expect(c.syncScenario, SyncScenario.offlineCached);
      expect(c.ownerHasCopy, isTrue);
    });

    test('row 6: a failed pull with a cache is errorRetry and keeps the data', () async {
      final c = await after(Failed('500', dataset));
      expect(c.syncScenario, SyncScenario.errorRetry);
      expect(c.ownerHasCopy, isTrue);
      expect(c.showsCachedData, isTrue);
    });

    test('row 4: offline without a cache is offlineNoCache', () async {
      final c = await after(const Offline(null), cached: false);
      expect(c.syncScenario, SyncScenario.offlineNoCache);
      expect(c.showsCachedData, isFalse);
    });

    test('row 4a: failed without a cache is errorRetry, blocked', () async {
      final c = await after(const Failed('500', null), cached: false);
      expect(c.syncScenario, SyncScenario.errorRetry);
      expect(c.showsCachedData, isFalse);
    });

    test('row 3a: waiting for the PC\'s first complete upload', () async {
      final c = await after(const WaitingFirstUpload(null), cached: false);
      expect(c.syncScenario, SyncScenario.loading);
      expect(c.pcBlock, PcBlock.waitingFirstUpload);
    });

    test('a later Synced pull clears the block', () async {
      final c = await after(const WaitingFirstUpload(null), cached: false);
      source.next = Loaded(dataset, Heartbeat(pcSeenAt: now, pcCloudOn: true), null);
      await c.refreshOwner();
      expect((c.syncScenario, c.pcBlock), (SyncScenario.synced, null));
    });
  });

  group('Recent Activity', () {
    test('recent activity lists sales and payments newest first, max 10', () {
      final ds = RecordMapper.toDataset([
        RecordSamples.settings(),
        RecordSamples.bike('bike-1'),
        RecordSamples.customer('customer-1'),
        RecordSamples.contract('c1'),
        for (var d = 1; d <= 8; d++)
          RecordSamples.sale('s$d', number: d, date: '2026-12-0${d}T11:00:00.000'),
        for (var d = 2; d <= 5; d++)
          RecordSamples.payment('p$d', 'c1', date: '2026-12-0${d}T15:00:00.000'),
        RecordSamples.payment('down', 'c1', date: '2026-12-09T15:00:00.000', down: true),
      ], workspace: 'ws-1', heartbeat: Heartbeat(pcSeenAt: now), clock: AppClock.fixture);

      final items = ds.recentActivity();
      expect(items.map((a) => a.sale?.uid ?? a.payment!.uid).toList(),
          ['s8', 's7', 's6', 'p5', 's5', 'p4', 's4', 'p3', 's3', 'p2']);
      expect(items.first.date, DateTime(2026, 12, 8, 11));
    });

    testWidgets('Home shows an EMI payment row with the customer', (tester) async {
      final ds = RecordMapper.toDataset([
        RecordSamples.settings(),
        RecordSamples.bike('bike-1'),
        RecordSamples.customer('customer-1'),
        RecordSamples.contract('c1'),
        RecordSamples.payment('p1', 'c1', date: '2026-12-10T09:00:00.000'),
      ], workspace: 'ws-1', heartbeat: Heartbeat(pcSeenAt: now), clock: AppClock.fixture);
      late MockAppController c;
      await tester.runAsync(() async => c = await after(Loaded(ds, Heartbeat(pcSeenAt: now, pcCloudOn: true), null)));
      await pumpMobileWidget(tester, controller: c, child: const OwnerHomeScreen());
      await tester.pump();
      await tester.scrollUntilVisible(find.text('EMI received · Ali Raza Khan'), 200);
      expect(find.text('EMI received · Ali Raza Khan'), findsOneWidget);
      expect(find.text('Honda CG125 · Contract #12'), findsOneWidget);
    });
  });

  group('Home chip (§B rows 3–10)', () {
    final stale = now.subtract(const Duration(hours: 25));
    final staleDs = RecordMapper.toDataset([RecordSamples.settings()],
        workspace: 'ws-1', heartbeat: Heartbeat(pcSeenAt: stale), clock: AppClock.fixture);
    final rows = <String, (WorkspaceLoad, bool, String, Color)>{
      'row 10 synced': (Loaded(dataset, Heartbeat(pcSeenAt: now, pcCloudOn: true), null), true,
          'Synced · 10 Dec, 4:12 pm', SpColors.successText),
      'row 8 cloud off': (Loaded(dataset, Heartbeat(pcSeenAt: now, pcCloudOn: false), null), true,
          'Offline · Cloud off on PC', SpColors.warningText),
      'row 9 stale': (Loaded(staleDs, Heartbeat(pcSeenAt: stale, pcCloudOn: true), null), true,
          'Offline · 09 Dec, 3:12 pm', SpColors.warningText),
      'row 5 offline cached': (Offline(dataset), true, 'Offline · 10 Dec, 4:12 pm', SpColors.warningText),
      'row 6 failed cached': (Failed('500', dataset), true, 'Needs attention · Sync failed', SpColors.errorText),
      'row 6 old PC app': (NeedsPcUpdate(dataset), true, 'Needs attention · Update PC app', SpColors.errorText),
      'row 4 no snapshot': (const Offline(null), false, 'Needs attention · No snapshot', SpColors.errorText),
      'row 4a failed': (const Failed('500', null), false, 'Needs attention · Sync failed', SpColors.errorText),
      'row 3a waiting': (const WaitingFirstUpload(null), false, 'Waiting for PC', SpColors.textSecondary),
    };
    for (final row in rows.entries) {
      testWidgets('chip ${row.key}', (tester) async {
        final (load, cached, text, color) = row.value;
        late MockAppController c;
        await tester.runAsync(() async => c = await after(load, cached: cached));
        await pumpMobileWidget(tester, controller: c, child: const OwnerHomeScreen());
        await tester.pump();
        final chip = find.byType(SpSyncSubtitle);
        expect(find.descendant(of: chip, matching: find.textContaining(text)), findsOneWidget);
        expect(tester.widget<Icon>(find.descendant(of: chip, matching: find.byType(Icon))).color, color);
      });
    }

    testWidgets('waiting for the PC\'s first complete upload shows the waiting screen with Check Again',
        (tester) async {
      late MockAppController c;
      await tester.runAsync(() async => c = await after(const WaitingFirstUpload(null), cached: false));
      await pumpMobileWidget(tester, controller: c, child: const OwnerHomeScreen());
      await tester.pump();
      expect(find.text('Waiting for your PC'), findsOneWidget);
      expect(find.text('Check Again'), findsOneWidget);
    });

    testWidgets('pull-to-refresh calls refresh once even when pulled twice', (tester) async {
      late MockAppController c;
      await tester.runAsync(() async => c = await after(Loaded(dataset, Heartbeat(pcSeenAt: now, pcCloudOn: true), null)));
      source.hold = Completer<void>();
      source.calls = 0;
      final first = c.pullToRefresh();
      final second = c.pullToRefresh();
      await pumpMobileWidget(tester, controller: c, child: const OwnerHomeScreen());
      await tester.pump();
      expect(find.text('Refreshing Parity Motors snapshot...'), findsOneWidget);
      await tester.runAsync(() async {
        source.hold!.complete();
        await Future.wait([first, second]);
      });
      expect(source.calls, 1);
    });
  });
}

class _Source implements WorkspaceSource {
  _Source(this.cache);
  WorkspaceDataset? cache;
  WorkspaceLoad? next;

  @override
  Future<WorkspaceDataset?> cached() async => cache;

  Completer<void>? hold;
  var calls = 0;

  @override
  Future<WorkspaceLoad> refresh() async {
    calls++;
    await hold?.future;
    final n = next!;
    if (n is Loaded) cache = n.dataset;
    return n;
  }

  @override
  Future<bool> hasNews() async => false;
}
// Authored by: Moazzam Samoo
