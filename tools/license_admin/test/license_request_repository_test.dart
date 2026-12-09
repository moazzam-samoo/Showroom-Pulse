import 'package:license_admin/license_admin.dart';
import 'package:license_admin/license_request_repository.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:test/test.dart';

/// LM01 (plan website-admin-windows-updates.md §9, §12.3, §12.4): the License
/// Manager approves or rejects the requests the website writes to
/// `license_requests`. Approving issues the signed license; a paid one writes
/// one ledger line, and the same TID or a retried click never credits twice.
void main() {
  const pc = 'E5B8A756-64CE-40C9-9846-745D225D9E8C';
  final keys = LicenseKeys.generate();
  late MemoryDocStore store;
  late ShowroomRepository showrooms;
  late LicenseRequestRepository repo;
  var today = DateTime(2026, 12, 9);

  void ask(String id, {String kind = 'trial', String pcId = pc, String status = 'pending', String source = 'app'}) {
    store.docs['license_requests/$id'] = {
      'uid': 'anon-1', 'kind': kind, 'pcId': pcId, 'pcSource': source, 'name': 'Bilal',
      'showroom': 'Bilal Autos', 'phone': '923211234567', 'city': 'Hyderabad',
      'status': status, 'createdAt': DateTime.utc(2026, 12, 9, 5),
    };
    store.docs['license_request_locks/$pcId'] = {'requestId': id, 'uid': 'anon-1'};
  }

  LicenseData published() => LicenseToken.verify(store.docs['licenses/$pc']!['token'] as String, keys.publicKey);

  setUp(() {
    today = DateTime(2026, 12, 9);
    store = MemoryDocStore();
    showrooms = ShowroomRepository(store, privateKey: keys.privateKey, clock: () => today);
    repo = LicenseRequestRepository(store, showrooms, clock: () => today);
  });

  test('lists requests newest first with what the website sent', () async {
    ask('r-1');
    store.docs['license_requests/r-0'] = {...store.docs['license_requests/r-1']!, 'createdAt': DateTime.utc(2026, 12, 1)};
    final list = await repo.list();
    expect(list.map((r) => r.id), ['r-1', 'r-0']);
    final r = list.first;
    expect((r.kind, r.pcId, r.fromApp, r.showroom, r.whatsApp, r.city, r.status),
        (LicenseRequestKind.trial, pc, true, 'Bilal Autos', '0321-1234567', 'Hyderabad', 'pending'));
  });

  test('approving a trial issues a 15-day trial license, closes the request and frees the PC', () async {
    ask('r-1');
    final r = (await repo.list()).single;
    final s = await repo.approve(r, approvalId: 'a-1');
    expect(s.trial, isTrue);
    expect((s.name, s.owner, s.phone, s.city), ('Bilal Autos', 'Bilal', '0321-1234567', 'Hyderabad'));
    expect(published().trial, isTrue);
    expect(published().validUntil, DateTime.utc(2026, 12, 24));
    final doc = store.docs['license_requests/r-1']!;
    expect((doc['status'], doc['showroomId'], doc['licenseId']), ('approved', s.id, s.licenseId));
    expect(store.docs['license_request_locks/$pc'], isNull);
    expect(store.docs.keys.where((k) => k.startsWith('billing_log/')), isEmpty, reason: 'a trial is not a payment');
  });

  test('a PC gets one free trial', () async {
    ask('r-1');
    await repo.approve((await repo.list()).single, approvalId: 'a-1');
    ask('r-2');
    final again = (await repo.list()).firstWhere((r) => r.id == 'r-2');
    await expectLater(repo.approve(again, approvalId: 'a-2'), throwsA(isA<ArgumentError>().having((e) => '${e.message}', 'message', contains('already'))));
    expect(store.docs['license_requests/r-2']!['status'], 'pending', reason: 'nothing changed');
  });

  test('extending renews the PC from its end date and records the payment once', () async {
    ask('r-1');
    final trial = await repo.approve((await repo.list()).single, approvalId: 'a-1');
    today = DateTime(2026, 12, 20);
    ask('r-2', kind: 'extend');
    final r = (await repo.list()).firstWhere((r) => r.id == 'r-2');
    final paid = await repo.approve(r, approvalId: 'a-2', period: '+1m', amountPkr: 1500, method: 'jazzcash', tid: 'T123');
    expect(paid.id, trial.id);
    expect(paid.trial, isFalse);
    expect(paid.validUntil, DateTime.utc(2027, 1, 24));
    final log = store.docs.entries.where((e) => e.key.startsWith('billing_log/')).map((e) => e.value).toList();
    expect(log, hasLength(1));
    expect(log.single, containsPair('amountPkr', 1500));
    expect(log.single, containsPair('kind', 'extend'));
    expect(log.single, containsPair('method', 'jazzcash'));
    expect(log.single, containsPair('tid', 'T123'));
    expect(log.single, containsPair('showroom', 'Bilal Autos'));
  });

  test('Lifetime for a new PC makes a Lifetime license', () async {
    ask('r-1', kind: 'lifetime');
    final s = await repo.approve((await repo.list()).single, approvalId: 'a-1', period: 'lifetime', amountPkr: 15000, method: 'bank', tid: 'B9');
    expect(published().isLifetime, isTrue);
    expect(s.trial, isFalse);
  });

  test('the same TID cannot pay for two requests', () async {
    ask('r-1', kind: 'lifetime');
    await repo.approve((await repo.list()).single, approvalId: 'a-1', period: 'lifetime', amountPkr: 15000, method: 'bank', tid: 'B9');
    const other = '4C4C4544-0042-3510-8050-B4C04F4E4B32';
    ask('r-2', kind: 'lifetime', pcId: other);
    final r = (await repo.list()).firstWhere((r) => r.id == 'r-2');
    await expectLater(repo.approve(r, approvalId: 'a-2', period: 'lifetime', amountPkr: 15000, method: 'bank', tid: 'B9'),
        throwsA(isA<ArgumentError>().having((e) => '${e.message}', 'message', contains('TID'))));
    expect(store.docs['licenses/$other'], isNull);
  });

  test('a paid approval needs the amount, the way and the TID', () async {
    ask('r-1', kind: 'extend');
    final r = (await repo.list()).single;
    expect(() => repo.approve(r, approvalId: 'a', period: '+1m', amountPkr: 0, method: 'bank', tid: 'X'), throwsArgumentError);
    expect(() => repo.approve(r, approvalId: 'a', period: '+1m', amountPkr: 1500, method: '', tid: 'X'), throwsArgumentError);
    expect(() => repo.approve(r, approvalId: 'a', period: '+1m', amountPkr: 1500, method: 'bank', tid: ' '), throwsArgumentError);
  });

  test('clicking Approve twice, or again after a lost reply, changes the license once', () async {
    ask('r-1');
    await repo.approve((await repo.list()).single, approvalId: 'a-1');
    today = DateTime(2026, 12, 20);
    ask('r-2', kind: 'extend');
    final r = (await repo.list()).firstWhere((r) => r.id == 'r-2');
    final first = await repo.approve(r, approvalId: 'a-2', period: '+1m', amountPkr: 1500, method: 'easypaisa', tid: 'E1');
    final second = await repo.approve(r, approvalId: 'a-2', period: '+1m', amountPkr: 1500, method: 'easypaisa', tid: 'E1');
    expect(second.validUntil, first.validUntil);
    expect(store.docs.keys.where((k) => k.startsWith('billing_log/')), hasLength(1));
  });

  test('an approval cut off after the license was issued finishes without issuing it again', () async {
    ask('r-1');
    await repo.approve((await repo.list()).single, approvalId: 'a-1');
    today = DateTime(2026, 12, 20);
    ask('r-2', kind: 'extend');
    final r = (await repo.list()).firstWhere((r) => r.id == 'r-2');
    repo.failBeforeFinish = true;
    await expectLater(repo.approve(r, approvalId: 'a-2', period: '+1m', amountPkr: 1500, method: 'bank', tid: 'K1'), throwsStateError);
    repo.failBeforeFinish = false;
    final stuck = (await repo.list()).firstWhere((r) => r.id == 'r-2');
    expect((stuck.status, stuck.approvalId), ('approving', 'a-2'));
    final done = await repo.approve(stuck, approvalId: stuck.approvalId!, period: '+1m', amountPkr: 1500, method: 'bank', tid: 'K1');
    expect(done.validUntil, DateTime.utc(2027, 1, 24), reason: 'renewed once, not twice');
    expect(store.docs['license_requests/r-2']!['status'], 'approved');
    expect(store.docs.keys.where((k) => k.startsWith('billing_log/')), hasLength(1));
  });

  test('reject keeps the reason, frees the PC and issues nothing', () async {
    ask('r-1');
    await repo.reject((await repo.list()).single, 'PC ID not confirmed on WhatsApp');
    final doc = store.docs['license_requests/r-1']!;
    expect((doc['status'], doc['reason']), ('rejected', 'PC ID not confirmed on WhatsApp'));
    expect(store.docs['license_request_locks/$pc'], isNull);
    expect(store.docs['licenses/$pc'], isNull);
    expect(() => repo.reject(LicenseRequestRepository.fromDoc('r-1', doc), 'again'), throwsArgumentError);
  });

  test('a lock that already belongs to a newer request is kept', () async {
    ask('r-1');
    store.docs['license_request_locks/$pc'] = {'requestId': 'r-9', 'uid': 'anon-2'};
    await repo.reject((await repo.list()).single, 'duplicate');
    expect(store.docs['license_request_locks/$pc'], isNotNull);
  });
}

// Authored by: Moazzam Samoo
