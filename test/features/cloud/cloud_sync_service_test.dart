import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_sync_service.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

/// The sync indicator (plan §4.6): Synced, Offline, Needs attention.
void main() {
  late List<Object> next; // PublishRun or an exception, one per run
  late List<String> published;
  late CloudSyncService s;
  late int released;

  CloudSyncService make() => CloudSyncService(
        publish: (ws) async {
          published.add(ws);
          final n = next.removeAt(0);
          if (n is Exception) throw n;
          return n as PublishRun;
        },
        every: null,
        clock: () => DateTime(2026, 12, 6, 15, 30),
        releaseHold: () async => released++,
      );

  Future<void> connect() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(CloudAccount.workspaceKey, 'ws-1');
    await prefs.setString(CloudAccount.uploadApprovedKey, 'ws-1');
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    next = [];
    published = [];
    released = 0;
    s = make();
  });

  test('not online: the indicator is hidden and nothing is sent', () async {
    await s.syncNow();
    expect(s.state.value, SyncIndicatorState.hidden);
    expect(published, isEmpty);
  });

  test('approved but the first upload not checked yet: still hidden', () async {
    (await SharedPreferences.getInstance()).setString(CloudAccount.workspaceKey, 'ws-1');
    await s.syncNow();
    expect(s.state.value, SyncIndicatorState.hidden);
  });

  test('connected: publishes to the workspace and shows Synced with the time', () async {
    await connect();
    next.add(const PublishRun(published: 3, status: PublishStatus.synced));
    await s.syncNow();
    expect(published, ['ws-1']);
    expect(s.state.value, SyncIndicatorState.synced);
    expect(s.lastSynced.value, DateTime(2026, 12, 6, 15, 30));
    expect(s.label, 'Synced');
  });

  test('no internet: Offline, with words that nothing is lost', () async {
    await connect();
    next
      ..add(const PublishRun(status: PublishStatus.offline))
      ..add(const SyncNetworkException('down'));
    await s.syncNow();
    expect(s.state.value, SyncIndicatorState.offline);
    expect(s.message.value, contains('safe'));
    await s.syncNow();
    expect(s.state.value, SyncIndicatorState.offline);
  });

  test('the cloud was busy: not an owner problem, tried again later', () async {
    await connect();
    next.add(const PublishRun(status: PublishStatus.retryLater));
    await s.syncNow();
    expect(s.state.value, SyncIndicatorState.offline);
  });

  test('restored data and duplicate ids need the owner', () async {
    await connect();
    next
      ..add(const PublishRun(status: PublishStatus.heldAfterRestore))
      ..add(const PublishRun(status: PublishStatus.duplicateIds));
    await s.syncNow();
    expect((s.state.value, s.label), (SyncIndicatorState.needsAttention, 'Needs attention'));
    expect(s.message.value, contains('restored'));
    await s.syncNow();
    expect(s.message.value, contains('Restart'));
  });

  test('refused by the rules (trial or plan ended) or signed out: needs attention', () async {
    await connect();
    next
      ..add(FirestoreException(403, '{}', 'publish'))
      ..add(const NotSignedInException())
      ..add(Exception('boom'));
    await s.syncNow();
    expect(s.message.value, contains('plan'));
    await s.syncNow();
    expect(s.message.value, contains('Sign in'));
    await s.syncNow();
    expect(s.state.value, SyncIndicatorState.needsAttention);
  });

  test('one run at a time: a second call shares the running one', () async {
    await connect();
    final gate = Completer<PublishRun>();
    var calls = 0;
    s = CloudSyncService(
        publish: (_) {
          calls++;
          return gate.future;
        },
        every: null);
    final a = s.syncNow();
    final b = s.syncNow();
    await pumpEventQueue();
    expect(s.state.value, SyncIndicatorState.syncing);
    gate.complete(const PublishRun(status: PublishStatus.synced));
    await Future.wait([a, b]);
    expect(calls, 1);
  });

  group('release after restore', () {
    const held = PublishRun(status: PublishStatus.heldAfterRestore, holdReason: 'backup restore');

    test('held: Needs attention, with why (backup, checkpoint or reset)', () async {
      await connect();
      next.add(held);
      await s.syncNow();
      expect((s.state.value, s.held.value), (SyncIndicatorState.needsAttention, 'backup restore'));
    });

    test('Send online: the hold is released and the data is sent at once', () async {
      await connect();
      next.addAll([held, const PublishRun(published: 4, status: PublishStatus.synced)]);
      await s.syncNow();
      await s.sendRestored();
      expect(released, 1);
      expect((s.state.value, s.held.value), (SyncIndicatorState.synced, null));
      expect(published.length, 2);
    });

    test('the question is asked by itself once per session; the indicator can ask again', () async {
      await connect();
      next.addAll([held, held]);
      await s.syncNow();
      expect(s.takeHeldPrompt(), isTrue);
      expect(s.takeHeldPrompt(), isFalse);
      await s.syncNow();
      expect(s.takeHeldPrompt(), isFalse);
    });

    test('nothing held: no question', () async {
      await connect();
      next.add(const PublishRun(status: PublishStatus.synced));
      await s.syncNow();
      expect(s.takeHeldPrompt(), isFalse);
    });
  });

  group('publish on each change', () {
    late StreamController<void> changes;
    late int runs;
    late Completer<void>? gate;
    late PublishStatus result;

    CloudSyncService watching() {
      final svc = CloudSyncService(
        publish: (_) async {
          runs++;
          final g = gate;
          if (g != null) await g.future;
          return PublishRun(status: result);
        },
        every: null,
        changes: changes.stream,
        quiet: const Duration(milliseconds: 60),
        maxWait: const Duration(milliseconds: 250),
        retryAfter: const Duration(milliseconds: 150),
      );
      svc.onInit();
      addTearDown(svc.onClose);
      return svc;
    }

    Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

    setUp(() async {
      await connect();
      changes = StreamController<void>.broadcast();
      runs = 0;
      gate = null;
      result = PublishStatus.synced;
    });

    test('a change is sent after a quiet moment; a burst of changes is one publish', () async {
      watching();
      for (var i = 0; i < 5; i++) {
        changes.add(null);
        await wait(10);
      }
      expect(runs, 0, reason: 'still busy writing');
      await wait(120);
      expect(runs, 1);
    });

    test('changes that never stop are still sent within the longest wait', () async {
      watching();
      final end = DateTime.now().add(const Duration(milliseconds: 400));
      while (DateTime.now().isBefore(end)) {
        changes.add(null);
        await wait(20);
      }
      expect(runs, greaterThanOrEqualTo(1));
    });

    test('a change during a publish is sent right after it', () async {
      final svc = watching();
      gate = Completer<void>();
      final first = svc.syncNow();
      await wait(10);
      changes.add(null);
      await wait(100);
      expect(runs, 1, reason: 'waits for the running publish');
      gate!.complete();
      gate = null;
      await first;
      await wait(150);
      expect(runs, 2);
    });

    test('offline: tries again by itself (the internet came back)', () async {
      final svc = watching();
      result = PublishStatus.offline;
      await svc.syncNow();
      result = PublishStatus.synced;
      await wait(250);
      expect(runs, 2);
      expect(svc.state.value, SyncIndicatorState.synced);
    });

    test('synced: no extra retries', () async {
      final svc = watching();
      await svc.syncNow();
      await wait(250);
      expect(runs, 1);
    });
  });
}
// Authored by: Moazzam Samoo
