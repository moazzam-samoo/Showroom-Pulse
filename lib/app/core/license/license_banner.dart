import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../constants/app_colors.dart';
import 'license_code_dialog.dart';
import 'license_links.dart';
import 'signed_license.dart';

final _date = DateFormat('dd MMM yyyy');

String formatLicenseDate(DateTime d) => _date.format(d);

/// Text and severity of the license banner, or null when nothing to say.
({String text, bool severe})? licenseBannerMessage(LicenseCheck? check) {
  final data = check?.data;
  if (check == null || data == null) return null;
  final until = formatLicenseDate(data.validUntil);
  final clock = check.clockMovedBack
      ? ' The PC date is earlier than before; please correct the clock.'
      : '';
  switch (check.state) {
    case LicenseState.expiringSoon when data.trial:
      final days = check.daysLeft == 0
          ? 'last day today'
          : '${check.daysLeft} day${check.daysLeft == 1 ? '' : 's'} left';
      return (
        text: 'Free trial: $days (until $until). Extend it or buy Lifetime to keep adding '
            'records; after the trial the app turns read-only.$clock',
        severe: check.daysLeft <= 3,
      );
    case LicenseState.expiringSoon:
      final days = check.daysLeft == 0
          ? 'last day today'
          : '${check.daysLeft} day${check.daysLeft == 1 ? '' : 's'} left';
      return (
        text: 'Your license expires on $until ($days). Renew it to keep adding records.$clock',
        severe: false,
      );
    case LicenseState.grace:
      return (
        text: 'Your license expired on $until. ${check.graceDaysLeft} '
            'day${check.graceDaysLeft == 1 ? '' : 's'} left before the app turns read-only.$clock',
        severe: true,
      );
    case LicenseState.readOnly when data.suspended:
      return (
        text: 'Read-only: your license has been suspended by your provider. You can view '
            'data and export a backup; contact your provider to restore it.$clock',
        severe: true,
      );
    case LicenseState.readOnly when data.trial:
      return (
        text: 'Read-only: your free trial ended on $until. You can view data and export a '
            'backup; extend the trial or buy Lifetime to add or change records.$clock',
        severe: true,
      );
    case LicenseState.readOnly:
      return (
        text: 'Read-only: your license expired on $until. You can view data and '
            'export a backup; renew to add or change records.$clock',
        severe: true,
      );
    default:
      return null;
  }
}

/// Shown at the top of the dashboard when the license needs attention.
class LicenseBanner extends StatelessWidget {
  const LicenseBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final message = licenseBannerMessage(SignedLicense.current.value);
      final data = SignedLicense.current.value?.data;
      if (message == null) return const SizedBox.shrink();
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final color = message.severe
          ? (isDark ? AppColors.darkError : AppColors.lightError)
          : (isDark ? AppColors.darkWarning : AppColors.lightWarning);
      return Container(
        key: const Key('licenseBanner'),
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          border: Border.all(color: color.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.verified_user_outlined, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(message.text, style: TextStyle(color: color)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    TextButton(
                      onPressed: () => _checkOnline(context),
                      child: const Text('Check online'),
                    ),
                    TextButton(
                      key: const Key('licenseBanner.extend'),
                      onPressed: () => LicenseLinks.open(LicenseLinks.request(
                          SignedLicense.deviceId,
                          topic: 'extend')),
                      child: Text(data?.trial == true ? 'Extend trial' : 'Renew'),
                    ),
                    if (data?.isLifetime != true)
                      TextButton(
                        key: const Key('licenseBanner.lifetime'),
                        onPressed: () => LicenseLinks.open(LicenseLinks.request(
                            SignedLicense.deviceId,
                            topic: 'lifetime')),
                        child: const Text('Buy Lifetime'),
                      ),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: color),
                      onPressed: () => showLicenseCodeDialog(context),
                      child: const Text('Enter renewal code'),
                    ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// Asks Firestore for a renewed license now and reports the result.
Future<void> _checkOnline(BuildContext context) async {
  final before = SignedLicense.current.value?.data?.validUntil;
  final check = await SignedLicense.load(SignedLicense.deviceId);
  if (!context.mounted) return;
  final after = check.data?.validUntil;
  final renewed = after != null && (before == null || after.isAfter(before));
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(renewed
        ? 'License renewed until ${formatLicenseDate(after)}.'
        : 'No newer license found online. If you just paid, try again in a few minutes or enter the renewal code.'),
  ));
}

Future<void> checkLicenseOnline(BuildContext context) => _checkOnline(context);
// Authored by: Moazzam Samoo
