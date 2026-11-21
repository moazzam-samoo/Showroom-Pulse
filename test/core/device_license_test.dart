import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/license/device_license.dart';

void main() {
  const id = 'ABCD-1234';

  group('cache token', () {
    test('round-trips for the same device', () {
      final token = DeviceLicense.cacheToken(id, true);
      expect(DeviceLicense.readCache(token, id), isTrue);
      expect(DeviceLicense.readCache(DeviceLicense.cacheToken(id, false), id), isFalse);
    });

    test('a token copied from another device is not accepted', () {
      final token = DeviceLicense.cacheToken('OTHER-PC', true);
      expect(DeviceLicense.readCache(token, id), isNull);
    });

    test('a hand-edited value is not accepted', () {
      expect(DeviceLicense.readCache('true', id), isNull);
      expect(DeviceLicense.readCache(null, id), isNull);
    });
  });

  group('decide', () {
    test('remote answer wins when online', () {
      final r = DeviceLicense.decide(deviceId: id, cached: true, remote: false);
      expect(r.authorized, isFalse);
      expect(r.needsInternet, isFalse);
    });

    test('falls back to the cache when offline or the check fails', () {
      expect(DeviceLicense.decide(deviceId: id, cached: true, remote: null).authorized, isTrue);
    });

    test('first run without internet asks for internet', () {
      final r = DeviceLicense.decide(deviceId: id, cached: null, remote: null);
      expect(r.authorized, isFalse);
      expect(r.needsInternet, isTrue);
    });

    test('an unknown device id is never authorized', () {
      final r = DeviceLicense.decide(
          deviceId: DeviceLicense.unknownDeviceId, cached: true, remote: true);
      expect(r.authorized, isFalse);
    });
  });

  test('re-checks on focus at most every 6 hours', () {
    expect(DeviceLicense.recheckInterval, const Duration(hours: 6));
  });
}
