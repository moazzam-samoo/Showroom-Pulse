import 'dart:convert';
import 'dart:io';

/// Where the License Manager finds its secrets. Saved in
/// `%USERPROFILE%\.showroom_pulse\license_manager.json` (outside the repo).
class ManagerConfig {
  const ManagerConfig({
    required this.keyPath,
    required this.serviceAccountPath,
    required this.apiKey,
  });

  /// Ed25519 signing key (from `license_admin keygen`).
  final String keyPath;

  /// Firebase service account JSON (Project settings → Service accounts).
  final String serviceAccountPath;

  /// Web API key of the Firebase app (public; used only to check that the
  /// client app can read `licenses/`).
  final String apiKey;

  static String get folder {
    final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '.';
    return '$home${Platform.pathSeparator}.showroom_pulse';
  }

  static File get file => File('$folder${Platform.pathSeparator}license_manager.json');

  static const defaultApiKey = 'AIzaSyCVQSo71mXHQJEp95ih-3D23veWKGAmb6c';

  static ManagerConfig get defaults => ManagerConfig(
        keyPath: '$folder${Platform.pathSeparator}license_signing.key',
        serviceAccountPath: '$folder${Platform.pathSeparator}firebase-admin.json',
        apiKey: defaultApiKey,
      );

  static ManagerConfig load() {
    try {
      final j = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final d = defaults;
      return ManagerConfig(
        keyPath: j['keyPath'] as String? ?? d.keyPath,
        serviceAccountPath: j['serviceAccountPath'] as String? ?? d.serviceAccountPath,
        apiKey: j['apiKey'] as String? ?? d.apiKey,
      );
    } catch (_) {
      return defaults;
    }
  }

  void save() {
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
      'keyPath': keyPath,
      'serviceAccountPath': serviceAccountPath,
      'apiKey': apiKey,
    }));
  }

  ManagerConfig copyWith({String? keyPath, String? serviceAccountPath, String? apiKey}) =>
      ManagerConfig(
        keyPath: keyPath ?? this.keyPath,
        serviceAccountPath: serviceAccountPath ?? this.serviceAccountPath,
        apiKey: apiKey ?? this.apiKey,
      );
}

/// The Firestore rule the client app needs to read its license.
const licensesRule = '''match /licenses/{deviceId} {
  allow read: if true;   // the token is signed; reading it grants nothing
  allow write: if false; // only the License Manager (service account) writes
}''';
// Authored by: Moazzam Samoo
