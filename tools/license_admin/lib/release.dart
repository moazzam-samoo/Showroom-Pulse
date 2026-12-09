import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:showroom_license/showroom_license.dart';

import 'firestore_rest.dart';

/// Windows release tooling (plan website-admin-windows-updates.md Phase 3.2).
///
/// `license_admin release --setup <exe>` checks the version, hashes the setup,
/// and signs an [UpdateManifest] with the update key. Only with `--publish`
/// it uploads the setup to the public releases repo, downloads it back to
/// check every byte, and then writes `windows_release_artifacts/<id>` with
/// `verified: true`. The Website Admin can only publish a release bound to
/// such a record (firestore.rules `artifactMatches`).

const releasesRepo = 'moazzam-samoo/Showroom-Pulse-Releases';

class ReleaseException implements Exception {
  const ReleaseException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AppVersion {
  const AppVersion(this.version, this.build);
  final String version;
  final int build;
}

/// Reads `version: x.y.z+n` from pubspec.yaml and refuses a setup.iss whose
/// `AppVersion` is different (the installer would say another version).
AppVersion readAppVersion({required String pubspec, required String setupIss, String? appVersionDart}) {
  final p = RegExp(r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$', multiLine: true).firstMatch(pubspec);
  if (p == null) throw const ReleaseException('pubspec.yaml needs "version: x.y.z+build".');
  final i = RegExp(r'^#define\s+AppVersion\s+"([^"]+)"', multiLine: true).firstMatch(setupIss);
  if (i == null) throw const ReleaseException('installer/setup.iss has no AppVersion.');
  if (i.group(1) != p.group(1)) {
    throw ReleaseException('pubspec.yaml says ${p.group(1)} but setup.iss says ${i.group(1)}. Make them the same and build again.');
  }
  if (appVersionDart != null) {
    // lib/app/core/app_version.dart: what the app (and its updater) believes it is.
    final v = RegExp(r"version = '([^']+)'").firstMatch(appVersionDart)?.group(1);
    final b = RegExp(r'build = (\d+)').firstMatch(appVersionDart)?.group(1);
    if (v != p.group(1) || b != p.group(2)) {
      throw ReleaseException('pubspec.yaml says ${p.group(1)}+${p.group(2)} but lib/app/core/app_version.dart says '
          '$v+$b. Make them the same and build again (the updater reads app_version.dart).');
    }
  }
  return AppVersion(p.group(1)!, int.parse(p.group(2)!));
}

class ReleasePlan {
  ReleasePlan(this.manifest, this.signature);
  final UpdateManifest manifest;
  final String signature;

  String get tag => 'v${manifest.version}';
  String get assetName => 'ShowroomPulse_Setup_v${manifest.version}.exe';
  String get artifactId => 'v${manifest.version}-b${manifest.build}';

  Map<String, Object?> artifactDoc(DateTime now) => {
        'version': manifest.version,
        'build': manifest.build,
        'arch': manifest.arch,
        'url': manifest.url,
        'sizeBytes': manifest.sizeBytes,
        'sha256': manifest.sha256,
        'minSupportedBuild': manifest.minSupportedBuild,
        'manifest': manifest.canonical(),
        'signature': signature,
        'verified': true,
        'verifiedAt': now.toUtc(),
      };

  String describe() => [
        'Version            ${manifest.version} (build ${manifest.build})',
        'Setup file         $assetName (${manifest.sizeBytes} bytes)',
        'SHA-256            ${manifest.sha256}',
        'Download URL       ${manifest.url}',
        'Minimum build      ${manifest.minSupportedBuild}',
        'Artifact record    windows_release_artifacts/$artifactId',
        'Signature          $signature',
      ].join('\n');
}

ReleasePlan planRelease({
  required AppVersion version,
  required Uint8List setup,
  required String privateKey,
  required int minSupportedBuild,
}) {
  final name = 'ShowroomPulse_Setup_v${version.version}.exe';
  final m = UpdateManifest(
    version: version.version,
    build: version.build,
    url: 'https://github.com/$releasesRepo/releases/download/v${version.version}/$name',
    sizeBytes: setup.length,
    sha256: sha256.convert(setup).toString(),
    minSupportedBuild: minSupportedBuild,
  );
  return ReleasePlan(m, m.sign(privateKey));
}

/// Where setup files are hosted (GitHub Releases; a fake in tests).
abstract interface class ReleaseHost {
  Future<void> ensureRelease(String tag, {required String title});
  Future<bool> hasAsset(String tag, String name);
  Future<void> uploadAsset(String tag, String name, Uint8List bytes);

  /// Downloads a public URL the way a showroom PC will.
  Future<Uint8List> download(String url);
}

/// Uploads (unless the same file is already there), downloads it back, and
/// writes the verified artifact record only when every byte matches.
Future<void> publishRelease(
  ReleasePlan plan,
  Uint8List setup, {
  required ReleaseHost host,
  required DocStore store,
  required DateTime now,
}) async {
  final path = 'windows_release_artifacts/${plan.artifactId}';
  if (await store.read(path) != null) {
    throw ReleaseException('$path already exists. Raise the version (pubspec + setup.iss) for a new release.');
  }
  final expected = plan.manifest.sha256;
  await host.ensureRelease(plan.tag, title: 'Showroom Pulse ${plan.manifest.version}');
  if (await host.hasAsset(plan.tag, plan.assetName)) {
    final there = await host.download(plan.manifest.url);
    if (sha256.convert(there).toString() != expected) {
      throw ReleaseException('${plan.assetName} is already on GitHub with different bytes. Remove it there or raise the version.');
    }
  } else {
    await host.uploadAsset(plan.tag, plan.assetName, setup);
  }
  final back = await host.download(plan.manifest.url);
  if (back.length != plan.manifest.sizeBytes || sha256.convert(back).toString() != expected) {
    throw const ReleaseException('The file downloaded from GitHub does not match the setup. Nothing was recorded.');
  }
  if (!await store.commit([DocWrite.set(path, plan.artifactDoc(now), mustNotExist: true)])) {
    throw ReleaseException('$path was written by someone else meanwhile. Nothing was changed.');
  }
}

/// GitHub REST for the releases repo, with a token that can write to it.
class GitHubReleaseHost implements ReleaseHost {
  GitHubReleaseHost(this._client, this._token, {this.repo = releasesRepo});
  final http.Client _client;
  final String _token;
  final String repo;

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $_token',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'User-Agent': 'showroom-pulse-release-tool',
      };

  Future<Map<String, Object?>?> _release(String tag) async {
    final r = await _client.get(Uri.parse('https://api.github.com/repos/$repo/releases/tags/$tag'), headers: _headers);
    if (r.statusCode == 404) return null;
    _ok(r, 'read release $tag');
    return jsonDecode(r.body) as Map<String, Object?>;
  }

  void _ok(http.Response r, String what) {
    if (r.statusCode >= 300) throw ReleaseException('GitHub could not $what (${r.statusCode}): ${r.body}');
  }

  @override
  Future<void> ensureRelease(String tag, {required String title}) async {
    if (await _release(tag) != null) return;
    final r = await _client.post(Uri.parse('https://api.github.com/repos/$repo/releases'),
        headers: _headers, body: jsonEncode({'tag_name': tag, 'name': title, 'draft': false, 'prerelease': false}));
    _ok(r, 'create release $tag');
  }

  @override
  Future<bool> hasAsset(String tag, String name) async {
    final rel = await _release(tag);
    final assets = (rel?['assets'] as List?) ?? const [];
    return assets.any((a) => (a as Map)['name'] == name);
  }

  @override
  Future<void> uploadAsset(String tag, String name, Uint8List bytes) async {
    final rel = await _release(tag);
    if (rel == null) throw ReleaseException('Release $tag is missing.');
    final r = await _client.post(
      Uri.parse('https://uploads.github.com/repos/$repo/releases/${rel['id']}/assets?name=${Uri.encodeQueryComponent(name)}'),
      headers: {..._headers, 'Content-Type': 'application/octet-stream'},
      body: bytes,
    );
    _ok(r, 'upload $name');
  }

  @override
  Future<Uint8List> download(String url) async {
    final r = await _client.get(Uri.parse(url), headers: {'User-Agent': 'showroom-pulse-release-tool'});
    if (r.statusCode != 200) throw ReleaseException('Download of $url failed (${r.statusCode}).');
    return r.bodyBytes;
  }
}

// Authored by: Moazzam Samoo
