import 'package:flutter/material.dart';
import 'package:showroom_domain/showroom_domain.dart';

import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../core/widgets/sp_sync_subtitle.dart';
import '../../data/sync_status.dart';
import '../../state/app_scenarios.dart';
import '../../state/mock_app_controller.dart';

class InstallmentStatusBadge extends StatelessWidget {
  const InstallmentStatusBadge(
      {super.key,
      required this.label,
      required this.status,
      this.dueToday = false});

  final String label;
  final ContractStatusEnum status;
  final bool dueToday;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      ContractStatusEnum.completed => const Color(0xFF166534),
      ContractStatusEnum.overdue ||
      ContractStatusEnum.defaulted =>
        const Color(0xFF991B1B),
      ContractStatusEnum.partiallyPaid => const Color(0xFF854D0E),
      _ when dueToday => const Color(0xFF854D0E),
      _ => SpColors.navy,
    };
    return SpStatusBadge(label: label, filledColor: color);
  }
}

class InstallmentBlockedView extends StatelessWidget {
  const InstallmentBlockedView(
      {super.key, required this.controller, this.detail = false});

  final MockAppController controller;
  final bool detail;

  @override
  Widget build(BuildContext context) {
    final block = controller.pcBlock;
    final sync = controller.syncScenario;
    final Widget state;
    if (controller.isOnlineCopyDeleted) {
      state = SpStateView.empty(
        icon: Icons.cloud_off_rounded,
        title: 'Online copy deleted',
        message:
            'Go Online again on your Windows PC to load installment contracts.',
      );
    } else if (block != null) {
      final needsUpdate = block == PcBlock.needsPcUpdate;
      state = SpStateView.empty(
        icon: Icons.hourglass_empty_rounded,
        title: needsUpdate
            ? 'Update Showroom Pulse on your PC'
            : 'Waiting for your PC',
        message: needsUpdate
            ? 'Install the latest Showroom Pulse on your PC to load contracts.'
            : 'Keep Showroom Pulse open on your PC until its first upload finishes.',
        actionLabel: 'Check Again',
        onAction: controller.pullToRefresh,
      );
    } else if (sync == SyncScenario.offlineNoCache ||
        sync == SyncScenario.errorRetry) {
      final offline = sync == SyncScenario.offlineNoCache;
      state = SpStateView.error(
        title: offline ? 'Offline: No saved data' : 'Unable to load contracts',
        message: offline
            ? 'Connect to the internet to load contracts onto this phone.'
            : 'Try refreshing to load the latest contracts.',
        onRetry: controller.pullToRefresh,
      );
    } else {
      state = SpStateView.loading(
        message: detail
            ? 'Loading contract statement...'
            : 'Loading installment contracts...',
      );
    }

    return Center(
      child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16), child: state),
    );
  }
}

class InstallmentCacheBanner extends StatelessWidget {
  const InstallmentCacheBanner(
      {super.key, required this.controller, this.detail = false});

  final MockAppController controller;
  final bool detail;

  @override
  Widget build(BuildContext context) {
    final sync = controller.syncScenario;
    final savedAt = SpFormatters.formatShortDateTime(
        controller.currentWorkspace.lastUpdated);
    final scope = detail ? 'contract' : 'contracts';
    final banner = switch (sync) {
      SyncScenario.offlineCached => SpStatusBanner(
          message: 'Offline. Showing saved $scope as of $savedAt.',
          icon: Icons.cloud_off_rounded,
          tone: SpBannerTone.warning,
        ),
      SyncScenario.errorRetry => SpStatusBanner(
          message: 'Could not refresh. Showing the last saved copy.',
          icon: Icons.error_outline_rounded,
          tone: SpBannerTone.error,
          actionLabel: 'Retry',
          onAction: controller.pullToRefresh,
        ),
      _ => null,
    };
    if (banner == null) return const SizedBox.shrink();
    return Padding(
        padding: const EdgeInsets.only(bottom: SpTokens.space12),
        child: banner);
  }
}

class ContractSyncSubtitle extends StatelessWidget {
  const ContractSyncSubtitle({super.key, required this.controller});

  final MockAppController controller;

  @override
  Widget build(BuildContext context) {
    final (label, icon, color) = switch (controller.syncScenario) {
      SyncScenario.offlineCached => (
          'Offline cached',
          Icons.cloud_off_rounded,
          SpColors.warningText
        ),
      SyncScenario.staleOverOneDay => (
          'Update needed',
          Icons.schedule_rounded,
          SpColors.warningText
        ),
      SyncScenario.cloudTurnedOff => (
          'Cloud off',
          Icons.cloud_off_outlined,
          SpColors.warningText
        ),
      SyncScenario.errorRetry => (
          'Sync failed',
          Icons.error_outline_rounded,
          SpColors.errorText
        ),
      _ => (
          controller.isDemo ? 'Sample data' : 'Synced',
          Icons.cloud_done_outlined,
          SpColors.successText
        ),
    };
    final ws = controller.currentWorkspace;
    return SpSyncSubtitle(
      branchName: ws.branchName,
      statusText: SpFormatters.formatShortDateTime(ws.lastUpdated),
      statusHighlight: label,
      highlightColor: color,
      icon: icon,
    );
  }
}
// Authored by: Moazzam Samoo
