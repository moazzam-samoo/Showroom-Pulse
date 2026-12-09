import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../constants/app_colors.dart';
import '../license/license_links.dart';
import '../services/update/update_service.dart';

/// The Dashboard update pill (plan §12.8): one control whose text follows
/// [UpdateService.stage]. Hidden when there is nothing to say; nothing pops up
/// by itself.
class UpdatePill extends StatelessWidget {
  const UpdatePill({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<UpdateService>()) return const SizedBox.shrink();
    final u = Get.find<UpdateService>();
    return Obx(() {
      // read every value the pill depends on, so Obx tracks them
      final stage = u.stage.value;
      final offer = u.offer.value;
      final pct = u.progress.value;
      u.dismissedBuild.value;
      final updatedTo = u.updatedTo.value;
      if (!u.pillVisible) return const SizedBox.shrink();
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
      final error = isDark ? AppColors.darkError : AppColors.lightError;
      final success = isDark ? AppColors.darkSuccess : AppColors.lightSuccess;

      final (String label, Color color, VoidCallback? onTap, bool closable, bool solid) = switch (stage) {
        UpdateStage.available => (
            'Update available · Download & install',
            primary,
            u.download,
            !u.mustUpdate,
            false
          ),
        UpdateStage.downloading => ('Downloading ${(pct * 100).floor()}% · Cancel', primary, u.cancelDownload, false, false),
        UpdateStage.verifying => ('Preparing…', primary, null, false, false),
        UpdateStage.ready => (
            'Restart to update',
            primary,
            () {
              final busy = u.blockedReason;
              if (busy != null) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(busy)));
                return;
              }
              u.restartToUpdate();
            },
            false,
            true
          ),
        UpdateStage.backingUp => ('Backing up…', primary, null, false, false),
        UpdateStage.updated => (
            'Updated to $updatedTo · See what\'s new',
            success,
            () {
              LicenseLinks.open(UpdateService.notesUrl(updatedTo ?? ''));
              u.dismissUpdated();
            },
            true,
            false
          ),
        UpdateStage.failed => (
            u.message.value.startsWith('Install was cancelled') ? 'Install cancelled · Try again' : 'Update failed · Try again',
            error,
            u.retry,
            false,
            false
          ),
        _ => ('', primary, null, false, false),
      };

      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Tooltip(
          message: offer == null ? '' : 'Version ${offer.version} · ${offer.sizeText}',
          child: Material(
            color: solid ? color : color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              key: const Key('updatePill'),
              borderRadius: BorderRadius.circular(20),
              onTap: onTap,
              child: Container(
                padding: EdgeInsets.fromLTRB(12, 6, closable ? 4 : 12, 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color.withValues(alpha: 0.4)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(
                        stage == UpdateStage.updated
                            ? Icons.check_circle_outline
                            : stage == UpdateStage.failed
                                ? Icons.error_outline
                                : Icons.system_update_alt,
                        size: 16,
                        color: solid ? Colors.white : color,
                      ),
                      const SizedBox(width: 6),
                      Text(label,
                          key: const Key('updatePill.label'),
                          style: TextStyle(
                              color: solid ? Colors.white : color, fontSize: 12, fontWeight: FontWeight.w600)),
                      if (closable)
                        InkWell(
                          key: const Key('updatePill.close'),
                          onTap: stage == UpdateStage.updated ? u.dismissUpdated : u.dismiss,
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(Icons.close, size: 14, color: color),
                          ),
                        ),
                    ]),
                    if (stage == UpdateStage.downloading)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: SizedBox(
                          width: 160,
                          height: 2,
                          child: LinearProgressIndicator(value: pct, color: color, backgroundColor: color.withValues(alpha: 0.2)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}

// Authored by: Moazzam Samoo
