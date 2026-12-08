import 'package:flutter/material.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../data/models/alert_record.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  void _handleAlertTap(
    BuildContext context,
    MockAppController controller,
    AlertRecord alert,
  ) {
    controller.markAlertRead(alert.id);
    if (alert.contractUid != null) {
      SpWorkspaceNavigator.openContractDetail(
        context,
        contractUid: alert.contractUid!,
      );
      return;
    }
    if (alert.kind == AlertKind.billing) {
      SpWorkspaceNavigator.openSettings(context);
      return;
    }
    if (controller.ownerSource != null) {
      controller.setTabIndex(0);
      Navigator.maybePop(context);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${alert.title} (sample alert)'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    final isDeleted = controller.isOnlineCopyDeleted;
    final hasSnapshot = !isDeleted && controller.showsCachedData;
    final alerts = hasSnapshot && !controller.simulateEmptyAlerts
        ? ds.alerts
        : const <AlertRecord>[];
    final todayAlerts = alerts.where((a) => a.isTodayGroup).toList();
    final earlierAlerts = alerts.where((a) => !a.isTodayGroup).toList();
    final unreadCount = hasSnapshot ? ws.unreadAlertCount : 0;
    final (emptyIcon, emptyTitle, emptyMessage) =
        switch ((isDeleted, hasSnapshot)) {
      (true, _) => (
          Icons.cloud_off_rounded,
          'Online copy deleted',
          'Open Windows: Settings → Cloud → Go Online to send the latest showroom data.',
        ),
      (_, false) => (
          Icons.cloud_off_rounded,
          'Offline: No saved data',
          'Connect to the internet to load alerts for ${ds.branchName}.',
        ),
      _ => (
          Icons.notifications_none_rounded,
          'All caught up',
          'No due EMI or sync alerts for ${ds.branchName} right now.',
        ),
    };

    return Scaffold(
      appBar: SpAppBar(
        title: 'Alerts',
        subtitle: hasSnapshot
            ? '${ds.branchName} · $unreadCount unread'
            : ds.branchName,
        showBack: true,
        actions: [
          if (alerts.isNotEmpty)
            TextButton(
              onPressed: unreadCount > 0 ? controller.markAllAlertsRead : null,
              style: TextButton.styleFrom(
                foregroundColor: SpColors.navy,
                minimumSize: const Size(
                  SpTokens.minTouchTarget,
                  SpTokens.minTouchTarget,
                ),
              ),
              child: Text(
                'Mark all read',
                style: SpTypography.bodyStrong.copyWith(
                  color:
                      unreadCount > 0 ? SpColors.navy : SpColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
      body: alerts.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(SpTokens.space16),
                child: SpStateView.empty(
                  icon: emptyIcon,
                  title: emptyTitle,
                  message: emptyMessage,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(SpTokens.space16),
              children: [
                if (todayAlerts.isNotEmpty) ...[
                  _AlertGroupHeader(label: 'Today · ${SpFormatters.formatDate(ds.clock.now())}'),
                  const Divider(height: 1),
                  for (final alert in todayAlerts)
                    _AlertItemRow(
                      alert: alert,
                      isRead: ws.isAlertRead(alert.id),
                      onTap: () => _handleAlertTap(context, controller, alert),
                      onToggleRead: () => controller.toggleAlertRead(alert.id),
                    ),
                ],
                if (earlierAlerts.isNotEmpty) ...[
                  if (todayAlerts.isNotEmpty)
                    const SizedBox(height: SpTokens.space24),
                  const _AlertGroupHeader(label: 'Earlier'),
                  const Divider(height: 1),
                  for (final alert in earlierAlerts)
                    _AlertItemRow(
                      alert: alert,
                      isRead: ws.isAlertRead(alert.id),
                      onTap: () => _handleAlertTap(context, controller, alert),
                      onToggleRead: () => controller.toggleAlertRead(alert.id),
                    ),
                ],
              ],
            ),
    );
  }
}

class _AlertGroupHeader extends StatelessWidget {
  const _AlertGroupHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: SpTokens.space8),
      child: Text(
        label,
        style: SpTypography.labelSm.copyWith(color: SpColors.textSecondary),
      ),
    );
  }
}

class _AlertItemRow extends StatelessWidget {
  const _AlertItemRow({
    required this.alert,
    required this.isRead,
    required this.onTap,
    required this.onToggleRead,
  });

  final AlertRecord alert;
  final bool isRead;
  final VoidCallback onTap;
  final VoidCallback onToggleRead;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: SpColors.white,
          child: InkWell(
            onTap: onTap,
            splashColor: SpColors.surfaceSelected,
            highlightColor: SpColors.surfaceSelected,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: SpTokens.space12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 24,
                    child: Center(
                      child: isRead
                          ? const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 18,
                              color: SpColors.textSecondary,
                            )
                          : Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: SpColors.cyan,
                                shape: BoxShape.circle,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: SpTokens.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          alert.title,
                          style: isRead
                              ? SpTypography.bodyMd
                              : SpTypography.bodyStrong,
                        ),
                        const SizedBox(height: SpTokens.space4),
                        Text(
                          alert.subtitle,
                          style: SpTypography.labelSm,
                        ),
                      ],
                    ),
                  ),
                  if (alert.amountPaisa != null) ...[
                    const SizedBox(width: SpTokens.space8),
                    SpAmountText(
                      SpFormatters.formatPkr(alert.amountPaisa!),
                      style: SpTypography.bodyStrong,
                    ),
                  ],
                  const SizedBox(width: SpTokens.space4),
                  IconButton(
                    tooltip: isRead ? 'Mark unread' : 'Mark read',
                    onPressed: onToggleRead,
                    icon: Icon(
                      isRead
                          ? Icons.mark_email_unread_outlined
                          : Icons.done_rounded,
                      size: 18,
                      color: SpColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
