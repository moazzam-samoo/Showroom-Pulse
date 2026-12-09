import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:tahir_showroom/app/core/license/device_license.dart';
import 'package:tahir_showroom/app/core/license/license_gate.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';

void main() {
  final keys = LicenseKeys.generate();
  var legacyCalls = 0;
  const legacyNo = (authorized: false, deviceId: 'PC', needsInternet: true);

  Future<({bool authorized, String deviceId, bool needsInternet})> legacy() async {
    legacyCalls++;
    return legacyNo;
  }

  String token(DateTime until) => LicenseToken.sign(
        LicenseData(
          licenseId: 'L',
          showroom: 'Demo',
          devices: const ['PC'],
          plan: LicensePlan.offline,
          branches: 1,
          features: const [],
          issuedAt: DateTime.utc(2026),
          validUntil: until,
        ),
        keys.privateKey,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    legacyCalls = 0;
    SignedLicense.publicKey = keys.publicKey;
    SignedLicense.clock = () => DateTime(2027, 1, 1);
    SignedLicense.fetchRemote = (_) async => null;
  });
  tearDown(SignedLicense.resetForTest);

  test('a valid signed license opens the app without the old Firestore check',
      () async {
    SharedPreferences.setMockInitialValues(
        {SignedLicense.tokenKey: token(DateTime.utc(2027, 12, 31))});
    final r = await LicenseGate.resolve(readDeviceId: () async => 'PC', legacy: legacy);
    expect(r.authorized, isTrue);
    expect(legacyCalls, 0);
  });

  test('read-only still opens the app (data is never locked away)', () async {
    SharedPreferences.setMockInitialValues(
        {SignedLicense.tokenKey: token(DateTime.utc(2026, 6, 1))});
    final r = await LicenseGate.resolve(readDeviceId: () async => 'PC', legacy: legacy);
    expect(r.authorized, isTrue);
    expect(SignedLicense.isReadOnly, isTrue);
  });

  test('no signed license falls back to the old device check', () async {
    final r = await LicenseGate.resolve(readDeviceId: () async => 'PC', legacy: legacy);
    expect(r, legacyNo);
    expect(legacyCalls, 1);
  });

  group('once a signed license was used on this PC', () {
    Future<GateResult> open() =>
        LicenseGate.resolve(readDeviceId: () async => 'PC', legacy: legacy);

    setUp(() async {
      SharedPreferences.setMockInitialValues(
          {SignedLicense.tokenKey: token(DateTime.utc(2026, 6, 1))});
      expect((await open()).authorized, isTrue, reason: 'read-only opens');
    });

    test('deleting the license does not fall back to the old check', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(SignedLicense.tokenKey);
      final r = await open();
      expect(r.authorized, isFalse);
      expect(r.needsInternet, isFalse);
      expect(legacyCalls, 0);
    });

    test('a damaged license does not fall back to the old check', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(SignedLicense.tokenKey, 'SPL1.broken.x');
      expect((await open()).authorized, isFalse);
      expect(legacyCalls, 0);
    });

    test('the old cached approval is replaced by a refusal', () async {
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(DeviceLicense.cacheKey),
          DeviceLicense.cacheToken('PC', false));
    });

    test('online, the license published for this PC comes back', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(SignedLicense.tokenKey);
      SignedLicense.fetchRemote = (_) async => token(DateTime.utc(2027, 12, 31));
      final r = await open();
      expect(r.authorized, isTrue);
      expect(SignedLicense.isReadOnly, isFalse);
      expect(legacyCalls, 0);
    });
  });

  test('an unreadable device id is never authorized', () async {
    final r = await LicenseGate.resolve(
        readDeviceId: () async => DeviceLicense.unknownDeviceId, legacy: legacy);
    expect(r.authorized, isFalse);
    expect(legacyCalls, 0);
  });
}
// Authored by: Moazzam Samoo
