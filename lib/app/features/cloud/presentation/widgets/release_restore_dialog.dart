import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';

import '../../domain/cloud_sync_service.dart';

/// "Send this restored data online?" (plan §4.6, release after restore).
/// After a backup or checkpoint restore or a factory reset the publisher
/// holds (`cloud_publish_hold`); only the owner's yes lets the PC's data
/// replace the online copy.
class ReleaseRestoreDialog extends StatefulWidget {
  const ReleaseRestoreDialog({super.key});

  static Future<void> show() async {
    if (!Get.isRegistered<CloudSyncService>() || Get.isDialogOpen == true) return;
    await Get.dialog<void>(const ReleaseRestoreDialog());
  }

  /// Opens it by itself, once per session, while the publish is held.
  static void maybePrompt() {
    if (Get.isRegistered<CloudSyncService>() && Get.find<CloudSyncService>().takeHeldPrompt()) show();
  }

  static String whatHappened(String reason) => switch (reason) {
        'backup restore' => "This PC's data was restored from a backup.",
        'checkpoint restore' => "This PC's data was rolled back to a checkpoint.",
        'factory reset' => 'This PC was reset: its database is now empty.',
        _ => "This PC's data was restored.",
      };

  @override
  State<ReleaseRestoreDialog> createState() => _ReleaseRestoreDialogState();
}

class _ReleaseRestoreDialogState extends State<ReleaseRestoreDialog> {
  bool busy = false;

  Future<void> _send() async {
    setState(() => busy = true);
    try {
      await Get.find<CloudSyncService>().sendRestored();
    } finally {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<CloudSyncService>();
    final reason = sync.held.value ?? '';
    final reset = reason == 'factory reset';
    final error = Theme.of(context).colorScheme.error;
    return AlertDialog(
      title: const Text('Send this restored data online?'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ReleaseRestoreDialog.whatHappened(reason), style: AppTypography.bodyBold()),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'The online copy and your phone still show the data from before. '
                'Sending makes the online copy the same as this PC: anything not on this PC is removed online.',
                style: AppTypography.body(),
              ),
              if (reset) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'This PC is empty, so sending empties the online copy too. '
                  'If the reset was a mistake, restore a backup first.',
                  style: AppTypography.bodyBold(color: error),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Your data on this PC is not changed either way. Not now: nothing is sent online until you '
                'allow it; click the sync icon to decide later.',
                style: AppTypography.bodyMedium(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('cloud.releaseLater'),
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Not now'),
        ),
        FilledButton(
          key: const Key('cloud.releaseSend'),
          style: reset ? FilledButton.styleFrom(backgroundColor: error) : null,
          onPressed: busy ? null : _send,
          child: busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(reset ? 'Empty the online copy' : 'Send restored data online'),
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
