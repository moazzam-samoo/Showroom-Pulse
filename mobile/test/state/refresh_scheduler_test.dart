import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/state/refresh_scheduler.dart';

/// The phone follows the PC on its own: every 30 s while the app is open a
/// cheap check (one read); a full refresh only when the PC sent something.
void main() {
  late List<String> log;
  late bool news;
  late bool active;
  late List<void Function(Timer)> ticks;
  late List<Duration> periods;
  Completer<void>? holdRefresh;

  RefreshScheduler make() => RefreshScheduler(
        hasNews: () async {
          log.add('check');
          return news;
        },
        refresh: () async {
          log.add('refresh');
          await holdRefresh?.future;
        },
        active: () => active,
        periodic: (d, f) {
          periods.add(d);
          ticks.add(f);
          return _FakeTimer();
        },
      );

  setUp(() {
    log = [];
    news = false;
    active = true;
    ticks = [];
    periods = [];
    holdRefresh = null;
  });

  test('every 30 s a check; a full refresh only when the PC sent something new', () async {
    final s = make()..start();
    expect(periods, [const Duration(seconds: 30)]);
    ticks.single(_FakeTimer());
    await pumpEventQueue();
    expect(log, ['check']);

    news = true;
    ticks.single(_FakeTimer());
    await pumpEventQueue();
    expect(log, ['check', 'check', 'refresh']);
    s.stop();
  });

  test('locked or not signed in: no check at all', () async {
    active = false;
    final s = make()..start();
    ticks.single(_FakeTimer());
    await s.check();
    expect(log, isEmpty);
  });

  test('a check while one runs is dropped, not queued', () async {
    news = true;
    holdRefresh = Completer<void>();
    final s = make();
    final first = s.check();
    await pumpEventQueue();
    await s.check();
    expect(log, ['check', 'refresh']);
    holdRefresh!.complete();
    await first;
    await s.check();
    expect(log, ['check', 'refresh', 'check', 'refresh']);
  });

  test('stop cancels the timer (app in the background); start again starts one timer', () {
    final s = make()..start();
    final t = s.timer as _FakeTimer;
    s.stop();
    expect(t.cancelled, isTrue);
    s
      ..start()
      ..start();
    expect(periods.length, 2, reason: 'a second start does not add a second timer');
  });

  test('a failing check or refresh does not stop the timer', () async {
    final s = RefreshScheduler(
      hasNews: () async => throw StateError('boom'),
      refresh: () async {},
      active: () => true,
      periodic: (d, f) {
        ticks.add(f);
        return _FakeTimer();
      },
    )..start();
    await s.check();
    expect(s.timer, isNotNull);
  });
}

class _FakeTimer implements Timer {
  bool cancelled = false;
  @override
  void cancel() => cancelled = true;
  @override
  bool get isActive => !cancelled;
  @override
  int get tick => 0;
}
// Authored by: Moazzam Samoo
