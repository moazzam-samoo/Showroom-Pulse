import 'package:showroom_license/showroom_license.dart';
import 'package:test/test.dart';

/// The signed release manifest (plan website-admin-windows-updates.md §11 row 1):
/// `license_admin release` signs it, the Windows updater trusts nothing before
/// the signature checks out with the built-in update key.
void main() {
  final keys = LicenseKeys.generate();
  const m = UpdateManifest(
    version: '1.0.7',
    build: 7,
    url: 'https://github.com/moazzam-samoo/Showroom-Pulse-Releases/releases/download/v1.0.7/ShowroomPulse_Setup_v1.0.7.exe',
    sizeBytes: 30408704,
    sha256: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    minSupportedBuild: 1,
  );

  test('canonical text has sorted keys, so the same manifest always signs the same', () {
    expect(m.canonical(),
        '{"appId":"showroom-pulse-windows","arch":"x64","build":7,"minSupportedBuild":1,"sha256":"${m.sha256}",'
        '"sizeBytes":30408704,"url":"${m.url}","version":"1.0.7"}');
  });

  test('signed manifest verifies and reads back', () {
    final sig = m.sign(keys.privateKey);
    final back = UpdateManifest.verify(m.canonical(), sig, keys.publicKey);
    expect((back.version, back.build, back.sizeBytes, back.sha256, back.url), (m.version, 7, 30408704, m.sha256, m.url));
  });

  test('a changed field or another key is refused', () {
    final sig = m.sign(keys.privateKey);
    final tampered = m.canonical().replaceFirst('"build":7', '"build":8');
    expect(() => UpdateManifest.verify(tampered, sig, keys.publicKey), throwsA(isA<LicenseException>()));
    final other = LicenseKeys.generate();
    expect(() => UpdateManifest.verify(m.canonical(), sig, other.publicKey), throwsA(isA<LicenseException>()));
    expect(() => UpdateManifest.verify(m.canonical(), 'not-a-signature', keys.publicKey), throwsA(isA<LicenseException>()));
  });

  test('only an https file of the expected shape is accepted', () {
    expect(() => const UpdateManifest(version: '1.0.7', build: 7, url: 'http://x/a.exe', sizeBytes: 1, sha256: 'a', minSupportedBuild: 1).check(),
        throwsA(isA<LicenseException>()));
    expect(() => UpdateManifest(version: '1.0.7', build: 0, url: m.url, sizeBytes: 1, sha256: m.sha256, minSupportedBuild: 1).check(),
        throwsA(isA<LicenseException>()));
    expect(() => UpdateManifest(version: 'v1.0.7', build: 7, url: m.url, sizeBytes: 1, sha256: m.sha256, minSupportedBuild: 1).check(),
        throwsA(isA<LicenseException>()));
    m.check();
  });
}

// Authored by: Moazzam Samoo
