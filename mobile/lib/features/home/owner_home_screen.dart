import 'package:flutter/material.dart';
import 'package:showroom_domain/showroom_domain.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_bottom_sheet.dart';
import '../../core/widgets/sp_list_row.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../core/widgets/sp_sync_subtitle.dart';
import '../../data/fixtures/fixture_ledger_builder.dart';
import '../../data/models/expense_record.dart';
import '../../data/models/home_kpi.dart';
import '../../data/models/investment_record.dart';
import '../../data/models/payment_record.dart';
import '../../data/models/sale_record.dart';
import '../../data/models/tax_record.dart';
import '../../data/sync_status.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';
import 'home_kpi_board.dart';
import 'home_kpi_details.dart';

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
        (controller.subscription.kind == CloudPlanKind.expired ||
            controller.subscription.kind == CloudPlanKind.unpaid);

    final seenText = SpFormatters.formatShortDateTime(ws.lastUpdated);
    final real = controller.ownerSource != null;

    // Plan §B: the Home chip for every sync row.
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
                    seenText,
                  )
                : (
                    Icons.cloud_done_outlined,
                    controller.isDemo ? 'Sample data' : (real ? 'Synced' : 'Updated'),
                    SpColors.successText,
                    SpColors.successText,
                    seenText,
                  ),
            SyncScenario.offlineCached || SyncScenario.staleOverOneDay => (
                sync == SyncScenario.offlineCached
                    ? Icons.cloud_off_rounded
                    : Icons.schedule_rounded,
                'Offline',
                SpColors.warningText,
                SpColors.warningText,
                seenText,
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
                real ? 'No snapshot' : 'No saved data',
              ),
            SyncScenario.onlineCopyDeleted => (
                Icons.error_outline_rounded,
                'Needs attention',
                SpColors.errorText,
                SpColors.errorText,
                'Copy deleted',
              ),
            SyncScenario.loading => (
                controller.pcBlock != null
                    ? Icons.hourglass_empty_rounded
                    : Icons.sync_rounded,
                null,
                null,
                SpColors.textSecondary,
                controller.pcBlock != null
                    ? 'Waiting for PC'
                    : (real ? 'Refreshing snapshot...' : 'Updating showroom data...'),
              ),
            SyncScenario.errorRetry => (
                Icons.error_outline_rounded,
                'Needs attention',
                SpColors.errorText,
                SpColors.errorText,
                controller.syncNote == SyncNote.updatePcApp
                    ? 'Update PC app'
                    : (real ? 'Sync failed' : 'Update failed'),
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

    final hasData = controller.showsCachedData;

    // §A / §B row 3a: no copy yet and the PC cannot give a complete one.
    final block = controller.pcBlock;
    if (!hasData && block != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.empty(
            icon: Icons.hourglass_empty_rounded,
            title: block == PcBlock.needsPcUpdate
                ? 'Update Showroom Pulse on your PC'
                : 'Waiting for your PC',
            message: block == PcBlock.needsPcUpdate
                ? 'Your PC needs the latest Showroom Pulse before this phone can show data.'
                : "Waiting for your PC's first complete upload. Keep Showroom Pulse open on the PC.",
            actionLabel: 'Check Again',
            onAction: controller.pullToRefresh,
          ),
        ),
      );
    }

    if (sync == SyncScenario.loading ||
        (!hasData && sync == SyncScenario.errorRetry && controller.isRefreshing)) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.loading(
            message: controller.ownerSource == null
                ? 'Updating ${ds.showroomName}...'
                : 'Loading showroom data...',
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

    if (!hasData && sync == SyncScenario.offlineNoCache) {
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

    if (!hasData && sync == SyncScenario.errorRetry) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.error(
            title: 'Could not update showroom data',
            message: controller.ownerSource == null
                ? 'Check your internet connection and try again.'
                : 'Could not load showroom data. Check your connection and try again.',
            onRetry: controller.pullToRefresh,
          ),
        ),
      );
    }

    final allActivity = ds.allActivity();
    final activity = allActivity.take(15).toList();

    return RefreshIndicator(
      color: SpColors.navy,
      onRefresh: controller.pullToRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(SpTokens.space16),
        children: [
          if (controller.isRefreshing && controller.ownerSource != null) ...[
            Text(
              'Refreshing ${ds.showroomName} snapshot...',
              style: SpTypography.labelSm.copyWith(color: SpColors.textSecondary),
            ),
            const SizedBox(height: SpTokens.space8),
          ],
          ..._buildBanners(controller),
          HomeKpiBoard(controller: controller, dataset: ds),
          const SizedBox(height: SpTokens.space12),
          Row(
            children: [
              const Expanded(child: Text('Showroom', style: SpTypography.headlineMd)),
              Tooltip(
                message: 'Customize KPI cards',
                child: TextButton.icon(
                  onPressed: () => HomeKpiBoard.customize(context, controller),
                  icon: const Icon(Icons.tune_rounded, size: 14),
                  label: const Text('Customize cards'),
                  style: TextButton.styleFrom(
                    foregroundColor: SpColors.navy,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: SpTokens.space8),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    textStyle: SpTypography.labelSm,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: SpTokens.space4),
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
              if (allActivity.isNotEmpty)
                TextButton(
                  onPressed: () => _showAllActivity(context, ds, allActivity),
                  style: TextButton.styleFrom(
                    foregroundColor: SpColors.navy,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: SpTokens.space8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: SpTypography.labelSm,
                  ),
                  child: const Text('View all'),
                ),
            ],
          ),
          const SizedBox(height: SpTokens.space8),
          const Divider(height: 1),
          if (activity.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: SpTokens.space16),
              child: Text('No transactions yet.', style: SpTypography.bodyMd),
            )
          else
            for (final item in activity) _buildActivityRow(context, ds, item),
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
          SpStatusBanner(
            message:
                'The PC has not sent updates since ${SpFormatters.formatShortDateTime(controller.currentWorkspace.lastUpdated)}; open Showroom Pulse on the PC.',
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
      case SyncScenario.errorRetry:
        banners.add(
          SpStatusBanner(
            message: 'Could not refresh. Showing the last saved copy.',
            icon: Icons.error_outline_rounded,
            tone: SpBannerTone.error,
            actionLabel: 'Retry',
            onAction: controller.pullToRefresh,
          ),
        );
      case SyncScenario.synced:
      case SyncScenario.offlineNoCache:
      case SyncScenario.onlineCopyDeleted:
      case SyncScenario.loading:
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

  Future<void> _showAllActivity(
    BuildContext context,
    WorkspaceDataset ds,
    List<ActivityItem> items,
  ) async {
    await SpBottomSheet.show<void>(
      context,
      builder: (sheet) => ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.85),
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'All Activity (${items.length})',
                      style: SpTypography.headlineMd,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(sheet),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(ds.branchName, style: SpTypography.labelSm),
              const SizedBox(height: SpTokens.space8),
              const Divider(height: 1),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: items.length,
                  itemBuilder: (_, index) =>
                      _buildActivityRow(sheet, ds, items[index]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActivityRow(
    BuildContext context,
    WorkspaceDataset ds,
    ActivityItem item,
  ) {
    if (item.sale != null) {
      return _buildSaleActivityRow(context, ds, item.sale!);
    }
    if (item.payment != null) {
      return _buildPaymentActivityRow(context, ds, item.payment!);
    }
    if (item.expense != null) {
      return _buildExpenseActivityRow(context, ds, item.expense!);
    }
    if (item.movement != null) {
      return _buildMovementActivityRow(context, ds, item.movement!);
    }
    if (item.taxRemittance != null) {
      return _buildTaxRemittanceActivityRow(context, item.taxRemittance!);
    }
    return const SizedBox.shrink();
  }

  static String _poolLabel(InvestmentCategoryEnum category) =>
      switch (category) {
        InvestmentCategoryEnum.personalCapital => 'Personal',
        InvestmentCategoryEnum.partnership => 'Partnership',
        InvestmentCategoryEnum.other => 'Other',
        InvestmentCategoryEnum.loan => 'Borrowed Capital',
        InvestmentCategoryEnum.maintenance => 'Maintenance',
        InvestmentCategoryEnum.expense => 'Expense',
        InvestmentCategoryEnum.personalUse => 'Personal Use',
      };

  Widget _buildExpenseActivityRow(
    BuildContext context,
    WorkspaceDataset ds,
    ExpenseRecord expense,
  ) {
    final categoryLabel =
        expense.category.isEmpty ? 'General' : expense.category;
    final dateText = SpFormatters.formatDate(expense.date);
    final subtitle = expense.description.isNotEmpty
        ? '${expense.description} · $dateText'
        : dateText;
    return SpListRow(
      title: 'Expense · $categoryLabel',
      subtitle: subtitle,
      trailing: SpAmountText(
        '-${SpFormatters.formatPkr(expense.amountPaisa)}',
        style: SpTypography.bodyStrong.copyWith(color: SpColors.errorText),
      ),
      onTap: () => HomeKpiDetails(HomeKpi.totalExpenses, ds).show(context),
    );
  }

  Widget _buildMovementActivityRow(
    BuildContext context,
    WorkspaceDataset ds,
    InvestmentMovement movement,
  ) {
    final dateText = SpFormatters.formatDate(movement.date);
    final desc = movement.description;
    final subtitle = desc.isNotEmpty ? '$desc · $dateText' : dateText;

    if (movement.kind == LedgerKind.bikePurchase) {
      final bike =
          movement.bikeUid == null ? null : ds.bikeByUid(movement.bikeUid!);
      final title = bike != null
          ? 'Stock Added · ${bike.displayName}'
          : 'Stock Purchased';
      return SpListRow(
        title: title,
        subtitle: subtitle,
        trailing: SpAmountText(
          '-${SpFormatters.formatPkr(movement.amountPaisa)}',
          style: SpTypography.bodyStrong,
        ),
        onTap: bike != null
            ? () => SpWorkspaceNavigator.openBikeDetail(context, bikeUid: bike.uid)
            : () => SpWorkspaceNavigator.openStock(context),
      );
    }

    if (movement.kind == LedgerKind.capitalInjection) {
      return SpListRow(
        title: 'Capital Added · ${_poolLabel(movement.category)}',
        subtitle: subtitle,
        trailing: SpAmountText(
          '+${SpFormatters.formatPkr(movement.amountPaisa)}',
          style: SpTypography.bodyStrong.copyWith(color: SpColors.successText),
        ),
        onTap: () => SpWorkspaceNavigator.openInvestment(context),
      );
    }

    return SpListRow(
      title: 'Withdrawal · ${_poolLabel(movement.category)}',
      subtitle: subtitle,
      trailing: SpAmountText(
        '-${SpFormatters.formatPkr(movement.amountPaisa)}',
        style: SpTypography.bodyStrong.copyWith(color: SpColors.errorText),
      ),
      onTap: () => SpWorkspaceNavigator.openInvestment(context),
    );
  }

  Widget _buildTaxRemittanceActivityRow(
    BuildContext context,
    TaxRemittanceRecord remit,
  ) {
    final dateText = SpFormatters.formatDate(remit.date);
    final subtitle = remit.reference.isNotEmpty
        ? '${remit.reference} · $dateText'
        : dateText;
    return SpListRow(
      title: 'Tax Remitted · ${remit.federal ? 'Federal' : 'Provincial'}',
      subtitle: subtitle,
      trailing: SpAmountText(
        '-${SpFormatters.formatPkr(remit.amountPaisa)}',
        style: SpTypography.bodyStrong,
      ),
      onTap: () => SpWorkspaceNavigator.openInvestment(context),
    );
  }

  Widget _buildPaymentActivityRow(
    BuildContext context,
    WorkspaceDataset ds,
    PaymentRecord payment,
  ) {
    final contract = ds.contractByUid(payment.contractUid);
    final customerName = contract == null
        ? 'Customer'
        : ds.customerByUid(contract.customerUid)?.fullName ?? 'Customer';
    final bike = contract == null ? null : ds.bikeByUid(contract.bikeUid);
    final bikeLabel = bike == null ? 'Motorcycle' : bike.displayName;
    return SpListRow(
      title: 'EMI received · $customerName',
      subtitle: contract == null
          ? bikeLabel
          : '$bikeLabel · Contract ${contract.contractNumber}',
      trailing: SpAmountText(
        SpFormatters.formatPkr(payment.amountPaisa),
        style: SpTypography.bodyStrong,
      ),
      onTap: contract == null
          ? null
          : () => SpWorkspaceNavigator.openContractDetail(
                context,
                contractUid: contract.uid,
              ),
    );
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
// Authored by: Moazzam Samoo
