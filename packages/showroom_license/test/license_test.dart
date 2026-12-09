import 'dart:convert';

import 'package:showroom_license/showroom_license.dart';
import 'package:test/test.dart';

const device = '4C4C4544-0042-3510-8048-B4C04F4E3732';

LicenseData sample({
  List<String> devices = const [device],
  DateTime? until,
  LicensePlan plan = LicensePlan.offline,
  int branches = 1,
  List<String> features = const [],
  bool suspended = false,
  bool trial = false,
}) =>
    LicenseData(
      licenseId: 'LIC-0001',
      showroom: 'Demo Motors',
      devices: devices,
      plan: plan,
      branches: branches,
      features: features,
      issuedAt: DateTime.utc(2026, 12, 4),
      validUntil: until ?? DateTime.utc(2027, 12, 31),
      suspended: suspended,
      trial: trial,
    );

void main() {
  group('lifetime', () {
    test('only an offline license running to the lifetime date is Lifetime', () {
      expect(sample(until: LicenseData.lifetimeUntil).isLifetime, isTrue);
      expect(sample(until: DateTime.utc(2026, 12, 24)).isLifetime, isFalse, reason: 'a 15-day trial');
      expect(sample(until: DateTime.utc(2031, 12, 4)).isLifetime, isFalse, reason: '5 years is not lifetime');
      expect(sample(until: LicenseData.lifetimeUntil, plan: LicensePlan.online).isLifetime, isFalse);
    });
  });

  final keys = LicenseKeys.generate();
  final other = LicenseKeys.generate();

  group('token', () {
    test('a signed token verifies and round-trips every field', () {
      final data = sample(
          plan: LicensePlan.online, branches: 3, features: ['custom-report']);
      final token = LicenseToken.sign(data, keys.privateKey);
      expect(token, startsWith('SPL1.'));
      final back = LicenseToken.verify(token, keys.publicKey);
      expect(back.toJson(), data.toJson());
    });

    test('whitespace and line breaks from chat apps are ignored', () {
      final token = LicenseToken.sign(sample(), keys.privateKey);
      final wrapped = ' ${token.substring(0, 40)}\n${token.substring(40, 90)} \r\n'
          '${token.substring(90)}\n';
      expect(LicenseToken.verify(wrapped, keys.publicKey).showroom,
          'Demo Motors');
    });

    test('a token signed with another key is refused', () {
      final token = LicenseToken.sign(sample(), other.privateKey);
      expect(() => LicenseToken.verify(token, keys.publicKey),
          throwsA(isA<LicenseException>()));
    });

    test('changing one character of the payload breaks the signature', () {
      final token = LicenseToken.sign(sample(), keys.privateKey);
      final parts = token.split('.');
      final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final forged = payload.replaceFirst('2027-12-31', '2099-12-31');
      final forgedToken = [
        parts[0],
        base64Url.encode(utf8.encode(forged)).replaceAll('=', ''),
        parts[2],
      ].join('.');
      expect(() => LicenseToken.verify(forgedToken, keys.publicKey),
          throwsA(isA<LicenseException>()));
    });

    test('garbage and unknown versions are refused with a clear message', () {
      for (final bad in ['', 'hello', 'SPL1.abc', 'SPL9.a.b', 'SPL1.!!.??']) {
        expect(() => LicenseToken.verify(bad, keys.publicKey),
            throwsA(isA<LicenseException>()), reason: bad);
      }
    });

    test('keys survive a base64 round trip', () {
      final restored = LicenseKeys.fromPrivateKey(keys.privateKey);
      expect(restored.publicKey, keys.publicKey);
      final token = LicenseToken.sign(sample(), restored.privateKey);
      expect(LicenseToken.verify(token, keys.publicKey).licenseId, 'LIC-0001');
    });
  });

  group('policy', () {
    LicenseCheck check(DateTime until, DateTime now,
            {String deviceId = device, DateTime? lastSeen}) =>
        LicensePolicy.evaluate(
          token: LicenseToken.sign(sample(until: until), keys.privateKey),
          publicKey: keys.publicKey,
          deviceId: deviceId,
          now: now,
          lastSeen: lastSeen,
        );

    final until = DateTime.utc(2027, 6, 30);

    test('no token means no signed license', () {
      final c = LicensePolicy.evaluate(
          token: null,
          publicKey: keys.publicKey,
          deviceId: device,
          now: DateTime(2027));
      expect(c.state, LicenseState.none);
      expect(c.allowsUse, isFalse);
    });

    test('more than 15 days left is active', () {
      final c = check(until, DateTime(2027, 6, 14));
      expect(c.state, LicenseState.active);
      expect(c.daysLeft, 16);
      expect(c.allowsWrites, isTrue);
    });

    test('15 days or less left warns', () {
      final c = check(until, DateTime(2027, 6, 15, 18));
      expect(c.state, LicenseState.expiringSoon);
      expect(c.daysLeft, 15);
    });

    test('the expiry date itself is still usable', () {
      expect(check(until, DateTime(2027, 6, 30, 23, 59)).state,
          LicenseState.expiringSoon);
    });

    test('up to 15 days after expiry is grace, still writable', () {
      final first = check(until, DateTime(2027, 7, 1));
      expect(first.state, LicenseState.grace);
      expect(first.graceDaysLeft, 15);
      final last = check(until, DateTime(2027, 7, 15));
      expect(last.state, LicenseState.grace);
      expect(last.graceDaysLeft, 1);
      expect(last.allowsWrites, isTrue);
    });

    test('after the grace period the app is read-only, never locked out', () {
      final c = check(until, DateTime(2027, 7, 16));
      expect(c.state, LicenseState.readOnly);
      expect(c.allowsUse, isTrue);
      expect(c.allowsWrites, isFalse);
    });

    test('a license for another PC is refused', () {
      final c = check(until, DateTime(2027),
          deviceId: 'FFFFFFFF-0000-0000-0000-000000000000');
      expect(c.state, LicenseState.wrongDevice);
      expect(c.allowsUse, isFalse);
    });

    test('device ids are compared without case or spaces', () {
      expect(check(until, DateTime(2027), deviceId: ' ${device.toLowerCase()} ')
              .state,
          LicenseState.active);
    });

    test('a forged token is invalid, with the reason', () {
      final c = LicensePolicy.evaluate(
          token: 'SPL1.abc.def',
          publicKey: keys.publicKey,
          deviceId: device,
          now: DateTime(2027));
      expect(c.state, LicenseState.invalid);
      expect(c.message, isNotEmpty);
      expect(c.allowsUse, isFalse);
    });

    test('turning the PC clock back does not undo expiry', () {
      final c = check(until, DateTime(2027, 1, 1),
          lastSeen: DateTime(2027, 8, 1));
      expect(c.state, LicenseState.readOnly);
      expect(c.clockMovedBack, isTrue);
    });
  });
  group('suspended', () {
    LicenseCheck evaluate(LicenseData data, DateTime now) => LicensePolicy.evaluate(
          token: LicenseToken.sign(data, keys.privateKey),
          publicKey: keys.publicKey,
          deviceId: device,
          now: now,
        );

    test('a suspended license is read-only at once, whatever its end date', () {
      final c = evaluate(sample(suspended: true), DateTime(2027, 1, 1));
      expect(c.state, LicenseState.readOnly);
      expect(c.allowsUse, isTrue, reason: 'data stays viewable');
      expect(c.allowsWrites, isFalse);
      expect(c.data!.suspended, isTrue);
      expect(c.data!.validUntil, DateTime.utc(2027, 12, 31), reason: 'the real end date is kept');
    });

    test('the flag is signed and round-trips', () {
      final token = LicenseToken.sign(sample(suspended: true), keys.privateKey);
      expect(LicenseToken.verify(token, keys.publicKey).suspended, isTrue);
    });

    test('a normal license has no suspended field, so its format is unchanged', () {
      expect(sample().toJson().containsKey('suspended'), isFalse);
      expect(sample().suspended, isFalse);
    });
  });

  // Owner decision 2026-12-09: a free trial gets no grace; paid licenses keep 15 days.
  group('trial', () {
    LicenseCheck evaluate(LicenseData data, DateTime now) => LicensePolicy.evaluate(
          token: LicenseToken.sign(data, keys.privateKey),
          publicKey: keys.publicKey,
          deviceId: device,
          now: now,
        );
    final until = DateTime.utc(2026, 12, 24);

    test('a trial is writable up to its last day and read-only the day after', () {
      expect(evaluate(sample(until: until, trial: true), DateTime(2026, 12, 24)).allowsWrites, isTrue);
      final after = evaluate(sample(until: until, trial: true), DateTime(2026, 12, 25));
      expect(after.state, LicenseState.readOnly);
      expect(after.allowsUse, isTrue, reason: 'data stays viewable');
      expect(after.allowsWrites, isFalse);
      expect(after.graceEndsOn, until, reason: 'no grace days after a trial');
    });

    test('a paid license with the same date still gets its grace', () {
      final c = evaluate(sample(until: until), DateTime(2026, 12, 25));
      expect(c.state, LicenseState.grace);
      expect(c.graceEndsOn, DateTime.utc(2027, 1, 8));
    });

    test('the flag is signed, round-trips, and is left out of a paid license', () {
      final token = LicenseToken.sign(sample(until: until, trial: true), keys.privateKey);
      expect(LicenseToken.verify(token, keys.publicKey).trial, isTrue);
      expect(sample().toJson().containsKey('trial'), isFalse);
      expect(sample(until: until, trial: true).toJson()['trial'], true);
    });

    test('stateOn knows a trial from the date alone', () {
      expect(LicensePolicy.stateOn(until, DateTime(2026, 12, 25), trial: true).state, LicenseState.readOnly);
      expect(LicensePolicy.stateOn(until, DateTime(2026, 12, 25)).state, LicenseState.grace);
    });
  });

  group('stateOn', () {
    final until = DateTime.utc(2027, 6, 30);
    test('gives the same states as a full check, from the date alone', () {
      expect(LicensePolicy.stateOn(until, DateTime(2027, 6, 14)).state, LicenseState.active);
      expect(LicensePolicy.stateOn(until, DateTime(2027, 6, 15)).state, LicenseState.expiringSoon);
      final grace = LicensePolicy.stateOn(until, DateTime(2027, 7, 1));
      expect((grace.state, grace.daysLeft, grace.graceDaysLeft), (LicenseState.grace, -1, 15));
      expect(LicensePolicy.stateOn(until, DateTime(2027, 7, 16)).state, LicenseState.readOnly);
    });
  });
}
// Authored by: Moazzam Samoo
