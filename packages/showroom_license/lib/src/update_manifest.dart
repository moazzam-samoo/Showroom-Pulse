import 'dart:convert';
import 'dart:typed_data';

import 'package:ed25519_edwards/ed25519_edwards.dart' as ed;

import 'license_data.dart';
import 'license_token.dart';

/// What a Windows release offers, signed with the developer's **update** key
/// (`update_signing.key`, separate from the license key). Stored in Firestore as
/// the canonical text plus its signature; the Windows updater verifies the
/// signature with the built-in update public key before it trusts any field
/// (plan website-admin-windows-updates.md §11 row 1).
class UpdateManifest {
  const UpdateManifest({
    required this.version,
    required this.build,
    required this.url,
    required this.sizeBytes,
    required this.sha256,
    required this.minSupportedBuild,
    this.appId = defaultAppId,
    this.arch = 'x64',
  });

  static const defaultAppId = 'showroom-pulse-windows';

  final String appId;
  final String version;
  final int build;
  final String arch;
  final String url;
  final int sizeBytes;

  /// Lower-case hex SHA-256 of the setup file.
  final String sha256;

  /// Builds older than this must update (plan §10 "Minimum version").
  final int minSupportedBuild;

  Map<String, Object> toJson() => {
        'appId': appId,
        'arch': arch,
        'build': build,
        'minSupportedBuild': minSupportedBuild,
        'sha256': sha256,
        'sizeBytes': sizeBytes,
        'url': url,
        'version': version,
      };

  /// JSON with sorted keys and no spaces: the exact bytes that are signed.
  String canonical() {
    final map = toJson();
    final keys = map.keys.toList()..sort();
    return jsonEncode({for (final k in keys) k: map[k]});
  }

  /// Refuses a manifest the updater must never act on.
  void check() {
    if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(version)) {
      throw const LicenseException('The release version must look like 1.0.7.');
    }
    if (build < 1) throw const LicenseException('The release build must be 1 or more.');
    if (!url.startsWith('https://')) throw const LicenseException('The setup must be offered over https.');
    if (sizeBytes < 1) throw const LicenseException('The setup file is empty.');
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256)) throw const LicenseException('The setup SHA-256 is not valid.');
    if (minSupportedBuild < 0 || minSupportedBuild > build) {
      throw const LicenseException('The minimum supported build must be between 0 and the release build.');
    }
  }

  /// Base64url signature (no padding) of [canonical].
  String sign(String privateKey) {
    check();
    LicenseKeys.fromPrivateKey(privateKey); // refuses a bad key file
    final key = ed.newKeyFromSeed(Uint8List.fromList(base64.decode(privateKey.trim())));
    final sig = ed.sign(key, Uint8List.fromList(utf8.encode(canonical())));
    return base64Url.encode(sig).replaceAll('=', '');
  }

  /// Returns the manifest if [signature] over [canonicalText] was made by the key
  /// matching [publicKey] and the content is valid; otherwise throws.
  static UpdateManifest verify(String canonicalText, String signature, String publicKey) {
    final Uint8List sig;
    final Uint8List pub;
    try {
      sig = base64Url.decode(base64Url.normalize(signature));
      pub = base64.decode(publicKey.trim());
    } on FormatException {
      throw const LicenseException('The release signature is not valid.');
    }
    if (pub.length != ed.PublicKeySize ||
        sig.length != ed.SignatureSize ||
        !ed.verify(ed.PublicKey(pub), Uint8List.fromList(utf8.encode(canonicalText)), sig)) {
      throw const LicenseException('The release signature is not valid.');
    }
    final Map<String, Object?> j;
    try {
      j = jsonDecode(canonicalText) as Map<String, Object?>;
    } on Object {
      throw const LicenseException('The release manifest is not valid.');
    }
    final m = UpdateManifest(
      appId: j['appId'] as String? ?? '',
      version: j['version'] as String? ?? '',
      build: j['build'] as int? ?? 0,
      arch: j['arch'] as String? ?? '',
      url: j['url'] as String? ?? '',
      sizeBytes: j['sizeBytes'] as int? ?? 0,
      sha256: j['sha256'] as String? ?? '',
      minSupportedBuild: j['minSupportedBuild'] as int? ?? 0,
    );
    if (m.appId != defaultAppId || m.arch != 'x64') {
      throw const LicenseException('This release is not for Showroom Pulse on Windows x64.');
    }
    m.check();
    return m;
  }
}

// Authored by: Moazzam Samoo
