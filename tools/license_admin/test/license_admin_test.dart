import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:license_admin/license_admin.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('license_admin_'));
  tearDown(() => tmp.deleteSync(recursive: true));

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
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response('{}', 200);
    });

    await publishLicense(client, projectId: 'demo-project', token: token, data: data);

    expect(requests.map((r) => r.method), ['PATCH', 'PATCH']);
    expect(requests.map((r) => r.url.path), [
      '/v1/projects/demo-project/databases/(default)/documents/licenses/PC-1',
      '/v1/projects/demo-project/databases/(default)/documents/licenses/PC-2',
    ]);
    final body = jsonDecode(requests.first.body) as Map<String, dynamic>;
    expect(body['fields']['token']['stringValue'], token);
    expect(body['fields']['until']['stringValue'], '2027-01-03');
  });

  test('publish reports a Firestore error', () async {
    final keys = LicenseKeys.generate();
    final data = buildLicense(
        showroom: 'Demo', devices: ['PC-1'], until: '+30d', today: DateTime(2026));
    final client = MockClient((_) async => http.Response('denied', 403));
    expect(
      publishLicense(client,
          projectId: 'p', token: LicenseToken.sign(data, keys.privateKey), data: data),
      throwsA(isA<StateError>()),
    );
  });
}
// Authored by: Moazzam Samoo
