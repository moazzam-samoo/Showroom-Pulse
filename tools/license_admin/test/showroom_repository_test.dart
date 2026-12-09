import 'package:license_admin/license_admin.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:test/test.dart';

void main() {
  final keys = LicenseKeys.generate();
  late MemoryDocStore store;
  late ShowroomRepository repo;
  var today = DateTime(2026, 12, 4);

  ShowroomInput input({
    String name = 'Tahir Motors',
    List<String> devices = const ['PC-1'],
    LicensePlan plan = LicensePlan.offline,
    int branches = 1,
    List<String> features = const [],
  }) =>
      ShowroomInput(
        name: name,
        owner: 'Tahir',
        phone: '0300-1234567',
        city: 'Hyderabad',
        devices: devices,
        plan: plan,
        branches: branches,
        features: features,
      );

  LicenseData published(String device) => LicenseToken.verify(
      store.docs['licenses/$device']!['token'] as String, keys.publicKey);

  setUp(() {
    today = DateTime(2026, 12, 4);
    store = MemoryDocStore();
    repo = ShowroomRepository(store, privateKey: keys.privateKey, clock: () => today);
  });

  // Owner decision 2026-12-09: a free trial has no grace days.
  group('trial', () {
    test('a trial license is signed as a trial and read-only the day after it ends', () async {
      final s = await repo.create(input(), period: '+15d', trial: true);
      expect(s.trial, isTrue);
      expect(published('PC-1').trial, isTrue);
      expect(published('PC-1').validUntil, DateTime.utc(2026, 12, 19));
      today = DateTime(2026, 12, 20);
      final again = (await repo.get(s.id))!;
      expect(again.trial, isTrue, reason: 'kept in the showroom record');
      expect(repo.statusOf(again), ShowroomStatus.readOnly, reason: 'no grace after a trial');
    });

    test('paying after a trial makes a paid license from today, not from the trial end', () async {
      final s = await repo.create(input(), period: '+15d', trial: true);
      today = DateTime(2026, 12, 25);
      final paid = await repo.renew(s.id, period: '+1m', amount: 1500);
      expect(paid.trial, isFalse);
      expect(published('PC-1').trial, isFalse);
      expect(paid.validUntil, DateTime.utc(2027, 1, 25));
    });

    test('paying during a trial counts from the trial end date', () async {
      final s = await repo.create(input(), period: '+15d', trial: true);
      today = DateTime(2026, 12, 10);
      final paid = await repo.renew(s.id, period: '+1m', amount: 1500);
      expect(paid.validUntil, DateTime.utc(2027, 1, 19));
    });

    test('editing or disabling a trial keeps it a trial', () async {
      final s = await repo.create(input(), period: '+15d', trial: true);
      expect((await repo.update(s.id, input(name: 'Tahir Autos'))).trial, isTrue);
      expect(published('PC-1').trial, isTrue);
      expect((await repo.disable(s.id)).trial, isTrue);
      expect(published('PC-1').trial, isTrue);
    });
  });

  group('create', () {
    test('saves the showroom, publishes a license for each PC, logs history',
        () async {
      final s = await repo.create(input(devices: ['pc-1', 'PC-2']),
          period: '+12m', amount: 15000, note: 'cash');
      expect(s.devices, ['PC-1', 'PC-2']);
      expect(s.validUntil, DateTime.utc(2027, 12, 4));
      expect(published('PC-1').showroom, 'Tahir Motors');
      expect(published('PC-2').licenseId, s.licenseId);
      expect(s.lastToken, store.docs['licenses/PC-1']!['token']);

      final h = await repo.history(s.id);
      expect(h.single.action, 'created');
      expect(h.single.amount, 15000);
      expect(h.single.validUntil, DateTime.utc(2027, 12, 4));
    });

    test('a PC can belong to one showroom only', () async {
      await repo.create(input(), period: '+12m');
      expect(() => repo.create(input(name: 'Other', devices: ['pc-1']), period: '+1m'),
          throwsA(isA<ArgumentError>().having(
              (e) => '${e.message}', 'message', contains('Tahir Motors'))));
    });

    test('name and at least one PC are required', () async {
      expect(() => repo.create(input(name: ' '), period: '+1m'), throwsArgumentError);
      expect(() => repo.create(input(devices: []), period: '+1m'), throwsArgumentError);
    });
  });

  group('renew', () {
    test('before expiry it extends from the current end date', () async {
      final s = await repo.create(input(), period: '+12m');
      today = DateTime(2027, 11, 20);
      final r = await repo.renew(s.id, period: '+12m', amount: 15000);
      expect(r.validUntil, DateTime.utc(2028, 12, 4));
      expect(r.licenseId, s.licenseId, reason: 'the license id is kept');
      expect(published('PC-1').validUntil, DateTime.utc(2028, 12, 4));
    });

    test('in grace it still extends from the end date (no free days)',
        () async {
      final s = await repo.create(input(), period: '+1m'); // until 2027-01-04
      today = DateTime(2027, 1, 10);
      final r = await repo.renew(s.id, period: '+1m');
      expect(r.validUntil, DateTime.utc(2027, 2, 4));
    });

    test('after grace (read-only) it starts from today', () async {
      final s = await repo.create(input(), period: '+1m'); // until 2027-01-04
      today = DateTime(2027, 3, 1);
      final r = await repo.renew(s.id, period: '+1m');
      expect(r.validUntil, DateTime.utc(2027, 4, 1));
    });

    test('an exact date is used as given', () async {
      final s = await repo.create(input(), period: '+1m');
      final r = await repo.renew(s.id, period: '2027-06-30');
      expect(r.validUntil, DateTime.utc(2027, 6, 30));
    });

    test('history lists newest first', () async {
      final s = await repo.create(input(), period: '+1m');
      today = DateTime(2026, 12, 20);
      await repo.renew(s.id, period: '+1m', amount: 1500, note: 'JazzCash');
      final h = await repo.history(s.id);
      expect(h.map((e) => e.action), ['renewed', 'created']);
      expect(h.first.note, 'JazzCash');
    });
  });

  group('update', () {
    test('adding a PC publishes the same license to it', () async {
      final s = await repo.create(input(), period: '+12m');
      final u = await repo.update(s.id, input(devices: ['PC-1', 'PC-9']));
      expect(u.validUntil, s.validUntil);
      expect(published('PC-9').licenseId, s.licenseId);
      expect(published('PC-1').devices, ['PC-1', 'PC-9']);
    });

    test('removing a PC deletes its online license', () async {
      final s = await repo.create(input(devices: ['PC-1', 'PC-2']), period: '+12m');
      await repo.update(s.id, input(devices: ['PC-1']));
      expect(store.docs.containsKey('licenses/PC-2'), isFalse);
      expect(published('PC-1').devices, ['PC-1']);
    });

    test('changing plan and features re-issues the license', () async {
      final s = await repo.create(input(), period: '+12m');
      await repo.update(s.id,
          input(plan: LicensePlan.online, branches: 3, features: ['custom-report']));
      final d = published('PC-1');
      expect((d.plan, d.branches), (LicensePlan.online, 3));
      expect(d.features, ['custom-report']);
      expect((await repo.history(s.id)).first.action, 'edited');
    });
  });

  group('disable', () {
    test('publishes a suspended license with the real end date: read-only at the next check',
        () async {
      final s = await repo.create(input(), period: '+12m');
      final d = await repo.disable(s.id, note: 'not paid');
      expect(d.disabled, isTrue);
      expect(d.validUntil, s.validUntil, reason: 'no made-up past date');
      final check = LicensePolicy.evaluate(
          token: store.docs['licenses/PC-1']!['token'] as String,
          publicKey: keys.publicKey,
          deviceId: 'PC-1',
          now: today);
      expect(check.state, LicenseState.readOnly);
      expect(check.data!.suspended, isTrue);
      expect(check.data!.validUntil, s.validUntil);
      expect(repo.statusOf(d), ShowroomStatus.disabled);
    });

    test('renewing lifts the suspension', () async {
      final s = await repo.create(input(), period: '+12m');
      await repo.disable(s.id);
      await repo.renew(s.id, period: '+1m');
      expect(published('PC-1').suspended, isFalse);
    });

    test('editing a disabled showroom keeps it suspended', () async {
      final s = await repo.create(input(), period: '+12m');
      await repo.disable(s.id);
      await repo.update(s.id, input(devices: ['PC-1', 'PC-2']));
      expect(published('PC-1').suspended, isTrue);
      expect(published('PC-2').suspended, isTrue);
    });

    test('renewing a disabled showroom keeps the days already paid for', () async {
      final s = await repo.create(input(), period: '+12m');
      await repo.disable(s.id);
      final r = await repo.renew(s.id, period: '+1m');
      expect(r.disabled, isFalse);
      expect(r.validUntil, DateTime.utc(2028, 1, 4));
    });

    test('renewing a disabled showroom whose end date is long past counts from today',
        () async {
      final s = await repo.create(input(), period: '+1m');
      await repo.disable(s.id);
      today = DateTime(2027, 6, 1);
      final r = await repo.renew(s.id, period: '+1m');
      expect(r.validUntil, DateTime.utc(2027, 7, 1));
    });
  });

  group('list and status', () {
    test('sorts by urgency and counts statuses', () async {
      await repo.create(input(name: 'Far', devices: ['A']), period: '+12m');
      await repo.create(input(name: 'Soon', devices: ['B']), period: '+10d');
      final late = await repo.create(input(name: 'Late', devices: ['C']), period: '+1d');
      today = DateTime(2026, 12, 10); // Late is in grace, Soon has 8 days
      final all = await repo.list();
      expect(all.map((s) => s.name), ['Late', 'Soon', 'Far']);
      expect(repo.statusOf(all.first), ShowroomStatus.grace);
      final counts = repo.counts(all);
      expect(counts[ShowroomStatus.grace], 1);
      expect(counts[ShowroomStatus.expiringSoon], 1);
      expect(counts[ShowroomStatus.active], 1);
      expect(late.id, all.first.id);
    });

    test('old PCs are allowed_devices not yet in any showroom', () async {
      await store.set('allowed_devices/PC-1', {'active': true});
      await store.set('allowed_devices/OLD-2', {'active': true});
      await store.set('allowed_devices/OLD-3', {'active': false});
      await repo.create(input(), period: '+12m');
      final old = await repo.legacyDevices();
      expect(old.map((d) => (d.id, d.active)), [('OLD-2', true), ('OLD-3', false)]);
    });
  });

  group('whatsapp', () {
    test('normalises Pakistani numbers', () {
      expect(whatsAppNumber('0300-1234567'), '923001234567');
      expect(whatsAppNumber('+92 300 1234567'), '923001234567');
      expect(whatsAppNumber('923001234567'), '923001234567');
      expect(whatsAppNumber(''), isNull);
    });

    test('the message carries the date and the code', () async {
      final s = await repo.create(input(), period: '+12m');
      final msg = renewalMessage(s);
      expect(msg, contains('04 Dec 2027'));
      expect(msg, contains(s.lastToken));
      final url = whatsAppUrl(s)!;
      expect(url.host, 'wa.me');
      expect(url.path, '/923001234567');
      expect(url.queryParameters['text'], msg);
    });
  });
  group('old activation is retired', () {
    test('creating a showroom switches its PCs off in allowed_devices', () async {
      await store.set('allowed_devices/pc-1', {'active': true, 'name': 'Shop PC'});
      await store.set('allowed_devices/OLD-2', {'active': true});
      final s = await repo.create(input(), period: '+12m');
      final doc = store.docs['allowed_devices/pc-1']!;
      expect(doc['active'], isFalse, reason: 'the old check must not open the app any more');
      expect(doc['name'], 'Shop PC', reason: 'other fields are kept');
      expect(doc['movedTo'], s.id);
      expect(store.docs['allowed_devices/OLD-2']!['active'], isTrue);
    });

    test('a PC added later by Edit is switched off too', () async {
      await store.set('allowed_devices/PC-9', {'active': true});
      final s = await repo.create(input(), period: '+12m');
      await repo.update(s.id, input(devices: ['PC-1', 'PC-9']));
      expect(store.docs['allowed_devices/PC-9']!['active'], isFalse);
    });

    test('PCs that were never in allowed_devices get no entry there', () async {
      await repo.create(input(), period: '+12m');
      expect(store.docs.keys.where((k) => k.startsWith('allowed_devices/')), isEmpty);
    });
  });

  group('delete', () {
    test('removes the showroom, its history and its online licenses only',
        () async {
      await store.set('allowed_devices/PC-1', {'active': true});
      final s = await repo.create(input(devices: ['PC-1', 'PC-2']), period: '+12m');
      final other = await repo.create(input(name: 'Other', devices: ['PC-3']), period: '+12m');
      await repo.renew(s.id, period: '+1m');

      await repo.delete(s.id);

      expect(await repo.get(s.id), isNull);
      expect(await repo.history(s.id), isEmpty);
      expect(store.docs.containsKey('licenses/PC-1'), isFalse);
      expect(store.docs.containsKey('licenses/PC-2'), isFalse);
      expect(store.docs.containsKey('licenses/PC-3'), isTrue);
      expect((await repo.list()).map((e) => e.id), [other.id]);
      expect((await repo.legacyDevices()).map((d) => (d.id, d.active)), [('PC-1', false)],
          reason: 'an old PC shows up again, switched off, to be moved');
    });

    test('a missing showroom is reported', () async {
      expect(() => repo.delete('nope'), throwsArgumentError);
    });
  });
}
// Authored by: Moazzam Samoo
