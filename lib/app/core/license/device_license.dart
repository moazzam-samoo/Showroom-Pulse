import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fetches the unique Motherboard UUID from the current Windows device
/// using PowerShell. This UUID is permanent and unrelated to network adapters.
///
/// Returns the UUID string, or 'UNKNOWN_DEVICE_ID' on failure.
Future<String> getDeviceUuid() async {
  if (!Platform.isWindows) {
    return 'UNSUPPORTED_PLATFORM';
  }

  try {
    final result = await Process.run(
      'powershell',
      [
        '-NoProfile',
        '-Command',
        '(Get-CimInstance -Class Win32_ComputerSystemProduct).UUID'
      ],
      runInShell: true,
    );

    if (result.exitCode != 0) return DeviceLicense.unknownDeviceId;

    final output = (result.stdout as String).trim();
    if (output.isEmpty) return DeviceLicense.unknownDeviceId;

    return output.toUpperCase();
  } catch (_) {
    return DeviceLicense.unknownDeviceId;
  }
}

/// Device license gatekeeper — checks Firebase Firestore for first-time
/// registration, then caches authorization permanently.
///
/// Strategy:
///   - First launch: MUST have internet → checks Firebase → caches forever
///   - Subsequent launches: uses cache (no internet needed)
///   - If internet is available: silently re-checks Firebase (for revocation)
///   - Cache persists until app is uninstalled
class DeviceLicense {
  DeviceLicense._();

  /// Prefs key of the cached old-style approval.
  static const cacheKey = 'device_license_authorized';

  static const unknownDeviceId = 'UNKNOWN_DEVICE_ID';

  /// How often the license is re-validated when the window regains focus.
  static const recheckInterval = Duration(hours: 6);

  /// Mixed into the cache token so a plain "true" in the prefs file is
  /// rejected. This is tamper-resistance, not cryptographic security.
  static const _cachePepper = 'showroom-pulse/license/v1';

  /// Cache value bound to this device: copying it from another PC or
  /// hand-editing the prefs file does not authorize the app.
  static String cacheToken(String deviceId, bool authorized) {
    final digest = sha256.convert(utf8.encode('$_cachePepper|$deviceId|$authorized'));
    return 'v1:$authorized:$digest';
  }

  /// Returns the cached decision, or null when there is no valid token.
  static bool? readCache(String? value, String deviceId) {
    if (value == null) return null;
    for (final authorized in const [true, false]) {
      if (value == cacheToken(deviceId, authorized)) return authorized;
    }
    return null;
  }

  /// Pure decision: remote answer when available, else the cache, else
  /// "needs internet". An unreadable device id is never authorized.
  static ({bool authorized, String deviceId, bool needsInternet}) decide({
    required String deviceId,
    required bool? cached,
    required bool? remote,
  }) {
    if (deviceId == unknownDeviceId || deviceId == 'UNSUPPORTED_PLATFORM') {
      return (authorized: false, deviceId: deviceId, needsInternet: false);
    }
    if (remote != null) return (authorized: remote, deviceId: deviceId, needsInternet: false);
    if (cached != null) return (authorized: cached, deviceId: deviceId, needsInternet: !cached);
    return (authorized: false, deviceId: deviceId, needsInternet: true);
  }

  static const _networkProbeHost = 'firestore.googleapis.com';

  static Future<bool> _hasInternetConnection() async {
    try {
      final lookup = await InternetAddress.lookup(_networkProbeHost)
          .timeout(const Duration(seconds: 2));
      return lookup.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _fetchRemoteAuthorization(String deviceId) async {
    final doc = await FirebaseFirestore.instance
        .collection('allowed_devices')
        .doc(deviceId)
        .get()
        .timeout(const Duration(seconds: 10));
    return doc.exists && (doc.data()?['active'] == true);
  }

  /// Unified authorization flow with online revalidation and cache fallback.
  ///
  /// Behavior:
  /// - If internet is available, always revalidate against Firebase.
  /// - If online check fails, fallback to cache if present.
  /// - If no cache and no internet, require internet for initial verification.
  /// - When [forceOnline] is true, skip cache shortcuts and try remote first.
  static Future<({bool authorized, String deviceId, bool needsInternet})>
      isDeviceAuthorized() async {
    final deviceId = await getDeviceUuid();
    final prefs = await SharedPreferences.getInstance();
    // Older versions stored a plain bool under the same key; it is ignored.
    final rawCache = prefs.get(cacheKey);
    final cached = readCache(rawCache is String ? rawCache : null, deviceId);

    bool? remote;
    if (deviceId != unknownDeviceId && await _hasInternetConnection()) {
      try {
        remote = await _fetchRemoteAuthorization(deviceId);
        await prefs.setString(cacheKey, cacheToken(deviceId, remote));
      } catch (_) {
        remote = null; // fall back to the cache
      }
    }
    return decide(deviceId: deviceId, cached: cached, remote: remote);
  }
}
