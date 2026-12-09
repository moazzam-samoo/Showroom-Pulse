import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_export.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_status_service.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';
import 'package:tahir_showroom/app/features/cloud/domain/payment_proof.dart';

/// Screen 5's data: the subscription read from the cloud (remembered for
/// offline), and the export of the online copy.
void main() {
  late Map<String, Object?>? doc;
  late bool offline;
  late List<String> asked;
  late CloudStatusService s;

  const trial = {
    'trialEndsAt': '2026-12-21',
    'deleteAt': '2026-12-26',
    'paidUntil': '',
    'planName': '',
    'paymentPending': false,
    'deletedAt': '',
  };

  CloudStatusService make() => CloudStatusService(
        read: (ws) async {
          asked.add(ws);
          if (offline) throw const SocketException('down');
          return doc;
        },
        every: null,
        clock: () => DateTime(2026, 12, 6, 12),
      );

  Future<void> connect() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(CloudAccount.workspaceKey, 'ws-1');
    await prefs.setString(CloudAccount.uploadApprovedKey, 'ws-1');
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    doc = Map.of(trial);
    offline = false;
    asked = [];
    s = make();
  });

  test('not online: no subscription, no banner, nothing read', () async {
    await s.refresh();
    expect((s.subscription.value, s.status), (null, null));
    expect(asked, isEmpty);
  });

  test('online: reads subscriptions/<ws> and explains it', () async {
    await connect();
    await s.refresh();
    expect(asked, ['ws-1']);
    expect(s.status!.kind, CloudPlanKind.trial);
    expect(s.status!.banner, 'Trial: 15 days left');
    expect((s.offline.value, s.lastChecked.value), (false, DateTime(2026, 12, 6, 12)));
  });

  test('offline: the last subscription read is shown, marked offline', () async {
    await connect();
    await s.refresh();
    offline = true;
    s = make();
    await s.refresh();
    expect(s.offline.value, isTrue);
    expect(s.status!.kind, CloudPlanKind.trial);
  });

  test('signed out (the login is gone): marked signed out, not offline; the last plan is still shown', () async {
    await connect();
    await s.refresh();
    s = CloudStatusService(
      read: (_) async => throw const NotSignedInException(),
      every: null,
      clock: () => DateTime(2026, 12, 6, 12),
    );
    await s.refresh();
    expect((s.signedOut.value, s.offline.value), (true, false));
    expect(s.status!.kind, CloudPlanKind.trial);
  });

  test('a refresh still running when Cloud is turned off does not bring the old subscription back', () async {
    await connect();
    final gate = Completer<Map<String, Object?>?>();
    s = CloudStatusService(read: (_) => gate.future, every: null, clock: () => DateTime(2026, 12, 6, 12));
    final running = s.refresh();
    await Future<void>.delayed(Duration.zero);

    // Turn off Cloud: sign out (prefs) and forget, while the read waits.
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(CloudAccount.workspaceKey);
    await prefs.remove(CloudAccount.uploadApprovedKey);
    await s.forget();
    gate.complete(Map.of(trial));
    await running;

    expect(s.subscription.value, isNull);
    expect(prefs.getString(CloudStatusService.cacheKey), isNull);
  });

  test('a refresh that fails after Cloud is turned off does not load the old cache', () async {
    await connect();
    await s.refresh();
    final gate = Completer<Map<String, Object?>?>();
    s = CloudStatusService(read: (_) => gate.future, every: null, clock: () => DateTime(2026, 12, 6, 12));
    final running = s.refresh();
    await Future<void>.delayed(Duration.zero);
    await s.forget();
    gate.completeError(const SocketException('down'));
    await running;
    expect((s.subscription.value, s.offline.value), (null, false));
  });

  test('forget() clears it (Turn off Cloud)', () async {
    await connect();
    await s.refresh();
    await s.forget();
    expect(s.subscription.value, isNull);
    expect((await SharedPreferences.getInstance()).getString(CloudStatusService.cacheKey), isNull);
  });

  test('a late trial response cannot overwrite a newer paid renewal from the same workspace', () async {
    await connect();
    final started = Completer<void>();
    final firstRead = Completer<Map<String, Object?>?>();
    s = CloudStatusService(
      read: (_) async {
        if (!started.isCompleted) {
          started.complete();
          return firstRead.future;
        }
        return {...trial, 'planName': 'Pro', 'paidUntil': '2027-01-06'};
      },
      every: null,
      clock: () => DateTime(2026, 12, 6, 12),
    );
    final older = s.refresh();
    await started.future;
    await s.refresh();
    expect(s.status!.kind, CloudPlanKind.active);

    firstRead.complete(trial);
    await older;
    expect(s.status!.kind, CloudPlanKind.active);
    expect(s.subscription.value!.planName, 'Pro');
  });

  test('an offline check after switching workspaces does not show the old plan', () async {
    await connect();
    doc = {...trial, 'planName': 'Old showroom', 'paidUntil': '2027-01-06'};
    await s.refresh();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(CloudAccount.workspaceKey, 'ws-2');
    await prefs.setString(CloudAccount.uploadApprovedKey, 'ws-2');
    offline = true;

    await s.refresh();
    expect(s.subscription.value, isNull, reason: 'the running app changed workspace');
    s = make();
    await s.refresh();
    expect(s.subscription.value, isNull, reason: 'a cold start also checks the cache workspace');
  });

  test('the payment proof is read with it: a sent proof shows as being checked', () async {
    await connect();
    doc = {...trial, 'trialEndsAt': '2026-12-01'};
    s = CloudStatusService(
      read: (_) async => doc,
      readProof: (ws) async => const ProofState(status: ProofStatus.sent, tid: 'T1'),
      every: null,
      clock: () => DateTime(2026, 12, 6, 12),
    );
    await s.refresh();
    expect(s.status!.kind, CloudPlanKind.paymentPending);
    expect(s.subscription.value!.proof!.tid, 'T1');
  });

  test('a proof that cannot be read does not hide the plan', () async {
    await connect();
    s = CloudStatusService(
      read: (_) async => doc,
      readProof: (ws) async => throw const SocketException('down'),
      every: null,
      clock: () => DateTime(2026, 12, 6, 12),
    );
    await s.refresh();
    expect((s.status!.kind, s.offline.value), (CloudPlanKind.trial, false));
  });

  group('export', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('cloud_export_'));
    tearDown(() => dir.delete(recursive: true));

    test('every record of the online copy goes in one JSON file (latest version, deletes marked)', () async {
      final store = MemorySyncStore();
      await store.publish(
          'ws-1',
          [
            const SyncRecord(type: 'bike', uid: 'b1', branchId: 'main', data: {'maker': 'Honda'}),
            const SyncRecord(type: 'bike', uid: 'b2', branchId: 'main', data: {'maker': 'Suzuki'}),
          ],
          afterSeq: 0);
      await store.publish(
          'ws-1',
          [
            const SyncRecord(type: 'bike', uid: 'b1', branchId: 'main', data: {'maker': 'Honda', 'color': 'Red'}),
            const SyncRecord(type: 'bike', uid: 'b2', branchId: 'main', data: {}, deleted: true),
          ],
          afterSeq: 2);
      final file = File('${dir.path}/copy.json');
      final n = await CloudExport(store, workspace: 'ws-1', pageSize: 1).writeTo(file, now: DateTime(2026, 12, 6));
      expect(n, 2);
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      expect(json['workspace'], 'ws-1');
      expect(json['exportedAt'], startsWith('2026-12-06'));
      final records = (json['records'] as List).cast<Map<String, dynamic>>();
      expect(records.firstWhere((r) => r['uid'] == 'b1')['data'], {'maker': 'Honda', 'color': 'Red'});
      expect(records.firstWhere((r) => r['uid'] == 'b2')['deleted'], isTrue);
    });
  });
}
// Authored by: Moazzam Samoo
