import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/license/license_settings_view.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';

/// Settings → License: what the PC has, offline and online (N13).
void main() {
  test('an offline license reads as Lifetime, not "Offline"', () {
    expect(LicenseSettingsView.planLabel(LicensePlan.offline, 1), 'Lifetime (works offline) · 1 branch');
    expect(LicenseSettingsView.planLabel(LicensePlan.online, 3), 'Online · 3 branches');
  });

  test('the Cloud row: the plan and its date once online, else nothing', () {
    expect(LicenseSettingsView.cloudLabel(null), isNull);
    final s = CloudSubscription(
            trialEndsAt: DateTime(2026, 12, 5), deleteAt: DateTime(2026, 12, 10), paidUntil: DateTime(2027, 12, 6), planName: 'Yearly').statusOn(DateTime(2026, 12, 6));
    expect(LicenseSettingsView.cloudLabel(s), 'Yearly · ${s.untilText}');
    expect(s.untilText, contains('6 Dec 2027'));
  });
}
// Authored by: Moazzam Samoo
