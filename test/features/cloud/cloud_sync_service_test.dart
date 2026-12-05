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

  CloudSyncService make() => CloudSyncService(
        publish: (ws) async {
          published.add(ws);
          final n = next.removeAt(0);
          if (n is Exception) throw n;
          return n as PublishRun;
        },
        every: null,
        clock: () => DateTime(2026, 12, 6, 15, 30),
      );

  Future<void> connect() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(CloudAccount.workspaceKey, 'ws-1');
    await prefs.setBool(CloudAccount.uploadApprovedKey, true);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    next = [];
    published = [];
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
    s = CloudSyncService(publish: (_) {
      calls++;
      return gate.future;
    }, every: null);
    final a = s.syncNow();
    final b = s.syncNow();
    await pumpEventQueue();
    expect(s.state.value, SyncIndicatorState.syncing);
    gate.complete(const PublishRun(status: PublishStatus.synced));
    await Future.wait([a, b]);
    expect(calls, 1);
  });
}
// Authored by: Moazzam Samoo
