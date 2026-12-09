import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_license/showroom_license.dart';

import 'device_license.dart';
import 'license_public_key.dart';

export 'package:showroom_license/showroom_license.dart'
    show LicenseCheck, LicenseData, LicenseException, LicensePlan, LicensePolicy, LicenseState;

/// Thrown by write operations when the license is past its grace period.
class LicenseReadOnlyException implements Exception {
  const LicenseReadOnlyException(this.check);
  final LicenseCheck check;

  @override
  String toString() {
    if (check.data?.suspended == true) {
      return 'Your license has been suspended by your provider. The app is '
          'read-only: you can view data and export a backup. Contact your '
          'provider to restore it (Settings → License).';
    }
    final until = check.data?.toJson()['until'];
    if (check.data?.trial == true) {
      return 'Your free trial ended on $until. The app is read-only: you can '
          'view data and export a backup. Extend the trial or buy Lifetime '
          '(Settings → License) to add or change records.';
    }
    return 'Your license expired on $until and the grace period is over. '
        'The app is read-only: you can view data and export a backup. '
        'Renew the license (Settings → License) to add or change records.';
  }
}

/// The signed license of this PC: loading, installing, online renewal and
/// the read-only guard. Works before GetX bindings exist (license gate).
class SignedLicense {
  SignedLicense._();

  static const tokenKey = 'license_token';
  static const lastSeenKey = 'license_last_seen_ms';

  /// Set once a signed license has opened the app on this PC. From then on
  /// the old `allowed_devices` check is never used here again.
  static const usedKey = 'license_used_device';

  /// The latest check; null until the first [load].
  static final current = Rxn<LicenseCheck>();

  /// This PC's id, set by [load].
  static String deviceId = '';

  // Seams for tests.
  static String publicKey = licensePublicKey;
  static DateTime Function() clock = DateTime.now;
  static Future<String?> Function(String deviceId) fetchRemote = _fetchFirestore;

  static Future<String?> _fetchFirestore(String deviceId) async {
    final doc = await FirebaseFirestore.instance
        .collection('licenses')
        .doc(deviceId)
        .get()
        .timeout(const Duration(seconds: 10));
    final token = doc.data()?['token'];
    return token is String ? token : null;
  }

  static LicenseCheck _evaluate(String? token, DateTime? lastSeen) =>
      LicensePolicy.evaluate(
        token: token,
        publicKey: publicKey,
        deviceId: deviceId,
        now: clock(),
        lastSeen: lastSeen,
      );

  static DateTime? _lastSeen(SharedPreferences prefs) {
    final ms = prefs.getInt(lastSeenKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  static Future<void> _remember(SharedPreferences prefs, LicenseCheck check) async {
    current.value = check;
    if (!check.allowsUse) return;
    await prefs.setString(usedKey, deviceId);
    // The old cached approval must not open the app if the license is removed.
    await prefs.setString(DeviceLicense.cacheKey, DeviceLicense.cacheToken(deviceId, false));
    final now = clock();
    final seen = _lastSeen(prefs);
    if (seen == null || now.isAfter(seen)) {
      await prefs.setInt(lastSeenKey, now.millisecondsSinceEpoch);
    }
  }

  /// Checks the stored license. With [online], first asks Firestore
  /// (`licenses/<device id>`) for a newer one: a genuine license for this PC
  /// published there replaces the stored one, so renewals arrive by
  /// themselves. Network errors fall back to the stored license.
  static Future<LicenseCheck> load(String device, {bool online = true}) async {
    deviceId = device;
    final prefs = await SharedPreferences.getInstance();
    final lastSeen = _lastSeen(prefs);
    var token = prefs.getString(tokenKey);
    if (online) {
      try {
        final remote = await fetchRemote(device);
        if (remote != null && remote.trim() != token?.trim()) {
          final remoteCheck = _evaluate(remote, lastSeen);
          final stored = token == null ? null : _evaluate(token, lastSeen).data;
          // A renewal typed in by hand may be newer than the online copy:
          // keep it. Same day or later online wins (renewals, suspensions).
          final storedIsNewer = stored != null &&
              remoteCheck.data != null &&
              stored.issuedAt.isAfter(remoteCheck.data!.issuedAt);
          if (remoteCheck.allowsUse && !storedIsNewer) {
            token = remote.trim();
            await prefs.setString(tokenKey, token);
          }
        }
      } catch (_) {
        // Offline or Firestore unavailable: use the stored license.
      }
    }
    final check = _evaluate(token, lastSeen);
    await _remember(prefs, check);
    return check;
  }

  /// Installs a license code or file content for this PC. Throws
  /// [LicenseException] with a user-facing message when it is refused.
  static Future<LicenseCheck> install(String token) async {
    final prefs = await SharedPreferences.getInstance();
    final check = _evaluate(token, _lastSeen(prefs));
    if (!check.allowsUse) {
      throw LicenseException(check.message.isNotEmpty
          ? check.message
          : 'This license code cannot be used on this PC.');
    }
    await prefs.setString(tokenKey, token.replaceAll(RegExp(r'\s'), ''));
    await _remember(prefs, check);
    return check;
  }

  /// Call before any write that adds or changes records.
  static void ensureWritable() {
    final check = current.value;
    if (check != null && check.data != null && !check.allowsWrites) {
      throw LicenseReadOnlyException(check);
    }
  }

  /// A signed license has been used on this PC before.
  static Future<bool> usedOnThisPc() async =>
      (await SharedPreferences.getInstance()).getString(usedKey) != null;

  static bool get isReadOnly => current.value?.state == LicenseState.readOnly;

  /// Feature keys sold to this client (custom work).
  static bool hasFeature(String key) => current.value?.data?.hasFeature(key) ?? false;

  /// Test helper: forget the state and restore the real seams.
  static void resetForTest() {
    current.value = null;
    deviceId = '';
    publicKey = licensePublicKey;
    clock = DateTime.now;
    fetchRemote = _fetchFirestore;
  }
}
// Authored by: Moazzam Samoo
