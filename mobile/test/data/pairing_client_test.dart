import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:showroom_pulse_mobile/data/cloud/pairing_client.dart';
import 'package:showroom_pulse_mobile/data/phone_id.dart';

/// The phone's side of pairing, as the Windows app and the rules do it:
/// the PC makes `pairings/<code>`, the phone asks on it, the PC decides and
/// writes `workspaces/<ws>/members/<phone uid>`.
void main() {
  const root = 'projects/p/databases/(default)/documents';

  late Map<String, Map<String, Object?>> docs; // path → fields
  late Set<String> denied; // paths whose read or write the rules refuse
  late bool offline;
  late List<http.Request> log;
  late _Login login;

  setUp(() {
    docs = {};
    denied = {};
    offline = false;
    log = [];
    login = _Login();
  });

  http.Response doc(String path) => http.Response(
      jsonEncode({
        'name': '$root/$path',
        'fields': FirestoreCodec.encodeFields(docs[path]!),
        'updateTime': '2026-12-10T10:00:00Z'
      }),
      200);
  http.Response refuse() => http.Response('{"error":{"code":403,"status":"PERMISSION_DENIED"}}', 403);

  FirestorePairingClient client({String? phoneId}) => FirestorePairingClient(
        FirestoreDocs(
            MockClient((r) async {
              log.add(r);
              if (offline) throw http.ClientException('no network');
              if (r.method == 'GET') {
                final path = r.url.path.split('/documents/').last;
                if (denied.contains(path)) return refuse();
                if (!docs.containsKey(path)) return http.Response('{"error":{"code":404}}', 404);
                // rules: a code is readable by the phone only once it asked on it
                if (path.startsWith('pairings/') && docs[path]!['phoneUid'] != 'phone-1') return refuse();
                return doc(path);
              }
              // commit
              final write = ((jsonDecode(r.body) as Map)['writes'] as List).single as Map;
              final path = ((write['update'] as Map)['name'] as String).split('/documents/').last;
              if (denied.contains(path)) return refuse();
              if ((write['currentDocument'] as Map?)?['exists'] == true && !docs.containsKey(path)) {
                return http.Response('{"error":{"code":404,"status":"NOT_FOUND"}}', 404);
              }
              docs[path] = {
                ...?docs[path],
                ...FirestoreCodec.decodeFields((write['update'] as Map)['fields'] as Map<String, dynamic>),
              };
              return http.Response('{"writeResults":[{}]}', 200);
            }),
            projectId: 'p'),
        login: login,
        phoneId: () async => phoneId,
      );

  void pcMadeCode(String code, {String status = 'waiting', bool asked = false}) => docs['pairings/$code'] = {
        'ws': 'ws-1',
        'showroom': 'Parity Motors',
        'status': status,
        if (asked) 'phoneUid': 'phone-1',
      };

  test('ask writes only status, phoneUid, phoneName and requestedAt', () async {
    pcMadeCode('123456');
    final result = await client().ask('123456', 'SM-A175F');

    final commit = log.singleWhere((r) => r.method == 'POST');
    final write = ((jsonDecode(commit.body) as Map)['writes'] as List).single as Map;
    expect(FirestoreCodec.decodeFields((write['update'] as Map)['fields'] as Map<String, dynamic>),
        {'status': 'requested', 'phoneUid': 'phone-1', 'phoneName': 'SM-A175F'});
    expect((write['updateMask'] as Map)['fieldPaths'], ['status', 'phoneUid', 'phoneName']);
    expect(write['updateTransforms'], [
      {'fieldPath': 'requestedAt', 'setToServerValue': 'REQUEST_TIME'}
    ]);
    expect(write['currentDocument'], {'exists': true});
    expect(result, isA<AskSent>());
  });

  test('ask also sends this phone id, so the PC replaces its old entry after a reinstall', () async {
    pcMadeCode('123456');
    await client(phoneId: 'a1b2c3').ask('123456', 'SM-A175F');
    final commit = log.singleWhere((r) => r.method == 'POST');
    final write = ((jsonDecode(commit.body) as Map)['writes'] as List).single as Map;
    expect(FirestoreCodec.decodeFields((write['update'] as Map)['fields'] as Map<String, dynamic>)['phoneId'],
        'a1b2c3');
    expect((write['updateMask'] as Map)['fieldPaths'], ['status', 'phoneUid', 'phoneName', 'phoneId']);
  });

  test('the phone id is a hash, never the raw Android id', () async {
    final id = await PhoneId.hashOf('9774d56d682e549c');
    expect(id, hasLength(32));
    expect(id, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(id, isNot(contains('9774d56d682e549c')));
    expect(await PhoneId.hashOf('9774d56d682e549c'), id, reason: 'the same phone gives the same id');
    expect(await PhoneId.hashOf('other'), isNot(id));
  });

  test('ask uses a fresh login, so a phone removed on the PC can pair again', () async {
    // The PC cannot re-add a revoked member doc (409 ALREADY_EXISTS): a new
    // pairing must come from a new uid.
    pcMadeCode('123456');
    await client().ask('123456', 'SM-A175F');
    expect(login.fresh, 1);
    expect(log.first.method, 'GET', reason: 'the fresh login comes before any call');
  });

  test('a code that is not six digits keeps the login', () async {
    await client().ask('12a45', 'SM-A175F');
    expect(login.fresh, 0);
  });

  test('after asking, the phone reads the ws and showroom of the code', () async {
    pcMadeCode('123456');
    final result = await client().ask('123456', 'SM-A175F') as AskSent;
    expect((result.ws, result.showroom), ('ws-1', 'Parity Motors'));
  });

  test('not found is unknownCode', () async {
    expect(await client().ask('999999', 'SM-A175F'), isA<AskUnknownCode>());
    expect(log.where((r) => r.method == 'POST'), isEmpty);
  });

  test('a code that is not six digits is unknownCode without a call', () async {
    expect(await client().ask('12a45', 'SM-A175F'), isA<AskUnknownCode>());
    expect(log, isEmpty);
  });

  test('permission denied is usedOrExpired', () async {
    pcMadeCode('123456', status: 'paired');
    denied.add('pairings/123456');
    expect(await client().ask('123456', 'SM-A175F'), isA<AskUsedOrExpired>());
  });

  test('offline is offline', () async {
    offline = true;
    expect(await client().ask('123456', 'SM-A175F'), isA<AskOffline>());
    expect(await client().decision('123456'), isA<DecisionOffline>());
    expect(await client().member('ws-1'), isA<MemberOffline>());
  });

  test('paired gives ws and showroom', () async {
    pcMadeCode('123456', status: 'paired', asked: true);
    final d = await client().decision('123456') as DecisionPaired;
    expect((d.ws, d.showroom), ('ws-1', 'Parity Motors'));
    pcMadeCode('123456', status: 'requested', asked: true);
    expect(await client().decision('123456'), isA<DecisionWaiting>());
    pcMadeCode('123456', status: 'denied', asked: true);
    expect(await client().decision('123456'), isA<DecisionDenied>());
  });

  test('404 after asking is closed', () async {
    expect(await client().decision('123456'), isA<DecisionClosed>());
  });

  test('member gives pairedAt', () async {
    docs['workspaces/ws-1/members/phone-1'] = {
      'name': 'SM-A175F',
      'role': 'ownerPhone',
      'status': 'active',
      'pairedAt': DateTime.utc(2026, 12, 10, 5, 30),
    };
    final m = await client().member('ws-1') as MemberActive;
    expect(m.pairedAt, DateTime(2026, 12, 10, 10, 30), reason: 'Pakistan time');
    docs['workspaces/ws-1/members/phone-1']!['status'] = 'revoked';
    expect(await client().member('ws-1'), isA<MemberRevoked>());
    docs.remove('workspaces/ws-1/members/phone-1');
    expect(await client().member('ws-1'), isA<MemberMissing>());
  });

  test('member waits for the saved login instead of making a new one', () async {
    docs['workspaces/ws-1/members/phone-1'] = {'status': 'active'};
    login.restoredLate = true;
    expect(await client().member('ws-1'), isA<MemberActive>());
    expect(login.made, 0, reason: 'a new login would not be a member: the phone would wipe itself');
  });

  group('removeSelf (M8)', () {
    const me = 'workspaces/ws-1/members/phone-1';
    test('marks its own member doc revoked by the phone, at server time', () async {
      docs[me] = {'name': 'SM-A175F', 'role': 'ownerPhone', 'status': 'active'};
      expect(await client().removeSelf('ws-1'), isTrue);
      final write = ((jsonDecode(log.single.body) as Map)['writes'] as List).single as Map;
      expect((write['update'] as Map)['name'], endsWith(me));
      expect((write['updateMask'] as Map)['fieldPaths'], ['status', 'revokedBy']);
      expect(write['updateTransforms'], [
        {'fieldPath': 'revokedAt', 'setToServerValue': 'REQUEST_TIME'}
      ]);
      expect(docs[me]!['status'], 'revoked');
      expect(docs[me]!['revokedBy'], 'phone');
      expect(login.fresh, 0, reason: 'the same login removes itself');
    });

    test('already revoked (refused) or missing counts as done', () async {
      denied.add(me);
      expect(await client().removeSelf('ws-1'), isTrue);
      denied.clear();
      expect(await client().removeSelf('ws-1'), isTrue, reason: 'missing');
    });

    test('offline is false', () async {
      offline = true;
      expect(await client().removeSelf('ws-1'), isFalse);
    });

    test('without a login there is nothing to release', () async {
      login.signedIn = false;
      expect(await client().removeSelf('ws-1'), isTrue);
      expect(log, isEmpty);
    });
  });

  test('QR payloads: only showroompulse://pair with six digits', () {
    expect(PairingQr.codeOf('showroompulse://pair?code=482910'), '482910');
    expect(PairingQr.codeOf(' showroompulse://pair?code=482910 '), '482910');
    expect(PairingQr.codeOf('https://example.com/pair?code=482910'), isNull);
    expect(PairingQr.codeOf('showroompulse://pair?code=48291'), isNull);
    expect(PairingQr.codeOf('hello'), isNull);
  });
}

class _Login implements PhoneLogin {
  int fresh = 0;
  int made = 0;
  bool signedIn = true;
  bool restoredLate = false;
  @override
  Future<String> ensureSignedIn() async {
    if (restoredLate) made++;
    return 'phone-1';
  }

  @override
  Future<String?> restore() async {
    restoredLate = false;
    return signedIn ? 'phone-1' : null;
  }

  @override
  Future<String> signInFresh() async {
    fresh++;
    return 'phone-1';
  }

  @override
  String? get uid => signedIn && !restoredLate ? 'phone-1' : null;
}
// Authored by: Moazzam Samoo
