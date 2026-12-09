import 'package:license_admin/license_admin.dart';
import 'package:license_admin/license_request_repository.dart';
import 'package:license_admin/payment_ledger.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:test/test.dart';

/// LM02 (move license, showroom history) and LM03 (one payments ledger for
/// offline licenses and Cloud, totals per Pakistan month).
void main() {
  const pcA = 'E5B8A756-64CE-40C9-9846-745D225D9E8C';
  const pcB = '4C4C4544-0042-3510-8050-B4C04F4E4B32';
  final keys = LicenseKeys.generate();
  late MemoryDocStore store;
  late ShowroomRepository showrooms;
  late PaymentLedger ledger;
  var today = DateTime(2026, 12, 10);

  setUp(() {
    today = DateTime(2026, 12, 10);
    store = MemoryDocStore();
    showrooms = ShowroomRepository(store, privateKey: keys.privateKey, clock: () => today);
    ledger = PaymentLedger(store);
  });

  ShowroomInput input(String pc, {String name = 'Bilal Autos'}) =>
      ShowroomInput(name: name, devices: [pc], phone: '03211234567');

  LicenseData published(String pc) =>
      LicenseToken.verify(store.docs['licenses/$pc']!['token'] as String, keys.publicKey);

  group('ledger (LM03)', () {
    test('a license sold or renewed by hand is in the ledger; no money, no line', () async {
      final s = await showrooms.create(input(pcA), period: '+1m', amount: 2000, method: 'cash');
      await showrooms.renew(s.id, period: '+15d'); // free days: no payment
      await showrooms.renew(s.id, period: '2099-12-31', amount: 15000, method: 'bank', tid: 'B-77');
      final all = await ledger.list();
      expect(all.map((e) => (e.kind, e.amountPkr)), [('lifetime', 15000), ('new', 2000)]);
      expect(all.first.tid, 'B-77');
      expect(all.first.methodLabel, 'Bank');
      expect(all.first.recordedBy, 'License Manager');
      expect(all.first.showroom, 'Bilal Autos');
      expect(PaymentLedger.forTarget(all, {s.id}), hasLength(2));
    });

    test('an approved website request is in the ledger once', () async {
      final requests = LicenseRequestRepository(store, showrooms, clock: () => today);
      store.docs['license_requests/r-1'] = {
        'uid': 'anon', 'kind': 'lifetime', 'pcId': pcA, 'pcSource': 'app', 'name': 'Bilal',
        'showroom': 'Bilal Autos', 'phone': '923211234567', 'city': 'Hyderabad',
        'status': 'pending', 'createdAt': DateTime.utc(2026, 12, 9),
      };
      final r = (await requests.list()).single;
      await requests.approve(r,
          approvalId: 'a-1', period: '2099-12-31', amountPkr: 15000, method: 'jazzcash', tid: 'T1');
      final all = await ledger.list();
      expect(all, hasLength(1));
      expect(all.single.kindLabel, 'Lifetime');
      expect(all.single.recordedBy, 'Website request');
      expect(all.single.pcId, pcA);
    });

    test('Cloud payments: structured lines and older text-only lines', () async {
      store.docs['billing_log/pay_1'] = {
        'at': DateTime.utc(2026, 12, 3), 'action': 'paid', 'target': 'ws-1',
        'detail': 'Rana Motors: Pro Yearly, Rs 24,000, until 2027-12-03',
        'kind': 'cloud', 'showroom': 'Rana Motors', 'amountPkr': 24000, 'plan': 'Pro',
        'period': 'yearly', 'method': 'easypaisa', 'tid': 'E9',
      };
      store.docs['billing_log/old'] = {
        'at': DateTime.utc(2026, 11, 2), 'action': 'paid plan started', 'target': 'ws-2',
        'detail': 'Khan Autos: Basic Monthly, Rs 1500, until 2026-12-02',
      };
      store.docs['billing_log/x'] = {
        'at': DateTime.utc(2026, 11, 2), 'action': 'plan edited', 'target': 'basic', 'detail': 'Rs 1500',
      };
      store.docs['billing_log/t'] = {
        'at': DateTime.utc(2026, 11, 2), 'action': 'trial started', 'target': 'ws-3', 'detail': 'A, 15 days',
      };
      final all = await ledger.list();
      expect(all.map((e) => e.id), ['pay_1', 'old']);
      expect(all.first.source, PaymentSource.cloud);
      expect(all.first.kindLabel, 'Cloud · Pro');
      expect(all.first.methodLabel, 'EasyPaisa');
      expect(all.last.showroom, 'Khan Autos');
      expect(all.last.amountPkr, 1500);
      expect(all.last.kind, 'Basic Monthly');
    });

    test('totals per Pakistan month, licenses and Cloud apart', () async {
      // 20:00 UTC on 30 Nov is 01:00 on 1 Dec in Pakistan.
      today = DateTime.utc(2026, 11, 30, 20);
      await showrooms.create(input(pcA), period: '+1m', amount: 2000);
      today = DateTime.utc(2026, 11, 30, 10);
      await showrooms.create(input(pcB, name: 'Rana Motors'), period: '+1m', amount: 1000);
      store.docs['billing_log/c'] = {
        'at': DateTime.utc(2026, 12, 5), 'action': 'paid', 'target': 'ws', 'detail': 'X: Pro, Rs 500',
      };
      final totals = PaymentLedger.totalsByMonth(await ledger.list());
      expect(totals, [
        (month: '2026-12', licensePkr: 2000, cloudPkr: 500, count: 2),
        (month: '2026-11', licensePkr: 1000, cloudPkr: 0, count: 1),
      ]);
    });
  });

  group('follow-up list', () {
    test('trials ending within 3 days, soonest first; not paid, disabled or ended ones', () async {
      final soon = await showrooms.create(input(pcA), period: '+1d', trial: true);
      final today0 = await showrooms.create(input('PC-T0', name: 'Today Autos'), period: '+0d', trial: true);
      await showrooms.create(input('PC-T9', name: 'Later Autos'), period: '+9d', trial: true);
      await showrooms.create(input('PC-P', name: 'Paid Autos'), period: '+2d');
      final off = await showrooms.create(input('PC-D', name: 'Off Autos'), period: '+2d', trial: true);
      await showrooms.disable(off.id);
      final ending = showrooms.trialsEnding(await showrooms.list());
      expect(ending.map((s) => s.id), [today0.id, soon.id]);
      today = DateTime(2026, 12, 12);
      expect(showrooms.trialsEnding(await showrooms.list()), isEmpty,
          reason: 'ended trials (read-only) are not in the list; Later Autos still has 7 days');
    });

    test('the WhatsApp follow-up names the end date and links Lifetime with the PC ID', () async {
      final s = await showrooms.create(input(pcA), period: '+2d', trial: true);
      final url = trialFollowUpUrl(s, 2)!;
      expect(url.path, '/923211234567');
      final text = url.queryParameters['text']!;
      expect(text, contains('12 Dec 2026 ko khatam ho raha hai (2 din baqi)'));
      expect(text, contains('contact/?pc=$pcA&topic=lifetime'));
      expect(trialFollowUpMessage(s, 0), contains('aaj khatam ho raha hai'));
    });
  });

  group('move license (LM02)', () {
    test('the new PC gets the same plan and end date; the old one a suspended copy', () async {
      final s = await showrooms.create(input(pcA), period: '+1m');
      final moved = await showrooms.move(s.id, fromPc: pcA, toPc: pcB.toLowerCase(), note: 'new motherboard');
      expect(moved.devices, [pcB]);
      expect(moved.validUntil, s.validUntil);
      expect(moved.licenseId, s.licenseId);
      final now = published(pcB);
      expect(now.devices, [pcB]);
      expect(now.suspended, isFalse);
      expect(now.validUntil, s.validUntil);
      final old = published(pcA);
      expect(old.suspended, isTrue);
      expect(old.devices, [pcA]);
      final h = await showrooms.history(s.id);
      expect(h.first.action, 'moved');
      expect(h.first.note, 'PC $pcA → $pcB. new motherboard');
      expect(showrooms.movesInLastYear(h), 1);
    });

    test('a trial stays a trial after the move', () async {
      final s = await showrooms.create(input(pcA), period: '+15d', trial: true);
      await showrooms.move(s.id, fromPc: pcA, toPc: pcB);
      expect(published(pcB).trial, isTrue);
    });

    test('refuses a PC of another showroom, the same PC, or a PC not in the showroom', () async {
      final s = await showrooms.create(input(pcA), period: '+1m');
      await showrooms.create(input(pcB, name: 'Rana Motors'), period: '+1m');
      await expectLater(showrooms.move(s.id, fromPc: pcA, toPc: pcB),
          throwsA(isA<ArgumentError>().having((e) => '${e.message}', 'message', contains('Rana Motors'))));
      await expectLater(showrooms.move(s.id, fromPc: pcA, toPc: pcA), throwsArgumentError);
      await expectLater(showrooms.move(s.id, fromPc: pcB, toPc: 'NEW-PC'), throwsArgumentError);
      expect(published(pcA).suspended, isFalse, reason: 'nothing changed');
    });

    test('moves more than a year ago are not counted', () async {
      final s = await showrooms.create(input(pcA), period: '+24m');
      await showrooms.move(s.id, fromPc: pcA, toPc: pcB);
      today = DateTime(2028, 1, 1);
      expect(showrooms.movesInLastYear(await showrooms.history(s.id)), 0);
    });
  });
}
// Authored by: Moazzam Samoo
