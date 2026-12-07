import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_debug_sheet.dart';
import '../../core/widgets/sp_kpi_card.dart';
import '../../core/widgets/sp_list_row.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../core/widgets/sp_sync_subtitle.dart';
import '../../data/fixtures/fixture_clock.dart';
import '../../data/fixtures/fixture_ledger_builder.dart';
import '../../data/models/sale_record.dart';
import '../../data/models/subscription_info.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class OwnerHomeScreen extends StatelessWidget {
  const OwnerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    final sync = controller.syncScenario;
    final isDeleted = sync == SyncScenario.onlineCopyDeleted ||
        (!controller.isDemo && controller.cloudPlanKind == CloudPlanKind.deleted);
    final needsPlanAttention = !controller.isDemo &&
        (controller.cloudPlanKind == CloudPlanKind.expired ||
            controller.cloudPlanKind == CloudPlanKind.unpaid);

    final (
      IconData syncIcon,
      String? syncHighlight,
      Color? syncHighlightColor,
      Color syncIconColor,
      String syncText,
    ) = isDeleted
        ? (
            Icons.error_outline_rounded,
            'Needs attention',
            SpColors.errorText,
            SpColors.errorText,
            'Copy deleted',
          )
        : switch (sync) {
            SyncScenario.synced => needsPlanAttention
                ? (
                    Icons.error_outline_rounded,
                    'Needs attention',
                    SpColors.errorText,
                    SpColors.errorText,
                    SpFormatters.formatShortDateTime(ws.lastUpdated),
                  )
                : (
                    Icons.cloud_done_outlined,
                    'Synced',
                    SpColors.successText,
                    SpColors.successText,
                    SpFormatters.formatShortDateTime(ws.lastUpdated),
                  ),
            SyncScenario.offlineCached => (
                Icons.cloud_off_rounded,
                'Offline',
                SpColors.warningText,
                SpColors.warningText,
                SpFormatters.formatShortDateTime(ws.lastUpdated),
              ),
            SyncScenario.staleOverOneDay => (
                Icons.schedule_rounded,
                'Offline',
                SpColors.warningText,
                SpColors.warningText,
                '08 Dec, 4:12 pm',
              ),
            SyncScenario.cloudTurnedOff => (
                Icons.cloud_off_outlined,
                'Offline',
                SpColors.warningText,
                SpColors.warningText,
                'Cloud off on PC',
              ),
            SyncScenario.offlineNoCache => (
                Icons.wifi_off_rounded,
                'Needs attention',
                SpColors.errorText,
                SpColors.errorText,
                'No snapshot',
              ),
            SyncScenario.onlineCopyDeleted => (
                Icons.error_outline_rounded,
                'Needs attention',
                SpColors.errorText,
                SpColors.errorText,
                'Copy deleted',
              ),
            SyncScenario.loading => (
                Icons.sync_rounded,
                null,
                null,
                SpColors.textSecondary,
                'Refreshing snapshot...',
              ),
            SyncScenario.errorRetry => (
                Icons.error_outline_rounded,
                'Needs attention',
                SpColors.errorText,
                SpColors.errorText,
                'Sync failed',
              ),
          };

    return Scaffold(
      appBar: SpAppBar(
        title: ds.showroomName,
        subtitleWidget: SpSyncSubtitle(
          branchName: ds.branchName,
          icon: syncIcon,
          statusHighlight: syncHighlight,
          highlightColor: syncHighlightColor,
          iconColor: syncIconColor,
          statusText: syncText,
        ),
        actions: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                tooltip: 'Alerts',
                onPressed: isDeleted || sync == SyncScenario.offlineNoCache
                    ? null
                    : () => SpWorkspaceNavigator.openAlerts(context),
                icon: const Icon(Icons.notifications_none_rounded),
              ),
              if (ws.unreadAlertCount > 0 &&
                  !isDeleted &&
                  sync != SyncScenario.offlineNoCache)
                Positioned(
                  right: 11,
                  top: 11,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: SpColors.cyan,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          if (kDebugMode)
            IconButton(
              tooltip: 'Preview Scenarios',
              onPressed: () => SpDebugSheet.show(context),
              icon: const Icon(Icons.tune_rounded),
            ),
        ],
      ),
      body: _buildBody(
        context,
        controller: controller,
        ds: ds,
        isDeleted: isDeleted,
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required MockAppController controller,
    required WorkspaceDataset ds,
    required bool isDeleted,
  }) {
    final sync = controller.syncScenario;

    if (sync == SyncScenario.loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.loading(
            message: 'Refreshing ${ds.showroomName} snapshot...',
          ),
        ),
      );
    }

    if (isDeleted) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.empty(
            icon: Icons.cloud_off_rounded,
            title: 'Online copy deleted',
            message:
                'The online backup for ${ds.showroomName} was deleted. Open Windows: Settings → Cloud → Go Online on your branch PC to upload a fresh snapshot.',
            actionLabel: 'Check Again',
            onAction: controller.pullToRefresh,
          ),
        ),
      );
    }

    if (sync == SyncScenario.offlineNoCache) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.error(
            title: 'Offline · No saved snapshot',
            message:
                'Connect to the internet at least once to load ${ds.showroomName} data onto this phone.',
            onRetry: controller.pullToRefresh,
          ),
        ),
      );
    }

    if (sync == SyncScenario.errorRetry) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.error(
            title: 'Could not refresh snapshot',
            message:
                'Unable to reach Cloud sync right now. Check your connection and retry.',
            onRetry: controller.pullToRefresh,
          ),
        ),
      );
    }

    final sortedSales = [...ds.sales]
      ..sort((a, b) => b.saleDate.compareTo(a.saleDate));
    final recentSales = sortedSales.take(5).toList();

    return RefreshIndicator(
      color: SpColors.navy,
      onRefresh: controller.pullToRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(SpTokens.space16),
        children: [
          ..._buildBanners(controller),
          SpKpiCard(
            onTap: () => controller.setTabIndex(1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        "Today's Sales",
                        style: SpTypography.bodyMd.copyWith(
                          color: SpColors.textSecondary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.point_of_sale_outlined,
                      size: 20,
                      color: SpColors.navy,
                    ),
                  ],
                ),
                const SizedBox(height: SpTokens.space8),
                SpAmountText(
                  SpFormatters.formatPkr(ds.todaySalesPaisa),
                  style: SpTypography.displayLg,
                  textAlign: TextAlign.start,
                ),
                const SizedBox(height: SpTokens.space4),
                Text(
                  '${ds.todaySalesCount} ${ds.todaySalesCount == 1 ? 'bike' : 'bikes'} · ${SpFormatters.formatDate(FixtureClock.today)}',
                  style: SpTypography.tabular(SpTypography.labelSm),
                ),
              ],
            ),
          ),
          const SizedBox(height: SpTokens.space12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SpKpiCard(
                    cyanTint: true,
                    onTap: () => SpWorkspaceNavigator.openInvestment(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Available Cash',
                          style: SpTypography.labelSm.copyWith(
                            color: SpColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: SpTokens.space8),
                        SpAmountText(
                          SpFormatters.formatPkr(ds.availableCashPaisa),
                          style: SpTypography.headlineMd,
                          textAlign: TextAlign.start,
                        ),
                        const SizedBox(height: SpTokens.space4),
                        Text(
                          '${ds.branchName} drawer',
                          style: SpTypography.labelSm,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: SpTokens.space12),
                Expanded(
                  child: SpKpiCard(
                    onTap: () => SpWorkspaceNavigator.openInstallments(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Due EMIs',
                                style: SpTypography.labelSm.copyWith(
                                  color: SpColors.textSecondary,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: SpColors.textSecondary,
                            ),
                          ],
                        ),
                        const SizedBox(height: SpTokens.space8),
                        Text(
                          '${ds.dueTodayAndOverdueCount} due',
                          style: SpTypography.tabular(SpTypography.headlineMd),
                        ),
                        const SizedBox(height: SpTokens.space4),
                        SpAmountText(
                          SpFormatters.formatPkr(ds.dueTodayAndOverduePaisa),
                          style: SpTypography.labelSm,
                          textAlign: TextAlign.start,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: SpTokens.space24),
          const Text('Showroom', style: SpTypography.headlineMd),
          const SizedBox(height: SpTokens.space12),
          Row(
            children: [
              Expanded(
                child: _ShortcutTile(
                  icon: Icons.two_wheeler_outlined,
                  label: 'Stock',
                  count: '${ds.availableBikes.length}',
                  onTap: () => SpWorkspaceNavigator.openStock(context),
                ),
              ),
              const SizedBox(width: SpTokens.space12),
              Expanded(
                child: _ShortcutTile(
                  icon: Icons.receipt_long_outlined,
                  label: 'Installments',
                  count: '${ds.activeContracts.length}',
                  onTap: () => SpWorkspaceNavigator.openInstallments(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: SpTokens.space24),
          Row(
            children: [
              const Expanded(
                child: Text('Recent Activity', style: SpTypography.headlineMd),
              ),
              Text(
                ds.branchName,
                style: SpTypography.labelSm.copyWith(
                  color: SpColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: SpTokens.space8),
          const Divider(height: 1),
          for (final sale in recentSales)
            _buildSaleActivityRow(context, ds, sale),
        ],
      ),
    );
  }

  List<Widget> _buildBanners(MockAppController controller) {
    final banners = <Widget>[];
    final sync = controller.syncScenario;
    final sub = controller.subscription;

    switch (sync) {
      case SyncScenario.offlineCached:
        banners.add(
          SpStatusBanner(
            message:
                'Offline preview — showing cached snapshot from ${SpFormatters.formatShortDateTime(controller.currentWorkspace.lastUpdated)}.',
            icon: Icons.cloud_off_rounded,
            tone: SpBannerTone.warning,
          ),
        );
      case SyncScenario.staleOverOneDay:
        banners.add(
          const SpStatusBanner(
            message:
                'The PC has not sent updates since 08 Dec, 4:12 pm; open Showroom Pulse on the PC.',
            icon: Icons.schedule_rounded,
            tone: SpBannerTone.warning,
          ),
        );
      case SyncScenario.cloudTurnedOff:
        banners.add(
          const SpStatusBanner(
            message:
                'Cloud turned off on the PC. Showing your last synced read-only snapshot.',
            icon: Icons.cloud_off_outlined,
            tone: SpBannerTone.warning,
          ),
        );
      case SyncScenario.synced:
      case SyncScenario.offlineNoCache:
      case SyncScenario.onlineCopyDeleted:
      case SyncScenario.loading:
      case SyncScenario.errorRetry:
        break;
    }

    if (!controller.isDemo && sub.bannerText != null) {
      final isError = sub.kind == CloudPlanKind.expired ||
          sub.kind == CloudPlanKind.unpaid;
      final needsRenewalNote = sub.kind == CloudPlanKind.grace ||
          sub.kind == CloudPlanKind.expired ||
          sub.kind == CloudPlanKind.unpaid ||
          sub.kind == CloudPlanKind.trialEnding;
      final msg = needsRenewalNote
          ? '${sub.bannerText!} ${sub.renewalGuidance}.'
          : sub.bannerText!;
      banners.add(
        SpStatusBanner(
          message: msg,
          icon: Icons.info_outline_rounded,
          tone: isError ? SpBannerTone.error : SpBannerTone.warning,
        ),
      );
    }

    if (banners.isEmpty) return const [];
    return [
      for (final b in banners) ...[
        b,
        const SizedBox(height: SpTokens.space12),
      ],
    ];
  }

  Widget _buildSaleActivityRow(
    BuildContext context,
    WorkspaceDataset ds,
    SaleRecord sale,
  ) {
    final customerName =
        ds.customerByUid(sale.customerUid)?.fullName ?? 'Walk-in Customer';
    final bike = ds.bikeByUid(sale.bikeUid);
    final bikeLabel = bike == null ? 'Motorcycle' : bike.displayName;
    final isInstallment = sale.saleType == SaleType.installment;

    final title = isInstallment
        ? '$customerName · $bikeLabel'
        : 'Cash Sale · $bikeLabel';
    final subtitle = isInstallment
        ? 'Installment sale · Invoice ${sale.invoiceNumber} · Posted'
        : '$customerName · Invoice ${sale.invoiceNumber} · Posted';

    return SpListRow(
      title: title,
      subtitle: subtitle,
      trailing: SpAmountText(
        SpFormatters.formatPkr(sale.netAmountPaisa),
        style: SpTypography.bodyStrong,
      ),
      onTap: () {
        if (sale.contractUid != null) {
          SpWorkspaceNavigator.openContractDetail(
            context,
            contractUid: sale.contractUid!,
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Cash invoice ${sale.invoiceNumber} · read-only preview (invoices open in Windows PC).',
              ),
            ),
          );
        }
      },
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SpColors.white,
      borderRadius: BorderRadius.circular(SpTokens.radiusCard),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
        splashColor: SpColors.surfaceSelected,
        highlightColor: SpColors.surfaceSelected,
        child: Container(
          constraints: const BoxConstraints(minHeight: SpTokens.minTouchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: SpTokens.space12,
            vertical: SpTokens.space12 + 2,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SpTokens.radiusCard),
            border: Border.all(color: SpColors.borderSubtle),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: SpColors.navy),
              const SizedBox(width: SpTokens.space8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SpTypography.bodyStrong,
                ),
              ),
              const SizedBox(width: SpTokens.space4),
              Text(
                count,
                style: SpTypography.tabular(SpTypography.bodyMd).copyWith(
                  color: SpColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
