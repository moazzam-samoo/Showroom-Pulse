import 'device_license.dart';
import 'signed_license.dart';

typedef GateResult = ({bool authorized, String deviceId, bool needsInternet});

/// Decides whether the app may open on this PC.
///
/// 1. A signed license for this PC (checked offline, renewed online) opens
///    the app, read-only included: data is never locked away.
/// 2. Without one, the old Firestore device check (`allowed_devices`) decides,
///    so existing installations keep working until they get a signed license.
///    A PC that has used a signed license never goes back to the old check.
class LicenseGate {
  LicenseGate._();

  static Future<GateResult> resolve({
    Future<String> Function() readDeviceId = getDeviceUuid,
    Future<GateResult> Function() legacy = DeviceLicense.isDeviceAuthorized,
  }) async {
    final deviceId = await readDeviceId();
    if (deviceId == DeviceLicense.unknownDeviceId ||
        deviceId == 'UNSUPPORTED_PLATFORM') {
      return (authorized: false, deviceId: deviceId, needsInternet: false);
    }
    final signed = await SignedLicense.load(deviceId);
    if (signed.allowsUse) {
      return (authorized: true, deviceId: deviceId, needsInternet: false);
    }
    // Once a signed license was used here, removing or damaging it must not
    // reopen the app through the old check.
    if (await SignedLicense.usedOnThisPc()) {
      return (authorized: false, deviceId: deviceId, needsInternet: false);
    }
    return legacy();
  }
}
// Authored by: Moazzam Samoo
