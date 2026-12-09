import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/app_version.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/license/license_links.dart';
import '../../../../core/services/update/update_service.dart';

/// Settings → Updates (WU01–WU08): the installed version, Check for updates
/// and the same states as the Dashboard pill, with the notes and details.
class UpdatesSettingsView extends StatelessWidget {
  const UpdatesSettingsView({super.key});

  static final _time = DateFormat('dd MMM yyyy, hh:mm a');

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final error = isDark ? AppColors.darkError : AppColors.lightError;
    final success = isDark ? AppColors.darkSuccess : AppColors.lightSuccess;
    final u = Get.isRegistered<UpdateService>() ? Get.find<UpdateService>() : null;

    Widget row(String label, String value, {Key? key}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 160, child: Text(label, style: TextStyle(color: muted))),
            Expanded(child: SelectableText(value, key: key, style: TextStyle(color: text))),
          ]),
        );

    Widget notes(String title, List<String> items) => items.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(color: text, fontWeight: FontWeight.w600)),
              for (final i in items) Text('•  $i', style: TextStyle(color: text)),
            ]),
          );

    return ListView(
      primary: false,
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text('Updates', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: text)),
        const SizedBox(height: AppSpacing.lg),
        row('Installed version', AppVersionInfo.label, key: const Key('updates.installed')),
        if (u == null)
          Text('Updates are not available in this build.', style: TextStyle(color: muted))
        else
          Obx(() {
            final stage = u.stage.value;
            final offer = u.offer.value;
            final pct = u.progress.value;
            final checked = u.lastChecked.value;
            final msg = u.message.value;
            final busyCheck = stage == UpdateStage.checking;
            final status = switch (stage) {
              UpdateStage.idle => 'Not checked yet.',
              UpdateStage.checking => 'Checking for updates…',
              UpdateStage.upToDate => 'You have the latest version.',
              UpdateStage.offline => msg,
              UpdateStage.available => 'Version ${offer?.version} is available (${offer?.sizeText}).',
              UpdateStage.downloading => 'Downloading ${(pct * 100).floor()}%…',
              UpdateStage.verifying => 'Checking the download (SHA-256 and signature)…',
              UpdateStage.ready => 'Version ${offer?.version} is downloaded and checked. Restart to update: '
                  'a backup is made first, the app closes, Windows asks for permission, and the app opens again.',
              UpdateStage.backingUp => 'Making the backup before the update…',
              UpdateStage.updated => 'Updated to ${u.updatedTo.value}.',
              UpdateStage.failed => msg,
            };
            final color = switch (stage) {
              UpdateStage.failed || UpdateStage.offline => error,
              UpdateStage.updated || UpdateStage.upToDate => success,
              _ => text,
            };
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              row('Last checked', checked == null ? '-' : _time.format(checked)),
              const SizedBox(height: AppSpacing.md),
              Container(
                key: const Key('updates.card'),
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  border: Border.all(color: muted.withValues(alpha: 0.3)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(status, key: const Key('updates.status'), style: TextStyle(color: color)),
                  if (stage == UpdateStage.downloading) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: pct, color: primary),
                  ],
                  if (offer != null &&
                      {UpdateStage.available, UpdateStage.downloading, UpdateStage.ready, UpdateStage.failed}.contains(stage)) ...[
                    const SizedBox(height: 8),
                    Text('${AppVersionInfo.version} → ${offer.version}',
                        style: TextStyle(color: text, fontWeight: FontWeight.w600)),
                    if (offer.release.summary.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(offer.release.summary, style: TextStyle(color: text)),
                      ),
                    notes("What's new", offer.release.whatsNew),
                    notes('Fixes', offer.release.fixes),
                    notes('Before updating', offer.release.beforeUpdating),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Wrap(spacing: 12, runSpacing: 12, children: [
                    if (stage == UpdateStage.available)
                      FilledButton.icon(
                        key: const Key('updates.download'),
                        onPressed: u.download,
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('Download & install'),
                      ),
                    if (stage == UpdateStage.downloading)
                      OutlinedButton(
                        key: const Key('updates.cancel'),
                        onPressed: u.cancelDownload,
                        child: const Text('Cancel'),
                      ),
                    if (stage == UpdateStage.ready)
                      FilledButton.icon(
                        key: const Key('updates.restart'),
                        onPressed: u.blockedReason != null ? null : u.restartToUpdate,
                        icon: const Icon(Icons.restart_alt_rounded),
                        label: Text(u.blockedReason ?? 'Restart to update'),
                      ),
                    if (stage == UpdateStage.failed)
                      FilledButton.icon(
                        key: const Key('updates.retry'),
                        onPressed: u.retry,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Try again'),
                      ),
                    if (stage == UpdateStage.updated)
                      OutlinedButton.icon(
                        onPressed: () => LicenseLinks.open(UpdateService.notesUrl(u.updatedTo.value ?? '')),
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text("See what's new"),
                      ),
                    OutlinedButton.icon(
                      key: const Key('updates.check'),
                      onPressed: busyCheck ||
                              {UpdateStage.downloading, UpdateStage.verifying, UpdateStage.backingUp}.contains(stage)
                          ? null
                          : () => u.check(manual: true),
                      icon: busyCheck
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.sync_rounded),
                      label: const Text('Check for updates'),
                    ),
                    TextButton.icon(
                      onPressed: () => LicenseLinks.open(Uri.parse(UpdateService.releasesPage)),
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: const Text('Download page'),
                    ),
                  ]),
                ]),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'The app checks at start and every 6 hours when online. Every download is checked '
                '(SHA-256 and the Showroom Pulse signature) before it can be installed, and a backup '
                'of your data is made first. Your data, settings and license stay the same. '
                'If the in-app update does not work, download the setup from the website.',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ]);
          }),
      ],
    );
  }
}

// Authored by: Moazzam Samoo
