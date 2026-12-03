import 'dart:convert';
import 'dart:typed_data';

import 'package:ed25519_edwards/ed25519_edwards.dart' as ed;

import 'license_data.dart';

/// An Ed25519 key pair, as base64 strings. The private key signs licenses
/// and stays with the developer; only the public key ships in the app.
class LicenseKeys {
  const LicenseKeys._(this.privateKey, this.publicKey);

  /// Base64 of the 32-byte seed.
  final String privateKey;

  /// Base64 of the 32-byte public key.
  final String publicKey;

  static LicenseKeys generate() {
    final pair = ed.generateKey();
    return LicenseKeys._(
      base64.encode(ed.seed(pair.privateKey)),
      base64.encode(pair.publicKey.bytes),
    );
  }

  static LicenseKeys fromPrivateKey(String privateKey) {
    final key = _privateKey(privateKey);
    return LicenseKeys._(privateKey.trim(), base64.encode(ed.public(key).bytes));
  }

  static ed.PrivateKey _privateKey(String b64) {
    final Uint8List seed;
    try {
      seed = base64.decode(b64.trim());
    } on FormatException {
      throw const LicenseException('The signing key file is not valid.');
    }
    if (seed.length != ed.SeedSize) {
      throw const LicenseException('The signing key file is not valid.');
    }
    return ed.newKeyFromSeed(seed);
  }
}

/// `SPL1.<payload>.<signature>`, both base64url without padding. The same
/// text is the license file's content and the renewal code sent by chat.
class LicenseToken {
  LicenseToken._();

  static const prefix = 'SPL1';

  static String _b64(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  static Uint8List _unb64(String text) =>
      base64Url.decode(base64Url.normalize(text));

  static String sign(LicenseData data, String privateKey) {
    final payload = utf8.encode(jsonEncode(data.toJson()));
    final sig = ed.sign(LicenseKeys._privateKey(privateKey),
        Uint8List.fromList(payload));
    return '$prefix.${_b64(payload)}.${_b64(sig)}';
  }

  /// Returns the license if [token] was signed by the key matching
  /// [publicKey]. Throws [LicenseException] otherwise.
  static LicenseData verify(String token, String publicKey) {
    const unreadable =
        LicenseException('This is not a Showroom Pulse license code.');
    final parts = token.replaceAll(RegExp(r'\s'), '').split('.');
    if (parts.length != 3 || parts[0] != prefix) throw unreadable;
    final Uint8List payload, sig, pub;
    try {
      payload = _unb64(parts[1]);
      sig = _unb64(parts[2]);
      pub = base64.decode(publicKey);
    } on FormatException {
      throw unreadable;
    }
    if (sig.length != ed.SignatureSize ||
        !ed.verify(ed.PublicKey(pub), payload, sig)) {
      throw const LicenseException(
          'This license code is not genuine or was changed.');
    }
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(payload));
    } on FormatException {
      throw unreadable;
    }
    if (json is! Map<String, Object?>) throw unreadable;
    return LicenseData.fromJson(json);
  }
}
// Authored by: Moazzam Samoo
