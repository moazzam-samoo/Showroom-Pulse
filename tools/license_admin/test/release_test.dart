import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/release.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:test/test.dart';

/// `license_admin release` (plan website-admin-windows-updates.md Phase 3.2):
/// the version must agree in pubspec and setup.iss, the manifest is signed
/// with the update key, and the artifact record is written only after the
/// uploaded file was downloaded back and matched byte for byte.
class FakeGitHub implements ReleaseHost {
  final assets = <String, Uint8List>{};
  final tags = <String>[];
  bool corruptOnDownload = false;

  @override
  Future<void> ensureRelease(String tag, {required String title}) async {
    if (!tags.contains(tag)) tags.add(tag);
  }

  @override
  Future<bool> hasAsset(String tag, String name) async => assets.containsKey('$tag/$name');

  @override
  Future<void> uploadAsset(String tag, String name, Uint8List bytes) async => assets['$tag/$name'] = bytes;

  @override
  Future<Uint8List> download(String url) async {
    final key = assets.keys.firstWhere((k) => url.endsWith('/download/$k'));
    final b = Uint8List.fromList(assets[key]!);
    if (corruptOnDownload) b[0] ^= 1;
    return b;
  }
}

void main() {
  const pubspec = 'name: tahir_showroom\nversion: 1.0.7+7\n';
  const iss = '#define AppName "Showroom Pulse"\n#define AppVersion   "1.0.7"\n';
  final setup = Uint8List.fromList(List.generate(5000, (i) => i % 251));
  final keys = LicenseKeys.generate();

  test('version and build come from pubspec and must match setup.iss', () {
    final v = readAppVersion(pubspec: pubspec, setupIss: iss);
    expect((v.version, v.build), ('1.0.7', 7));
    expect(() => readAppVersion(pubspec: pubspec, setupIss: iss.replaceFirst('1.0.7', '1.0.6')), throwsA(isA<ReleaseException>()));
    expect(() => readAppVersion(pubspec: 'version: 1.0.7\n', setupIss: iss), throwsA(isA<ReleaseException>()));
    const app = "  static const version = '1.0.7';\n  static const build = 7;\n";
    expect(readAppVersion(pubspec: pubspec, setupIss: iss, appVersionDart: app).build, 7);
    expect(() => readAppVersion(pubspec: pubspec, setupIss: iss, appVersionDart: app.replaceFirst('build = 7', 'build = 6')),
        throwsA(isA<ReleaseException>().having((e) => e.message, 'message', contains('app_version.dart'))));
  });

  test('plan: asset name, URL, hash, size and a manifest that verifies with the update key', () {
    final plan = planRelease(version: const AppVersion('1.0.7', 7), setup: setup, privateKey: keys.privateKey, minSupportedBuild: 1);
    expect(plan.assetName, 'ShowroomPulse_Setup_v1.0.7.exe');
    expect(plan.tag, 'v1.0.7');
    expect(plan.artifactId, 'v1.0.7-b7');
    expect(plan.manifest.url,
        'https://github.com/moazzam-samoo/Showroom-Pulse-Releases/releases/download/v1.0.7/ShowroomPulse_Setup_v1.0.7.exe');
    expect(plan.manifest.sha256, sha256.convert(setup).toString());
    expect(plan.manifest.sizeBytes, 5000);
    final back = UpdateManifest.verify(plan.manifest.canonical(), plan.signature, keys.publicKey);
    expect(back.build, 7);
    expect(() => planRelease(version: const AppVersion('1.0.7', 7), setup: setup, privateKey: keys.privateKey, minSupportedBuild: 8),
        throwsA(isA<LicenseException>()));
  });

  test('publish uploads, reads back, then writes the verified artifact once', () async {
    final gh = FakeGitHub();
    final store = MemoryDocStore();
    final plan = planRelease(version: const AppVersion('1.0.7', 7), setup: setup, privateKey: keys.privateKey, minSupportedBuild: 1);
    await publishRelease(plan, setup, host: gh, store: store, now: DateTime.utc(2026, 12, 9));
    expect(gh.tags, ['v1.0.7']);
    final doc = store.docs['windows_release_artifacts/v1.0.7-b7']!;
    expect(doc['verified'], true);
    expect(doc['manifest'], plan.manifest.canonical());
    expect(doc['signature'], plan.signature);
    expect((doc['version'], doc['build'], doc['arch'], doc['sizeBytes'], doc['minSupportedBuild']), ('1.0.7', 7, 'x64', 5000, 1));
    expect(doc['url'], plan.manifest.url);
    expect(doc['sha256'], plan.manifest.sha256);

    // a second run never replaces a verified artifact
    expect(() => publishRelease(plan, setup, host: gh, store: store, now: DateTime.utc(2026, 12, 9)), throwsA(isA<ReleaseException>()));
  });

  test('a download that does not match writes nothing', () async {
    final gh = FakeGitHub()..corruptOnDownload = true;
    final store = MemoryDocStore();
    final plan = planRelease(version: const AppVersion('1.0.7', 7), setup: setup, privateKey: keys.privateKey, minSupportedBuild: 1);
    await expectLater(publishRelease(plan, setup, host: gh, store: store, now: DateTime.utc(2026, 12, 9)), throwsA(isA<ReleaseException>()));
    expect(store.docs, isEmpty);
  });

  test('an asset already on GitHub with other bytes is refused, the same bytes are reused', () async {
    final store = MemoryDocStore();
    final plan = planRelease(version: const AppVersion('1.0.7', 7), setup: setup, privateKey: keys.privateKey, minSupportedBuild: 1);
    final other = FakeGitHub()..assets['v1.0.7/${plan.assetName}'] = Uint8List.fromList(utf8.encode('old'));
    await expectLater(publishRelease(plan, setup, host: other, store: store, now: DateTime.utc(2026, 12, 9)), throwsA(isA<ReleaseException>()));
    expect(store.docs, isEmpty);

    final same = FakeGitHub()..assets['v1.0.7/${plan.assetName}'] = setup;
    await publishRelease(plan, setup, host: same, store: store, now: DateTime.utc(2026, 12, 9));
    expect(store.docs.keys, ['windows_release_artifacts/v1.0.7-b7']);
  });
}

// Authored by: Moazzam Samoo
