import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/fixtures/fixture_ledger_builder.dart';
import 'package:showroom_pulse_mobile/data/pin_store.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

import '../data/record_samples.dart';

/// The owner's phone follows the PC by itself while it is open (owner's
/// request on 2026-12-07): a sale on the PC shows on the phone without a
/// pull-to-refresh.
void main() {
  const session = SavedSession(ws: 'ws-1', showroom: 'Parity Motors', phoneName: 'SM-A175F');
  WorkspaceDataset data(String showroom) => RecordMapper.toDataset([
        RecordSamples.settings(),
      ], workspace: 'ws-1', heartbeat: const Heartbeat(), clock: AppClock.fixture);

  late _Source source;
  late List<void Function(Timer)> ticks;
  late List<_Timer> timers;
  late Duration uptime;

  setUp(() {
    source = _Source(data('Parity Motors'));
    ticks = [];
    timers = [];
    uptime = Duration.zero;
  });

  Future<MockAppController> unlocked() async {
    final sessions = SessionStore.memory();
    await sessions.setSession(session);
    final pin = PinStore.memory();
    await pin.save('4821');
    final c = MockAppController(
      sessions: sessions,
      pin: pin,
      ownerSourceFor: (_) => source,
      uptime: () => uptime,
      refreshTimer: (d, f) {
        expect(d, const Duration(seconds: 30));
        ticks.add(f);
        final t = _Timer();
        timers.add(t);
        return t;
      },
    );
    await c.resumeAtStart();
    c.autoRefresh.start();
    expect(c.isLocked, isTrue);
    return c;
  }

  Future<void> tick() async {
    ticks.last(_Timer());
    await pumpEventQueue();
  }

  test('locked: nothing is read; unlocking checks at once', () async {
    final c = await unlocked();
    await tick();
    expect(source.checks, 0, reason: 'locked: no reads');
    expect(await c.unlockWithPin('4821'), isTrue);
    await pumpEventQueue();
    expect(source.checks, 1);
  });

  test('the PC sent a sale: the next tick refreshes Home without a pull', () async {
    final c = await unlocked();
    await c.unlockWithPin('4821');
    await pumpEventQueue();
    expect(source.refreshes, 0, reason: 'nothing new: only the cheap check');

    source.news = true;
    await tick();
    expect((source.checks, source.refreshes), (2, 1));
    expect(c.ownerHasCopy, isTrue);
  });

  test('in the background the timer stops; back in the app it checks at once and runs again', () async {
    final c = await unlocked();
    await c.unlockWithPin('4821');
    await pumpEventQueue();
    c.handleAppPaused();
    expect(timers.last.cancelled, isTrue);
    uptime = const Duration(seconds: 20); // under a minute: stays unlocked
    c.handleAppResumed();
    await pumpEventQueue();
    expect(source.checks, 2);
    expect(timers.where((t) => !t.cancelled), hasLength(1));
  });

  test('back after a minute away: locked, so no check until the PIN', () async {
    final c = await unlocked();
    await c.unlockWithPin('4821');
    await pumpEventQueue();
    c.handleAppPaused();
    uptime = const Duration(minutes: 2);
    c.handleAppResumed();
    await pumpEventQueue();
    expect((c.isLocked, source.checks), (true, 1));
  });

  test('a pull while the auto refresh runs does not start a second refresh', () async {
    final c = await unlocked();
    await c.unlockWithPin('4821');
    await pumpEventQueue();
    source
      ..news = true
      ..hold = Completer<void>();
    final auto = c.autoRefresh.check();
    await pumpEventQueue();
    final pull = c.pullToRefresh();
    await pumpEventQueue();
    source.hold!.complete();
    await Future.wait([auto, pull]);
    expect(source.refreshes, 1);
  });
}

class _Source implements WorkspaceSource {
  _Source(this.cache);
  WorkspaceDataset cache;
  bool news = false;
  int checks = 0;
  int refreshes = 0;
  Completer<void>? hold;

  @override
  Future<WorkspaceDataset?> cached() async => cache;

  @override
  Future<bool> hasNews() async {
    checks++;
    return news;
  }

  @override
  Future<WorkspaceLoad> refresh() async {
    refreshes++;
    await hold?.future;
    news = false;
    return Loaded(cache, const Heartbeat(), null);
  }
}

class _Timer implements Timer {
  bool cancelled = false;
  @override
  void cancel() => cancelled = true;
  @override
  bool get isActive => !cancelled;
  @override
  int get tick => 0;
}
// Authored by: Moazzam Samoo
