import 'package:flutter/material.dart';
import 'package:showroom_domain/showroom_domain.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_filter_pills.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../data/models/contract_record.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';
import 'installment_sync_state.dart';

class InstallmentsScreen extends StatelessWidget {
  const InstallmentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    final isBlocked =
        !controller.showsCachedData || controller.isOnlineCopyDeleted;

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
      ),
      body: isBlocked
          ? InstallmentBlockedView(controller: controller)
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
                      InstallmentCacheBanner(controller: controller),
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
                  child: RefreshIndicator(
                    onRefresh: controller.pullToRefresh,
                    child: items.isEmpty
                        ? _emptyFilter(controller)
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(SpTokens.space16),
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: SpTokens.space12),
                            itemBuilder: (context, index) {
                              final contract = items[index];
                              final customer =
                                  ds.customerByUid(contract.customerUid);
                              final bike = ds.bikeByUid(contract.bikeUid);
                              return _ContractSummaryCard(
                                contract: contract,
                                customerName: customer?.fullName ?? '—',
                                bikeLabel: bike?.displayName ?? '—',
                                branchName: ds.branchName,
                                onTap: () =>
                                    SpWorkspaceNavigator.openContractDetail(
                                  context,
                                  contractUid: contract.uid,
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _emptyFilter(MockAppController controller) {
    final showAll =
        controller.currentWorkspace.installmentFilter != InstallmentFilter.all;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(SpTokens.space16),
              child: SpStateView.empty(
                icon: Icons.receipt_long_outlined,
                title: 'No contracts in this filter',
                message: showAll
                    ? 'Select All to see every active installment plan.'
                    : 'Active installment plans will appear here.',
                actionLabel: showAll ? 'Show All' : null,
                onAction: showAll
                    ? () =>
                        controller.setInstallmentFilter(InstallmentFilter.all)
                    : null,
              ),
            ),
          ),
        ),
      ],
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
    final now = AppStateScope.of(context).currentWorkspace.dataset.clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final status = contract.derivedStatus(now);
    final nextDue = contract.nextDueDate(now);
    final nextDueDay = nextDue == null
        ? null
        : DateTime(nextDue.year, nextDue.month, nextDue.day);
    final isDueToday = nextDueDay != null && nextDueDay == today;
    final isOverdue = status == ContractStatusEnum.overdue;

    final dueLabel = nextDue == null ? '—' : SpFormatters.formatDate(nextDue);

    final nextEmiNumber = contract.months > 0
        ? (contract.coveredInstallments() + 1).clamp(1, contract.months)
        : 0;

    final badgeLabel = switch (status) {
      ContractStatusEnum.overdue when nextDueDay != null =>
        'Overdue ${_daysBetween(nextDueDay, today)}d',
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
                  InstallmentStatusBadge(
                    label: badgeLabel,
                    status: status,
                    dueToday: isDueToday,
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

  static int _daysBetween(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day)
          .difference(DateTime.utc(a.year, a.month, a.day))
          .inDays;
}
// Authored by: Moazzam Samoo
