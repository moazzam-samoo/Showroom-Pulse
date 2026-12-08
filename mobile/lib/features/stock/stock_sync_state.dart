import 'package:flutter/material.dart';

import '../../core/theme/sp_tokens.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/sync_status.dart';
import '../../state/app_scenarios.dart';
import '../../state/mock_app_controller.dart';

class StockBlockedView extends StatelessWidget {
  const StockBlockedView({super.key, required this.controller});

  final MockAppController controller;

  @override
  Widget build(BuildContext context) {
    final sync = controller.syncScenario;
    final block = controller.pcBlock;
    final Widget state;
    if (controller.isOnlineCopyDeleted) {
      state = SpStateView.empty(
        icon: Icons.cloud_off_rounded,
        title: 'Online copy deleted',
        message:
            'Stock is unavailable until you Go Online again on your Windows PC.',
      );
    } else if (block != null) {
      final needsUpdate = block == PcBlock.needsPcUpdate;
      state = SpStateView.empty(
        icon: Icons.hourglass_empty_rounded,
        title: needsUpdate
            ? 'Update Showroom Pulse on your PC'
            : 'Waiting for your PC',
        message: needsUpdate
            ? 'Install the latest Showroom Pulse on your PC to load stock.'
            : 'Keep Showroom Pulse open on your PC until its first upload finishes.',
        actionLabel: 'Check Again',
        onAction: controller.pullToRefresh,
      );
    } else if (sync == SyncScenario.offlineNoCache) {
      state = SpStateView.error(
        title: 'Offline: No saved data',
        message: 'Connect to the internet to load stock onto this phone.',
        onRetry: controller.pullToRefresh,
      );
    } else if (sync == SyncScenario.errorRetry) {
      state = SpStateView.error(
        title: 'Unable to load stock',
        message: 'Try refreshing to load stock onto this phone.',
        onRetry: controller.pullToRefresh,
      );
    } else {
      state = SpStateView.loading(message: 'Loading stock...');
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(SpTokens.space16),
        child: state,
      ),
    );
  }
}

class StockCacheBanner extends StatelessWidget {
  const StockCacheBanner({super.key, required this.controller});

  final MockAppController controller;

  @override
  Widget build(BuildContext context) {
    final lastUpdated = controller.currentWorkspace.lastUpdated;
    final savedAt = SpFormatters.formatShortDateTime(lastUpdated);
    final Widget banner;
    switch (controller.syncScenario) {
      case SyncScenario.offlineCached:
        banner = SpStatusBanner(
          message: 'Offline. Showing saved stock as of $savedAt.',
          icon: Icons.cloud_off_rounded,
          tone: SpBannerTone.warning,
        );
      case SyncScenario.errorRetry:
        banner = SpStatusBanner(
          message: 'Could not refresh. Showing the last saved copy.',
          icon: Icons.error_outline_rounded,
          tone: SpBannerTone.error,
          actionLabel: 'Retry',
          onAction: controller.pullToRefresh,
        );
      case SyncScenario.staleOverOneDay:
        banner = SpStatusBanner(
          message: 'Stock was last updated on $savedAt.',
          icon: Icons.schedule_rounded,
          tone: SpBannerTone.warning,
        );
      case SyncScenario.cloudTurnedOff:
        banner = const SpStatusBanner(
          message: 'Cloud is off on your PC. Showing saved stock.',
          icon: Icons.cloud_off_outlined,
          tone: SpBannerTone.warning,
        );
      default:
        return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: SpTokens.space12),
      child: banner,
    );
  }
}
// Authored by: Moazzam Samoo
