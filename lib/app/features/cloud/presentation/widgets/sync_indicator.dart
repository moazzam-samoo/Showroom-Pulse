import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';

import '../../domain/cloud_sync_service.dart';
import 'release_restore_dialog.dart';

/// Synced, Offline or Needs attention (plan §4.6). Compact (an icon with a
/// tooltip) in the sidebar; [expanded] shows the words too. Tapping it
/// syncs now. Nothing shows until the showroom is online.
class SyncIndicator extends StatelessWidget {
  const SyncIndicator({super.key, this.expanded = false});
  final bool expanded;

  static (IconData, Color) look(SyncIndicatorState s, ColorScheme scheme) => switch (s) {
        SyncIndicatorState.synced => (Icons.cloud_done, Colors.green),
        SyncIndicatorState.syncing => (Icons.cloud_sync, scheme.primary),
        SyncIndicatorState.offline => (Icons.cloud_off, Colors.orange),
        SyncIndicatorState.needsAttention => (Icons.error_outline, scheme.error),
        SyncIndicatorState.hidden => (Icons.cloud_outlined, scheme.onSurface),
      };

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<CloudSyncService>()) return const SizedBox.shrink();
    final s = Get.find<CloudSyncService>();
    return Obx(() {
      final state = s.state.value;
      if (state == SyncIndicatorState.hidden) return const SizedBox.shrink();
      final (icon, color) = look(state, Theme.of(context).colorScheme);
      final last = s.lastSynced.value;
      final details = [
        s.label,
        if (s.message.value.isNotEmpty) s.message.value,
        if (last != null) 'Last synced ${DateFormat('d MMM, h:mm a').format(last)}',
        s.held.value != null ? 'Click to decide.' : 'Click to sync now.',
      ].join('\n');
      final iconWidget = Icon(icon, color: color, size: expanded ? 22 : 20);
      return Tooltip(
        message: details,
        child: InkWell(
          key: const Key('cloud.syncIndicator'),
          borderRadius: BorderRadius.circular(8),
          onTap: state == SyncIndicatorState.syncing
              ? null
              : s.held.value != null
                  ? ReleaseRestoreDialog.show
                  : s.syncNow,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: expanded
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    iconWidget,
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.label, style: AppTypography.bodyBold(color: color)),
                        if (s.message.value.isNotEmpty) Text(s.message.value, style: AppTypography.body()),
                      ]),
                    ),
                  ])
                : iconWidget,
          ),
        ),
      );
    });
  }
}

/// Dashboard header: the sync state with the last sync time, and a button
/// to sync by hand. Shown only while the PC is online.
class SyncStatusChip extends StatelessWidget {
  const SyncStatusChip({super.key});

  static String when(DateTime t, DateTime now) =>
      DateUtils.isSameDay(t, now) ? DateFormat('h:mm a').format(t) : DateFormat('d MMM, h:mm a').format(t);

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<CloudSyncService>()) return const SizedBox.shrink();
    final s = Get.find<CloudSyncService>();
    return Obx(() {
      final state = s.state.value;
      if (state == SyncIndicatorState.hidden) return const SizedBox.shrink();
      final (icon, color) = SyncIndicator.look(state, Theme.of(context).colorScheme);
      final last = s.lastSynced.value;
      final busy = state == SyncIndicatorState.syncing;
      final text = busy || last == null ? s.label : '${s.label} · ${when(last, DateTime.now())}';
      return Tooltip(
        message: [if (s.message.value.isNotEmpty) s.message.value, 'Online copy of this PC']
            .join('\n'),
        child: Container(
          padding: const EdgeInsets.only(left: 12, right: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 6),
            Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w500)),
            IconButton(
              key: const Key('dashboard.syncNow'),
              tooltip: 'Sync now',
              visualDensity: VisualDensity.compact,
              iconSize: 16,
              color: color,
              icon: busy
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: color))
                  : const Icon(Icons.sync),
              onPressed: busy ? null : (s.held.value != null ? ReleaseRestoreDialog.show : s.syncNow),
            ),
          ]),
        ),
      );
    });
  }
}
// Authored by: Moazzam Samoo
