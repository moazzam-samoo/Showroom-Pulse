import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/license/license_settings_view.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';

/// Settings → License: what the PC has, offline and online (N13).
void main() {
  test('Lifetime only for a lifetime license; a trial shows its plan, not Lifetime', () {
    LicenseData data(LicensePlan plan, DateTime until, int branches) => LicenseData(
        licenseId: 'L', showroom: 'S', devices: const ['PC'], plan: plan, branches: branches,
        features: const [], issuedAt: DateTime.utc(2026, 12, 9), validUntil: until);
    expect(LicenseSettingsView.planLabel(data(LicensePlan.offline, LicenseData.lifetimeUntil, 1)),
        'Lifetime (works offline) · 1 branch');
    expect(LicenseSettingsView.planLabel(data(LicensePlan.offline, DateTime.utc(2026, 12, 24), 1)),
        'Offline · 1 branch');
    expect(LicenseSettingsView.planLabel(data(LicensePlan.online, DateTime.utc(2027, 12, 9), 3)),
        'Online · 3 branches');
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
