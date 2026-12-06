import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:tahir_showroom/app/features/cloud/data/cloud_connection.dart';
import 'package:tahir_showroom/app/features/cloud/domain/phone_pairing.dart';

/// Screen 4, Pair a phone (plan §4.6, W3): the one-time code, its QR, and
/// the Firestore documents (`pairings/<code>`, `workspaces/<ws>/members`).
void main() {
  group('the code and its QR', () {
    test('6 digits, from a secure random source', () {
      final codes = {for (var i = 0; i < 50; i++) PairingCode.next(Random(i))};
      expect(codes.every((c) => RegExp(r'^\d{6}$').hasMatch(c)), isTrue);
      expect(codes.length, greaterThan(45));
    });

    test('the QR holds only the code', () {
      expect(PairingCode.qrText('042917'), 'showroompulse://pair?code=042917');
      expect(PairingCode.fromQr('showroompulse://pair?code=042917'), '042917');
      expect(PairingCode.fromQr('https://evil.example/pair?code=042917'), isNull);
      expect(PairingCode.fromQr('showroompulse://pair?code=12'), isNull);
    });

    test('valid for 10 minutes', () => expect(PairingCode.life, const Duration(minutes: 10)));
  });

  group('documents', () {
    test('pairing: waiting, requested by a phone, paired, denied', () {
      expect(PairingState.fromDoc({'status': 'waiting'}).status, PairingStatus.waiting);
      final r = PairingState.fromDoc({'status': 'requested', 'phoneUid': 'p1', 'phoneName': 'Pixel 7'});
      expect((r.status, r.phoneUid, r.phoneName), (PairingStatus.requested, 'p1', 'Pixel 7'));
      expect(PairingState.fromDoc({'status': 'paired'}).status, PairingStatus.paired);
      expect(PairingState.fromDoc({'status': 'denied'}).status, PairingStatus.denied);
    });

    test('a paired phone; revoked ones are not active', () {
      final p =
          PairedPhone.fromDoc('p1', {'name': 'Pixel 7', 'status': 'active', 'pairedAt': DateTime.utc(2026, 12, 6)});
      expect((p.uid, p.name, p.active, p.pairedAt), ('p1', 'Pixel 7', true, DateTime.utc(2026, 12, 6)));
      expect(PairedPhone.fromDoc('p2', {'name': 'Old', 'status': 'revoked'}).active, isFalse);
    });
  });

  group('over REST as the owner', () {
    late List<http.Request> seen;
    late List<http.Response> replies;

    PairingStore store() =>
        CloudConnection.pairingsWith(({bool refresh = false}) async => 'owner-token', client: MockClient((r) async {
          seen.add(r);
          return replies.isEmpty ? http.Response('{}', 200) : replies.removeAt(0);
        }));

    Map<String, dynamic> write(int i) =>
        ((jsonDecode(seen.single.body) as Map)['writes'] as List)[i] as Map<String, dynamic>;
    Map<String, Object?> fields(Map<String, dynamic> w) =>
        FirestoreCodec.decodeFields((w['update'] as Map)['fields'] as Map<String, dynamic>);

    setUp(() {
      seen = [];
      replies = [];
    });

    test('a new code: only if no other showroom has it, the server time as createdAt', () async {
      expect(await store().create('123456', workspace: 'ws-1', showroom: 'Ali Motors'), isTrue);
      final w = write(0);
      expect(seen.single.headers['authorization'], 'Bearer owner-token');
      expect((w['update'] as Map)['name'], endsWith('/documents/pairings/123456'));
      expect(fields(w), {'ws': 'ws-1', 'showroom': 'Ali Motors', 'status': 'waiting'});
      expect(w['currentDocument'], {'exists': false});
      expect(w['updateTransforms'], [
        {'fieldPath': 'createdAt', 'setToServerValue': 'REQUEST_TIME'}
      ]);
    });

    test('a code in use (already exists, or refused as another showroom\'s) is not taken', () async {
      replies.add(http.Response('{"error": {"status": "FAILED_PRECONDITION"}}', 400));
      expect(await store().create('123456', workspace: 'ws-1', showroom: 'A'), isFalse);
      // refused, and refused again with a fresh token
      replies.addAll([for (var i = 0; i < 2; i++) http.Response('{"error": {"status": "PERMISSION_DENIED"}}', 403)]);
      expect(await store().create('123456', workspace: 'ws-1', showroom: 'A'), isFalse);
    });

    test('read: the pairing, or null when gone', () async {
      replies.add(http.Response(
          '{"fields": {"status": {"stringValue": "requested"}, "phoneUid": {"stringValue": "p1"},'
          ' "phoneName": {"stringValue": "Pixel 7"}}}',
          200));
      final s = (await store().read('123456'))!;
      expect((s.status, s.phoneName), (PairingStatus.requested, 'Pixel 7'));
      replies.add(http.Response('{}', 404));
      expect(await store().read('123456'), isNull);
    });

    test('Allow: the phone becomes a member and the code is used up, in one commit', () async {
      await store().allow('123456', workspace: 'ws-1', phoneUid: 'p1', phoneName: 'Pixel 7');
      final member = write(0), pairing = write(1);
      expect((member['update'] as Map)['name'], endsWith('/documents/workspaces/ws-1/members/p1'));
      expect(fields(member), {'name': 'Pixel 7', 'role': 'ownerPhone', 'status': 'active', 'code': '123456'});
      expect(member['currentDocument'], {'exists': false});
      expect((pairing['update'] as Map)['name'], endsWith('/documents/pairings/123456'));
      expect(fields(pairing), {'status': 'paired'});
      expect(pairing['updateMask'], {
        'fieldPaths': ['status']
      });
    });

    test('Deny: only the status changes', () async {
      await store().deny('123456');
      expect(fields(write(0)), {'status': 'denied'});
      expect(write(0)['updateMask'], {
        'fieldPaths': ['status']
      });
    });

    test('the paired phones of the workspace; Revoke', () async {
      replies.add(http.Response(
          jsonEncode({
            'documents': [
              {
                'name': 'projects/x/databases/(default)/documents/workspaces/ws-1/members/p1',
                'fields': {
                  'name': {'stringValue': 'Pixel 7'},
                  'status': {'stringValue': 'active'}
                }
              }
            ]
          }),
          200));
      final phones = await store().phones('ws-1');
      expect((phones.single.uid, phones.single.name), ('p1', 'Pixel 7'));
      seen.clear();
      await store().revoke('ws-1', 'p1');
      expect(fields(write(0)), {'status': 'revoked'});
      expect(write(0)['updateMask'], {
        'fieldPaths': ['status']
      });
    });

    test('refused calls are errors', () async {
      replies.addAll([http.Response('{}', 403), http.Response('{}', 403)]); // a fresh token too
      await expectLater(
          store().allow('1', workspace: 'w', phoneUid: 'p', phoneName: 'n'), throwsA(isA<FirestoreException>()));
    });
  });
}
// Authored by: Moazzam Samoo
