import 'package:flutter/material.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_kpi_card.dart';
import '../../core/widgets/sp_list_row.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../core/widgets/sp_sync_subtitle.dart';
import '../../data/app_clock.dart';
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
    final isDeleted = controller.isOnlineCopyDeleted;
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
                    controller.isDemo ? 'Sample data' : 'Updated',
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
                'No saved data',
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
                'Updating showroom data...',
              ),
            SyncScenario.errorRetry => (
                Icons.error_outline_rounded,
                'Needs attention',
                SpColors.errorText,
                SpColors.errorText,
                'Update failed',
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

    if (sync == SyncScenario.loading ||
        (sync == SyncScenario.errorRetry && controller.isRefreshing)) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.loading(
            message: 'Updating ${ds.showroomName}...',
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
                'The online backup for ${ds.showroomName} was deleted. Open Windows: Settings → Cloud → Go Online on your branch PC to send the latest showroom data.',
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
            title: 'Offline: No saved data',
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
            title: 'Could not update showroom data',
            message:
                'Check your internet connection and try again.',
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
          _MonthlySalesCard(ds: ds, onTap: () => controller.setTabIndex(1)),
          const SizedBox(height: SpTokens.space12),
          _KpiPair(
            left: _SmallKpi(
              title: 'Available Cash',
              icon: Icons.account_balance_wallet_outlined,
              value: SpFormatters.formatPkr(ds.availableCashPaisa),
              caption:
                  '${SpFormatters.formatCompactLakhs(ds.totalInvestedPaisa)} capital · ${SpFormatters.formatCompactLakhs(ds.capitalAllocatedPaisa)} allocated',
              cyanTint: true,
              onTap: () => SpWorkspaceNavigator.openInvestment(context),
            ),
            right: _SmallKpi(
              title: 'Units in Stock',
              icon: Icons.two_wheeler_outlined,
              value: '${ds.availableBikes.length} units',
              caption:
                  '${SpFormatters.formatPkr(ds.availableStockCostPaisa)} cost',
              onTap: () => SpWorkspaceNavigator.openStock(context),
            ),
          ),
          const SizedBox(height: SpTokens.space12),
          _KpiPair(
            left: _SmallKpi(
              title: 'Installment Value',
              icon: Icons.receipt_long_outlined,
              value: SpFormatters.formatPkr(ds.totalVerifiedRemainingPaisa),
              caption: '${ds.activeContracts.length} active '
                  '${ds.activeContracts.length == 1 ? 'contract' : 'contracts'}',
              onTap: () => SpWorkspaceNavigator.openInstallments(context),
            ),
            right: _SmallKpi(
              title: 'Due EMIs',
              icon: Icons.event_busy_outlined,
              value: '${ds.dueTodayAndOverdueCount} due',
              caption: SpFormatters.formatPkr(ds.dueTodayAndOverduePaisa),
              onTap: () => SpWorkspaceNavigator.openInstallments(context),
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
                'Offline. Showing information saved on ${SpFormatters.formatShortDateTime(controller.currentWorkspace.lastUpdated)}.',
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
                'Cloud is off on your computer. Showing the last saved information.',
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
                'Open invoice ${sale.invoiceNumber} on your showroom computer.',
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
/// The big card on top, like the PC Dashboard's Monthly Sales Revenue card:
/// what was received this month, with today's figure under it.
class _MonthlySalesCard extends StatelessWidget {
  const _MonthlySalesCard({required this.ds, required this.onTap});

  final WorkspaceDataset ds;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final month = ds.thisMonthSales.length;
    final today = ds.todaySalesCount;
    const onNavy = SpColors.white;
    final soft = SpColors.white.withValues(alpha: 0.72);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
        child: Ink(
          padding: const EdgeInsets.all(SpTokens.space16 + 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SpTokens.radiusCard),
            // Lighter than plain navy (owner, 2026-12-08): the navy shows
            // through at 80%, so the white text stays readable.
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF1E3A5F).withValues(alpha: 0.82),
                const Color(0xFF2E5A88).withValues(alpha: 0.78),
              ],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Monthly Sales',
                      style: SpTypography.bodyMd.copyWith(color: soft),
                    ),
                  ),
                  const Icon(Icons.trending_up_rounded,
                      size: 22, color: SpColors.cyan),
                ],
              ),
              const SizedBox(height: SpTokens.space8),
              SpAmountText(
                SpFormatters.formatPkr(ds.thisMonthSalesPaisa),
                style: SpTypography.displayLg.copyWith(color: onNavy),
                textAlign: TextAlign.start,
              ),
              const SizedBox(height: SpTokens.space4),
              Text(
                '$month ${month == 1 ? 'bike' : 'bikes'} in ${SpFormatters.formatMonthYear(ds.clock.today())}',
                style: SpTypography.tabular(SpTypography.labelSm)
                    .copyWith(color: soft),
              ),
              const SizedBox(height: SpTokens.space16),
              Divider(height: 1, color: SpColors.white.withValues(alpha: 0.16)),
              const SizedBox(height: SpTokens.space12),
              Row(
                children: [
                  Text(
                    "Today's Sales",
                    style: SpTypography.labelSm.copyWith(color: soft),
                  ),
                  const SizedBox(width: SpTokens.space8),
                  Expanded(
                    child: SpAmountText(
                      SpFormatters.formatPkr(ds.todaySalesPaisa),
                      style: SpTypography.bodyStrong.copyWith(color: onNavy),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: SpTokens.space4),
              Text(
                '$today ${today == 1 ? 'bike' : 'bikes'} today',
                style: SpTypography.labelSm.copyWith(color: soft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two small cards side by side, of the same height.
class _KpiPair extends StatelessWidget {
  const _KpiPair({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          const SizedBox(width: SpTokens.space12),
          Expanded(child: right),
        ],
      ),
    );
  }
}

class _SmallKpi extends StatelessWidget {
  const _SmallKpi({
    required this.title,
    required this.icon,
    required this.value,
    required this.caption,
    required this.onTap,
    this.cyanTint = false,
  });

  final String title;
  final IconData icon;
  final String value;
  final String caption;
  final VoidCallback onTap;
  final bool cyanTint;

  @override
  Widget build(BuildContext context) {
    return SpKpiCard(
      cyanTint: cyanTint,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: SpTypography.labelSm.copyWith(
                    color: SpColors.textSecondary,
                  ),
                ),
              ),
              Icon(icon, size: 18, color: SpColors.navy),
            ],
          ),
          const SizedBox(height: SpTokens.space8),
          SpAmountText(
            value,
            style: SpTypography.headlineMd,
            textAlign: TextAlign.start,
          ),
          const SizedBox(height: SpTokens.space4),
          Text(
            caption,
            style: SpTypography.tabular(SpTypography.labelSm),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
// Authored by: Moazzam Samoo
