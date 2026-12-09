import 'package:flutter/material.dart';

import '../../core/theme/sp_tokens.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/sync_status.dart';
import '../../state/app_scenarios.dart';
import '../../state/mock_app_controller.dart';

class CustomerBlockedView extends StatelessWidget {
  const CustomerBlockedView(
      {super.key, required this.controller, this.profile = false});

  final MockAppController controller;
  final bool profile;

  @override
  Widget build(BuildContext context) {
    final sync = controller.syncScenario;
    final block = controller.pcBlock;
    final Widget state;
    if (controller.isOnlineCopyDeleted) {
      state = SpStateView.empty(
        icon: Icons.cloud_off_rounded,
        title: 'Online copy deleted',
        message: 'Go Online again on your Windows PC to load customer records.',
      );
    } else if (block != null) {
      final needsUpdate = block == PcBlock.needsPcUpdate;
      state = SpStateView.empty(
        icon: Icons.hourglass_empty_rounded,
        title: needsUpdate
            ? 'Update Showroom Pulse on your PC'
            : 'Waiting for your PC',
        message: needsUpdate
            ? 'Install the latest Showroom Pulse on your PC to load customers.'
            : 'Keep Showroom Pulse open on your PC until its first upload finishes.',
        actionLabel: 'Check Again',
        onAction: controller.pullToRefresh,
      );
    } else if (sync == SyncScenario.offlineNoCache ||
        sync == SyncScenario.errorRetry) {
      final offline = sync == SyncScenario.offlineNoCache;
      state = SpStateView.error(
        title: offline ? 'Offline: No saved data' : 'Unable to load customers',
        message: offline
            ? 'Connect to the internet to load customer records onto this phone.'
            : 'Try refreshing to load the latest customer records.',
        onRetry: controller.pullToRefresh,
      );
    } else {
      state = SpStateView.loading(
          message: profile
              ? 'Loading customer profile...'
              : 'Loading customer directory...');
    }
    return Center(
        child: Padding(
            padding: const EdgeInsets.all(SpTokens.space16), child: state));
  }
}

class CustomerCacheBanner extends StatelessWidget {
  const CustomerCacheBanner(
      {super.key, required this.controller, this.profile = false});

  final MockAppController controller;
  final bool profile;

  @override
  Widget build(BuildContext context) {
    final scope = profile ? 'customer profile' : 'customers';
    final savedAt = SpFormatters.formatShortDateTime(
        controller.currentWorkspace.lastUpdated);
    final banner = switch (controller.syncScenario) {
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
// Authored by: Moazzam Samoo
