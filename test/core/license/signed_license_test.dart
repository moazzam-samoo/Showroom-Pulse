import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';

const pc = 'PC-THIS';
final keys = LicenseKeys.generate();

String token({
  String device = pc,
  DateTime? until,
  String id = 'LIC-1',
  List<String> features = const [],
  DateTime? issued,
  bool suspended = false,
}) =>
    LicenseToken.sign(
      LicenseData(
        licenseId: id,
        showroom: 'Demo Motors',
        devices: [device],
        plan: LicensePlan.offline,
        branches: 1,
        features: features,
        issuedAt: issued ?? DateTime.utc(2026, 12, 1),
        validUntil: until ?? DateTime.utc(2027, 12, 31),
        suspended: suspended,
      ),
      keys.privateKey,
    );

void main() {
  var now = DateTime(2027, 1, 1);
  String? remote;
  var remoteFails = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2027, 1, 1);
    remote = null;
    remoteFails = false;
    SignedLicense.publicKey = keys.publicKey;
    SignedLicense.clock = () => now;
    SignedLicense.fetchRemote = (_) async {
      if (remoteFails) throw Exception('offline');
      return remote;
    };
  });
  tearDown(SignedLicense.resetForTest);

  test('no license stored and nothing online: state none', () async {
    final check = await SignedLicense.load(pc);
    expect(check.state, LicenseState.none);
    expect(SignedLicense.current.value?.state, LicenseState.none);
  });

  test('a pasted code for this PC is stored and survives a restart', () async {
    await SignedLicense.load(pc, online: false);
    final check = await SignedLicense.install(' ${token()}\n');
    expect(check.state, LicenseState.active);
    expect(check.data!.showroom, 'Demo Motors');

    SignedLicense.current.value = null; // app restart
    final again = await SignedLicense.load(pc, online: false);
    expect(again.state, LicenseState.active);
  });

  test('a code for another PC or a forged code is refused with a reason',
      () async {
    await SignedLicense.load(pc, online: false);
    await expectLater(SignedLicense.install(token(device: 'OTHER-PC')),
        throwsA(isA<LicenseException>().having(
            (e) => e.message, 'message', contains('another PC'))));
    final forged = LicenseToken.sign(
        LicenseData.fromJson(
            LicenseToken.verify(token(), keys.publicKey).toJson()),
        LicenseKeys.generate().privateKey);
    await expectLater(SignedLicense.install(forged),
        throwsA(isA<LicenseException>()));
    expect((await SharedPreferences.getInstance()).getString(SignedLicense.tokenKey),
        isNull);
  });

  test('a renewal published online replaces the expiring license by itself',
      () async {
    now = DateTime(2027, 12, 25);
    await SignedLicense.load(pc, online: false);
    await SignedLicense.install(token(until: DateTime.utc(2027, 12, 31)));
    expect(SignedLicense.current.value!.state, LicenseState.expiringSoon);

    remote = token(until: DateTime.utc(2028, 12, 31), id: 'LIC-2');
    final check = await SignedLicense.load(pc);
    expect(check.state, LicenseState.active);
    expect(check.data!.licenseId, 'LIC-2');
    expect((await SharedPreferences.getInstance()).getString(SignedLicense.tokenKey),
        remote);
  });

  test('an older online copy does not replace a newer renewal typed in by hand',
      () async {
    now = DateTime(2027, 12, 25);
    remote = token(until: DateTime.utc(2027, 12, 31), issued: DateTime.utc(2026, 12, 1));
    await SignedLicense.load(pc);
    final renewal = token(until: DateTime.utc(2028, 12, 31), id: 'LIC-2', issued: DateTime.utc(2027, 12, 20));
    await SignedLicense.install(renewal);

    final check = await SignedLicense.load(pc); // the 6-hourly recheck
    expect(check.data!.licenseId, 'LIC-2');
    expect(check.state, LicenseState.active);
    expect((await SharedPreferences.getInstance()).getString(SignedLicense.tokenKey), renewal);
  });

  test('a suspension published on the same day still replaces the stored license',
      () async {
    await SignedLicense.load(pc, online: false);
    await SignedLicense.install(token(issued: DateTime.utc(2026, 12, 20)));
    remote = token(issued: DateTime.utc(2026, 12, 20), suspended: true);
    final check = await SignedLicense.load(pc);
    expect(check.data!.suspended, isTrue);
  });

  test('offline or a bad online copy keeps the stored license', () async {
    await SignedLicense.load(pc, online: false);
    await SignedLicense.install(token());
    remoteFails = true;
    expect((await SignedLicense.load(pc)).state, LicenseState.active);
    remoteFails = false;
    remote = token(device: 'OTHER-PC', id: 'LIC-X');
    final check = await SignedLicense.load(pc);
    expect(check.data!.licenseId, 'LIC-1');
  });

  test('read-only after grace blocks writes; grace still allows them',
      () async {
    await SignedLicense.load(pc, online: false);
    await SignedLicense.install(token(until: DateTime.utc(2027, 1, 31)));
    now = DateTime(2027, 2, 10); // grace
    await SignedLicense.load(pc, online: false);
    expect(SignedLicense.current.value!.state, LicenseState.grace);
    SignedLicense.ensureWritable();

    now = DateTime(2027, 2, 20); // grace over
    await SignedLicense.load(pc, online: false);
    expect(SignedLicense.isReadOnly, isTrue);
    expect(SignedLicense.ensureWritable,
        throwsA(isA<LicenseReadOnlyException>().having(
            (e) => e.toString(), 'message', contains('read-only'))));
  });

  test('turning the clock back after expiry does not unlock writes', () async {
    await SignedLicense.load(pc, online: false);
    await SignedLicense.install(token(until: DateTime.utc(2027, 1, 31)));
    now = DateTime(2027, 3, 1);
    await SignedLicense.load(pc, online: false);
    expect(SignedLicense.isReadOnly, isTrue);

    now = DateTime(2027, 1, 10); // user sets the PC date back
    final check = await SignedLicense.load(pc, online: false);
    expect(check.state, LicenseState.readOnly);
    expect(check.clockMovedBack, isTrue);
  });

  test('without a signed license writes are not blocked (legacy licensing)',
      () async {
    await SignedLicense.load(pc, online: false);
    SignedLicense.ensureWritable();
  });

  test('features sold to the client are readable', () async {
    await SignedLicense.load(pc, online: false);
    await SignedLicense.install(token(features: ['custom-report']));
    expect(SignedLicense.hasFeature('custom-report'), isTrue);
    expect(SignedLicense.hasFeature('other'), isFalse);
  });
}
// Authored by: Moazzam Samoo
