import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:license_admin/license_admin.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:test/test.dart';

void main() {
  test('parseUntil: lifetime is the lifetime date', () {
    expect(parseUntil('lifetime', DateTime(2026, 12, 9)), LicenseData.lifetimeUntil);
  });

  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('license_admin_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('describe marks a suspended license', () {
    LicenseData data({bool suspended = false}) => LicenseData(
          licenseId: 'L',
          showroom: 'Demo',
          devices: const ['PC'],
          plan: LicensePlan.offline,
          branches: 1,
          features: const [],
          issuedAt: DateTime.utc(2026, 12, 4),
          validUntil: DateTime.utc(2027, 12, 4),
          suspended: suspended,
        );
    expect(describe(data(suspended: true)), contains('SUSPENDED'));
    expect(describe(data()), isNot(contains('SUSPENDED')));
  });

  test('keygen writes the private key once and prints the public key', () {
    final file = File('${tmp.path}/signing.key');
    final keys = createKeyFile(file);
    expect(LicenseKeys.fromPrivateKey(file.readAsStringSync()).publicKey,
        keys.publicKey);
    expect(() => createKeyFile(file), throwsA(isA<StateError>()),
        reason: 'never overwrite the signing key');
  });

  group('buildLicense', () {
    final today = DateTime(2026, 12, 4);

    test('fills defaults and normalises device ids', () {
      final data = buildLicense(
        showroom: 'Demo Motors',
        devices: [' 4c4c4544-0042 '],
        until: '2027-12-31',
        today: today,
      );
      expect(data.devices, ['4C4C4544-0042']);
      expect(data.plan, LicensePlan.offline);
      expect(data.branches, 1);
      expect(data.validUntil, DateTime.utc(2027, 12, 31));
      expect(data.issuedAt, DateTime.utc(2026, 12, 4));
      expect(data.licenseId, startsWith('LIC-20261204-'));
    });

    test('accepts a relative period like +365d or +12m', () {
      expect(
          buildLicense(showroom: 'A', devices: ['X'], until: '+365d', today: today)
              .validUntil,
          DateTime.utc(2027, 12, 4));
      expect(
          buildLicense(showroom: 'A', devices: ['X'], until: '+12m', today: today)
              .validUntil,
          DateTime.utc(2027, 12, 4));
    });

    test('refuses a missing device, a bad date and zero branches', () {
      expect(() => buildLicense(showroom: 'A', devices: [], until: '+1d', today: today),
          throwsA(isA<ArgumentError>()));
      expect(() => buildLicense(showroom: 'A', devices: ['X'], until: '31-12-2027', today: today),
          throwsA(isA<ArgumentError>()));
      expect(
          () => buildLicense(
              showroom: 'A', devices: ['X'], until: '+1d', branches: 0, today: today),
          throwsA(isA<ArgumentError>()));
    });

    test('an issued token verifies with the matching public key', () {
      final keys = LicenseKeys.generate();
      final data = buildLicense(
          showroom: 'Demo', devices: ['X'], until: '+30d', today: today,
          plan: LicensePlan.online, branches: 2, features: ['custom-a']);
      final token = LicenseToken.sign(data, keys.privateKey);
      expect(LicenseToken.verify(token, keys.publicKey).features, ['custom-a']);
    });
  });

  test('publish writes licenses/<device> for every PC on the license',
      () async {
    final keys = LicenseKeys.generate();
    final data = buildLicense(
        showroom: 'Demo', devices: ['PC-1', 'PC-2'], until: '+30d',
        today: DateTime(2026, 12, 4));
    final token = LicenseToken.sign(data, keys.privateKey);
    final store = MemoryDocStore();

    await publishLicense(store, token: token, data: data);

    expect(store.docs.keys, ['licenses/PC-1', 'licenses/PC-2']);
    expect(store.docs['licenses/PC-1']!['token'], token);
    expect(store.docs['licenses/PC-1']!['until'], '2027-01-03');
  });

  group('client rules probe', () {
    Future<bool?> probe(int status) => clientCanReadLicenses(
          MockClient((r) async {
            expect(r.url.queryParameters['key'], 'API');
            expect(r.headers.containsKey('authorization'), isFalse);
            return http.Response('{}', status);
          }),
          projectId: 'p',
          apiKey: 'API',
        );

    test('404 or 200 means the app can read licenses', () async {
      expect(await probe(404), isTrue);
      expect(await probe(200), isTrue);
    });

    test('403 means the Firestore rule is missing', () async {
      expect(await probe(403), isFalse);
    });

    test('anything else is unknown', () async {
      expect(await probe(500), isNull);
    });
  });
}
// Authored by: Moazzam Samoo
