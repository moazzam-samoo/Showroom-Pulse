import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:showroom_domain/showroom_domain.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_debug_sheet.dart';
import '../../core/widgets/sp_filter_pills.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/fixtures/fixture_clock.dart';
import '../../data/models/contract_record.dart';
import '../../data/models/subscription_info.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class InstallmentsScreen extends StatelessWidget {
  const InstallmentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    final sync = controller.syncScenario;
    final isDeleted = sync == SyncScenario.onlineCopyDeleted ||
        (!controller.isDemo && controller.cloudPlanKind == CloudPlanKind.deleted);
    final isBlocked = sync == SyncScenario.loading ||
        sync == SyncScenario.offlineNoCache ||
        sync == SyncScenario.errorRetry ||
        isDeleted;

    final items = isBlocked
        ? const <ContractRecord>[]
        : switch (ws.installmentFilter) {
            InstallmentFilter.today => ds.contractsDueToday,
            InstallmentFilter.overdue => ds.contractsOverdue,
            InstallmentFilter.thisWeek => ds.contractsDueThisWeek,
            InstallmentFilter.all => ds.activeContracts,
          };

    return Scaffold(
      appBar: SpAppBar(
        title: 'Installments',
        subtitle: isBlocked
            ? ds.branchName
            : '${ds.branchName} · ${ds.dueTodayAndOverdueCount} EMIs due',
        showBack: true,
        actions: [
          if (kDebugMode)
            IconButton(
              tooltip: 'Preview Scenarios',
              onPressed: () => SpDebugSheet.show(context),
              icon: const Icon(Icons.tune_rounded),
            ),
        ],
      ),
      body: isBlocked
          ? _buildBlocked(controller, sync, isDeleted)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    SpTokens.space16,
                    SpTokens.space12,
                    SpTokens.space16,
                    SpTokens.space8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (sync == SyncScenario.offlineCached) ...[
                        SpStatusBanner(
                          message:
                              'Offline cached contracts as of ${SpFormatters.formatShortDateTime(ws.lastUpdated)}.',
                          icon: Icons.cloud_off_rounded,
                          tone: SpBannerTone.warning,
                        ),
                        const SizedBox(height: SpTokens.space12),
                      ],
                      SpFilterPills<InstallmentFilter>(
                        options: InstallmentFilter.values,
                        selected: ws.installmentFilter,
                        labelBuilder: (f) => switch (f) {
                          InstallmentFilter.today =>
                            'Today (${ds.contractsDueToday.length})',
                          InstallmentFilter.overdue =>
                            'Overdue (${ds.contractsOverdue.length})',
                          InstallmentFilter.thisWeek =>
                            'This Week (${ds.contractsDueThisWeek.length})',
                          InstallmentFilter.all =>
                            'All (${ds.activeContracts.length})',
                        },
                        onSelected: controller.setInstallmentFilter,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(SpTokens.space16),
                            child: SpStateView.empty(
                              icon: Icons.receipt_long_outlined,
                              title: 'No contracts in this filter',
                              message:
                                  'Switch to All contracts to inspect every active installment plan.',
                              actionLabel:
                                  ws.installmentFilter != InstallmentFilter.all
                                      ? 'Show All'
                                      : null,
                              onAction:
                                  ws.installmentFilter != InstallmentFilter.all
                                      ? () => controller.setInstallmentFilter(
                                            InstallmentFilter.all,
                                          )
                                      : null,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(SpTokens.space16),
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: SpTokens.space12),
                          itemBuilder: (context, index) {
                            final contract = items[index];
                            final customer = ds.customerByUid(contract.customerUid);
                            final bike = ds.bikeByUid(contract.bikeUid);
                            return _ContractSummaryCard(
                              contract: contract,
                              customerName:
                                  customer?.fullName ?? 'Sample Customer',
                              bikeLabel: bike?.displayName ?? 'Motorcycle',
                              branchName: ds.branchName,
                              onTap: () => SpWorkspaceNavigator.openContractDetail(
                                context,
                                contractUid: contract.uid,
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildBlocked(
    MockAppController controller,
    SyncScenario sync,
    bool isDeleted,
  ) {
    if (sync == SyncScenario.loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.loading(
            message: 'Loading installment contracts...',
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
                'Installment contracts are unavailable until you Go Online again on your Windows PC.',
          ),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(SpTokens.space16),
        child: SpStateView.error(
          title: sync == SyncScenario.offlineNoCache
              ? 'Offline · No saved snapshot'
              : 'Unable to load contracts',
          message:
              'Connect to the internet at least once to load active contracts onto this phone.',
          onRetry: controller.pullToRefresh,
        ),
      ),
    );
  }
}

class _ContractSummaryCard extends StatelessWidget {
  const _ContractSummaryCard({
    required this.contract,
    required this.customerName,
    required this.bikeLabel,
    required this.branchName,
    required this.onTap,
  });

  final ContractRecord contract;
  final String customerName;
  final String bikeLabel;
  final String branchName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final now = FixtureClock.now;
    final today = DateTime(now.year, now.month, now.day);
    final status = contract.derivedStatus(now);
    final nextDue = contract.nextDueDate(now);
    final nextDueDay = nextDue == null
        ? null
        : DateTime(nextDue.year, nextDue.month, nextDue.day);
    final isDueToday = nextDueDay != null && nextDueDay == today;
    final isOverdue = status == ContractStatusEnum.overdue;

    final dueLabel = switch (status) {
      ContractStatusEnum.overdue when nextDueDay != null =>
        'Overdue ${today.difference(nextDueDay).inDays}d',
      _ when isDueToday => SpFormatters.formatDate(today),
      _ when nextDue != null => SpFormatters.formatDate(nextDue),
      _ => 'Completed',
    };

    final nextEmiNumber =
        (contract.coveredInstallments() + 1).clamp(1, contract.months);

    final badgeLabel = switch (status) {
      ContractStatusEnum.overdue => 'Overdue',
      _ when isDueToday => 'Due today',
      ContractStatusEnum.partiallyPaid => 'Partial',
      ContractStatusEnum.completed => 'Completed',
      _ => 'Active',
    };

    return Material(
      color: SpColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
        side: const BorderSide(color: SpColors.borderSubtle),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          customerName,
                          style: SpTypography.bodyStrong,
                        ),
                        const SizedBox(height: SpTokens.space4),
                        Text.rich(
                          TextSpan(
                            style: SpTypography.labelSm,
                            children: [
                              TextSpan(text: '$bikeLabel · $branchName · '),
                              TextSpan(
                                text: dueLabel,
                                style: SpTypography.labelSm.copyWith(
                                  color: isOverdue
                                      ? SpColors.errorText
                                      : SpColors.textSecondary,
                                  fontWeight: isOverdue
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: SpTokens.space12),
                  SpAmountText(
                    SpFormatters.formatPkr(contract.monthlyEmiPaisa),
                    style: SpTypography.headlineMd,
                  ),
                ],
              ),
              const SizedBox(height: SpTokens.space12),
              const Divider(height: 1),
              const SizedBox(height: SpTokens.space12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'EMI $nextEmiNumber of ${contract.months} · Bal ${SpFormatters.formatPkr(contract.remainingPaisa)}',
                      style: SpTypography.tabular(
                        SpTypography.labelSm.copyWith(
                          color: SpColors.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: SpTokens.space8),
                  SpStatusBadge(
                    label: badgeLabel,
                    emphasized: isDueToday && !isOverdue,
                    error: isOverdue,
                  ),
                  const SizedBox(width: SpTokens.space4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: SpColors.textSecondary,
                    size: 20,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
