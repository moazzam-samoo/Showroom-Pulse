import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import 'license_banner.dart';
import 'license_code_dialog.dart';
import 'license_links.dart';
import 'signed_license.dart';
import '../../features/cloud/domain/cloud_status_service.dart';
import '../../features/cloud/domain/cloud_subscription.dart';

/// Settings → License: what this PC is licensed for, and renewal.
class LicenseSettingsView extends StatelessWidget {
  const LicenseSettingsView({super.key});

  static String stateLabel(LicenseState s) => switch (s) {
        LicenseState.active => 'Active',
        LicenseState.expiringSoon => 'Expiring soon',
        LicenseState.grace => 'Expired (grace period)',
        LicenseState.readOnly => 'Read-only',
        LicenseState.wrongDevice => 'For another PC',
        LicenseState.invalid => 'Not valid',
        LicenseState.none => 'No license code',
      };

  /// Lifetime only for a real Lifetime license; a trial or a fixed period
  /// shows its plan, and Valid until shows how long it runs.
  static String planLabel(LicenseData d) =>
      '${d.trial ? 'Free trial' : d.isLifetime ? 'Lifetime (works offline)' : d.plan == LicensePlan.online ? 'Online' : 'Offline'} · '
      '${d.branches} branch${d.branches == 1 ? '' : 'es'}';

  /// The Cloud plan next to the license, once the PC is online.
  static String? cloudLabel(CloudPlanStatus? s) => s == null ? null : '${s.title} · ${s.untilText}';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return Obx(() {
      final check = SignedLicense.current.value;
      final cloud = Get.isRegistered<CloudStatusService>()
          ? (Get.find<CloudStatusService>().subscription.value == null
              ? null
              : cloudLabel(Get.find<CloudStatusService>().status))
          : null;
      final data = check?.data;
      final state = check?.state ?? LicenseState.none;
      final ok = state == LicenseState.active;
      final stateColor = ok
          ? (isDark ? AppColors.darkSuccess : AppColors.lightSuccess)
          : state == LicenseState.expiringSoon
              ? (isDark ? AppColors.darkWarning : AppColors.lightWarning)
              : (isDark ? AppColors.darkError : AppColors.lightError);

      Widget row(String label, String value, {Key? key}) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                    width: 160,
                    child: Text(label, style: TextStyle(color: muted))),
                Expanded(
                    child: SelectableText(value,
                        key: key, style: TextStyle(color: text))),
              ],
            ),
          );

      return ListView(
        primary: false,
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text('License',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: text)),
          const SizedBox(height: AppSpacing.lg),
          const LicenseBanner(),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: stateColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                  data?.suspended == true ? 'Suspended' : stateLabel(state),
                  style: TextStyle(
                      color: stateColor, fontWeight: FontWeight.w600)),
            ),
          ]),
          const SizedBox(height: AppSpacing.md),
          if (data != null) ...[
            row('Showroom', data.showroom),
            row('License', data.licenseId),
            row('Plan', planLabel(data)),
            if (cloud != null) row('Cloud', cloud, key: const Key('license.cloud')),
            if (data.features.isNotEmpty)
              row('Extra features', data.features.join(', ')),
            row('Valid until', formatLicenseDate(data.validUntil)),
            if (data.trial && check!.daysLeft >= 0)
              row('Trial days left', '${check.daysLeft}',
                  key: const Key('license.trialDaysLeft')),
            if (!data.suspended)
              row(state == LicenseState.readOnly ? 'Read-only since' : 'Read-only starts',
                  formatLicenseDate(check!.graceEndsOn!.add(const Duration(days: 1)))),
          ] else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                check?.message.isNotEmpty == true
                    ? check!.message
                    : 'This PC uses the older activation. Send this PC\'s ID to '
                        'your provider to get a license code, then enter it here.',
                style: TextStyle(color: muted),
              ),
            ),
          const Divider(height: 32),
          Row(children: [
            Expanded(child: row("This PC's ID", SignedLicense.deviceId)),
            IconButton(
              tooltip: 'Copy ID',
              icon: const Icon(Icons.copy_rounded),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: SignedLicense.deviceId));
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('PC ID copied')));
              },
            ),
          ]),
          const SizedBox(height: AppSpacing.md),
          Wrap(spacing: 12, runSpacing: 12, children: [
            FilledButton.icon(
              key: const Key('enterLicenseCode'),
              onPressed: () => showLicenseCodeDialog(context),
              icon: const Icon(Icons.vpn_key_outlined),
              label: const Text('Enter code or import file'),
            ),
            OutlinedButton.icon(
              key: const Key('license.extend'),
              onPressed: () => LicenseLinks.open(
                  LicenseLinks.request(SignedLicense.deviceId, topic: 'extend')),
              icon: const Icon(Icons.event_repeat_outlined),
              label: Text(data?.trial == true ? 'Extend trial' : 'Renew / extend'),
            ),
            if (data?.isLifetime != true)
              OutlinedButton.icon(
                key: const Key('license.lifetime'),
                onPressed: () => LicenseLinks.open(
                    LicenseLinks.request(SignedLicense.deviceId, topic: 'lifetime')),
                icon: const Icon(Icons.all_inclusive_rounded),
                label: const Text('Buy Lifetime'),
              ),
            OutlinedButton.icon(
              onPressed: () => checkLicenseOnline(context),
              icon: const Icon(Icons.cloud_sync_outlined),
              label: const Text('Check online now'),
            ),
          ]),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Renewals published by your provider arrive by themselves when the '
            'PC is online (at start and every 6 hours). Offline, paste the '
            'renewal code. After expiry a paid license keeps working for '
            '${LicensePolicy.graceDays} days, a free trial turns read-only the '
            'next day: your data stays viewable and exportable. Extend and Buy '
            'Lifetime open the website with this PC\'s ID filled in.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
        ],
      );
    });
  }
}
// Authored by: Moazzam Samoo
