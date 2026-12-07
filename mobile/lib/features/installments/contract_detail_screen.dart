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
import '../../core/widgets/sp_bike_placeholder.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_debug_sheet.dart';
import '../../core/widgets/sp_list_row.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/fixtures/fixture_clock.dart';
import '../../data/models/bike_record.dart';
import '../../data/models/contract_record.dart';
import '../../data/models/customer_record.dart';
import '../../data/models/payment_record.dart';
import '../../data/models/pdf_document_spec.dart';
import '../../data/models/subscription_info.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class ContractDetailScreen extends StatelessWidget {
  const ContractDetailScreen({
    super.key,
    required this.contractUid,
  });

  final String contractUid;

  PdfDocumentSpec _buildContractPdf(
    MockAppController controller,
    ContractRecord contract,
    CustomerRecord? customer,
    BikeRecord? bike,
    List<ScheduleSlot> schedule,
    List<PaymentRecord> payments,
  ) {
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    return PdfDocumentSpec(
      kind: PdfDocumentKind.contractStatement,
      title: 'Contract Statement ${contract.contractNumber}',
      showroomName: ds.showroomName,
      branchName: ds.branchName,
      periodLabel: '${customer?.fullName ?? 'Customer'} · ${bike?.displayName ?? ''}',
      asOfLabel: 'As of ${SpFormatters.formatShortDateTime(ws.lastUpdated)}',
      pageCount: 2,
      suggestedFileName:
          'ShowroomPulse_${contract.contractNumber.replaceAll('#', '')}.pdf',
      summaryRows: [
        PdfLineItem(
          label: 'Verified remaining balance',
          value: SpFormatters.formatPkr(contract.remainingPaisa),
        ),
        PdfLineItem(
          label: 'Down + upfront tax paid',
          value: SpFormatters.formatPkr(contract.upfrontPaisa),
        ),
        PdfLineItem(
          label: 'Gross contract total',
          value: SpFormatters.formatPkr(contract.grossPaisa),
        ),
      ],
      sections: [
        PdfSection(
          heading: 'Installment Schedule (${contract.months} EMIs)',
          items: [
            for (final slot in schedule)
              PdfLineItem(
                label:
                    'EMI ${slot.installmentNumber} · ${SpFormatters.formatDate(slot.dueDate)}',
                value: SpFormatters.formatPkr(slot.amountPaisa),
                sublabel: slot.isPaid
                    ? 'Paid'
                    : (slot.isOverdue
                        ? 'Overdue'
                        : (slot.isDueToday ? 'Due today' : 'Upcoming')),
              ),
          ],
        ),
        PdfSection(
          heading: 'Payment History',
          items: [
            for (final p in payments)
              PdfLineItem(
                label: p.isDownPayment ? 'Down Payment' : 'Installment Payment',
                value: SpFormatters.formatPkr(p.amountPaisa),
                sublabel:
                    '${SpFormatters.formatDate(p.paymentDate)} · ${p.method}',
              ),
          ],
        ),
      ],
    );
  }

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

    final contract = ds.contractByUid(contractUid);
    if (!isBlocked && contract == null) {
      return Scaffold(
        appBar: const SpAppBar(title: 'Contract Detail', showBack: true),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(SpTokens.space16),
            child: SpStateView.empty(
              icon: Icons.receipt_long_outlined,
              title: 'Contract not found',
              message:
                  'This installment contract is missing from the current ${ds.branchName} snapshot.',
            ),
          ),
        ),
      );
    }

    final syncLabel = switch (sync) {
      SyncScenario.offlineCached => 'Offline cached',
      SyncScenario.staleOverOneDay => 'Update needed',
      SyncScenario.cloudTurnedOff => 'Cloud off',
      _ => 'Synced',
    };

    if (isBlocked || contract == null) {
      return Scaffold(
        appBar: SpAppBar(
          title: 'Contract Detail',
          subtitle: ds.branchName,
          showBack: true,
        ),
        body: _buildBlocked(controller, sync, isDeleted),
      );
    }

    final now = FixtureClock.now;
    final customer = ds.customerByUid(contract.customerUid);
    final bike = ds.bikeByUid(contract.bikeUid);
    final status = contract.derivedStatus(now);
    final nextDue = contract.nextDueDate(now);
    final schedule = contract.buildSchedule(now);
    final payments = ds.payments
        .where((p) => p.contractUid == contract.uid)
        .toList()
      ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));

    final isOverdue = status == ContractStatusEnum.overdue;
    final isCompleted = status == ContractStatusEnum.completed;
    final statusBadgeLabel = switch (status) {
      ContractStatusEnum.overdue => 'Overdue',
      ContractStatusEnum.partiallyPaid => 'Partially paid',
      ContractStatusEnum.completed => 'Completed',
      _ => 'Active',
    };

    return Scaffold(
      appBar: SpAppBar(
        title: 'Contract ${contract.contractNumber}',
        subtitle: '${ds.branchName} · $syncLabel',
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
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(SpTokens.space16),
              children: [
                if (sync == SyncScenario.offlineCached) ...[
                  SpStatusBanner(
                    message:
                        'Offline cached contract as of ${SpFormatters.formatShortDateTime(ws.lastUpdated)}.',
                    icon: Icons.cloud_off_rounded,
                    tone: SpBannerTone.warning,
                  ),
                  const SizedBox(height: SpTokens.space12),
                ],
                Container(
                  padding: const EdgeInsets.all(SpTokens.space16),
                  decoration: BoxDecoration(
                    color: SpColors.surfaceCard,
                    borderRadius: BorderRadius.circular(SpTokens.radiusCard),
                    border: Border.all(color: SpColors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: SpTokens.space8,
                        runSpacing: SpTokens.space8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Verified Remaining Balance',
                            style: SpTypography.labelSm.copyWith(
                              color: SpColors.textSecondary,
                            ),
                          ),
                          SpStatusBadge(
                            label: statusBadgeLabel,
                            emphasized: isCompleted,
                            error: isOverdue,
                          ),
                        ],
                      ),
                      const SizedBox(height: SpTokens.space4),
                      SpAmountText(
                        SpFormatters.formatPkr(contract.remainingPaisa),
                        style: SpTypography.displayLg,
                        textAlign: TextAlign.start,
                      ),
                      const SizedBox(height: SpTokens.space4),
                      Text(
                        '${customer?.fullName ?? 'Customer'} · ${bike?.displayName ?? 'Bike'} · Gross ${SpFormatters.formatPkr(contract.grossPaisa)}',
                        style: SpTypography.tabular(
                          SpTypography.bodyMd.copyWith(
                            color: SpColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: SpTokens.space12),
                      const Divider(height: 1),
                      const SizedBox(height: SpTokens.space12),
                      _ContractDetailRow(
                        label: 'Down + upfront tax paid',
                        value: SpFormatters.formatPkr(contract.upfrontPaisa),
                      ),
                      if (nextDue != null) ...[
                        const SizedBox(height: SpTokens.space8),
                        _ContractDetailRow(
                          label: 'Next due date',
                          value: SpFormatters.formatDate(nextDue),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: SpTokens.space16),
                if (customer != null)
                  SpListRow(
                    leading: _InitialsCircle(initials: customer.initials),
                    title: customer.fullName,
                    subtitle: '${customer.maskedPhone} · View customer profile',
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: SpColors.textSecondary,
                    ),
                    onTap: () => SpWorkspaceNavigator.openCustomerProfile(
                      context,
                      customerUid: customer.uid,
                    ),
                  ),
                if (bike != null)
                  SpListRow(
                    leading: const SpBikePlaceholder(),
                    title: '${bike.displayName} · ${bike.modelYear}',
                    subtitle: '${bike.engineNumber} · View bike details',
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: SpColors.textSecondary,
                    ),
                    onTap: () => SpWorkspaceNavigator.openBikeDetail(
                      context,
                      bikeUid: bike.uid,
                    ),
                  ),
                const SizedBox(height: SpTokens.space24),
                const Text('Contract Terms', style: SpTypography.headlineMd),
                const SizedBox(height: SpTokens.space8),
                const Divider(height: 1),
                _ContractDetailRow(
                  label: 'Cash price',
                  value: SpFormatters.formatPkr(contract.cashPricePaisa),
                  padded: true,
                ),
                const Divider(height: 1),
                _ContractDetailRow(
                  label: 'Markup',
                  value: SpFormatters.formatPkr(contract.markupPaisa),
                  padded: true,
                ),
                const Divider(height: 1),
                _ContractDetailRow(
                  label: 'Total contract',
                  value: SpFormatters.formatPkr(contract.totalAmountPaisa),
                  padded: true,
                ),
                if (contract.taxPaisa > 0) ...[
                  const Divider(height: 1),
                  _ContractDetailRow(
                    label: 'Sales tax (upfront)',
                    value: SpFormatters.formatPkr(contract.taxPaisa),
                    padded: true,
                  ),
                ],
                const Divider(height: 1),
                _ContractDetailRow(
                  label: 'Monthly EMI',
                  value:
                      '${SpFormatters.formatPkr(contract.monthlyEmiPaisa)} × ${contract.months} months',
                  padded: true,
                ),
                const Divider(height: 1),
                _ContractDetailRow(
                  label: 'Total paid',
                  value: SpFormatters.formatPkr(contract.totalPaidPaisa),
                  padded: true,
                ),
                const Divider(height: 1),
                const SizedBox(height: SpTokens.space24),
                Text(
                  'Schedule (${contract.months} EMIs)',
                  style: SpTypography.headlineMd,
                ),
                const SizedBox(height: SpTokens.space8),
                const Divider(height: 1),
                for (final slot in schedule) _ScheduleSlotRow(slot: slot),
                const SizedBox(height: SpTokens.space24),
                const Text('Payment History', style: SpTypography.headlineMd),
                const SizedBox(height: SpTokens.space8),
                const Divider(height: 1),
                if (payments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: SpTokens.space12,
                    ),
                    child: Text(
                      'No payments recorded yet.',
                      style: SpTypography.bodyMd.copyWith(
                        color: SpColors.textSecondary,
                      ),
                    ),
                  )
                else
                  for (final payment in payments)
                    _PaymentHistoryRow(payment: payment),
                const SizedBox(height: SpTokens.space16),
                Text(
                  'Read-only contract snapshot (R1). Collect payments from your showroom Windows PC.',
                  style: SpTypography.labelSm.copyWith(
                    color: SpColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(SpTokens.space16),
            decoration: const BoxDecoration(
              color: SpColors.white,
              border: Border(top: BorderSide(color: SpColors.borderSubtle)),
            ),
            child: SafeArea(
              top: false,
              child: SpPrimaryButton(
                label: 'Download PDF',
                icon: Icons.picture_as_pdf_outlined,
                onPressed: () => SpWorkspaceNavigator.openPdfPreview(
                  context,
                  spec: _buildContractPdf(
                    controller,
                    contract,
                    customer,
                    bike,
                    schedule,
                    payments,
                  ),
                ),
              ),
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
          child: SpStateView.loading(message: 'Loading contract statement...'),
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
                'Contract details are unavailable until you Go Online again on your Windows PC.',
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
              : 'Unable to load contract',
          message:
              'Connect to the internet at least once to load contract statements onto this phone.',
          onRetry: controller.pullToRefresh,
        ),
      ),
    );
  }
}

class _InitialsCircle extends StatelessWidget {
  const _InitialsCircle({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: SpColors.surfaceCard,
        shape: BoxShape.circle,
        border: Border.all(color: SpColors.borderSubtle),
      ),
      child: Text(
        initials,
        style: SpTypography.bodyStrong.copyWith(color: SpColors.navy),
      ),
    );
  }
}

class _ContractDetailRow extends StatelessWidget {
  const _ContractDetailRow({
    required this.label,
    required this.value,
    this.padded = false,
  });

  final String label;
  final String value;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: padded ? SpTokens.space12 : 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            flex: 1,
            fit: FlexFit.loose,
            child: Text(
              label,
              style: SpTypography.bodyMd.copyWith(color: SpColors.textSecondary),
            ),
          ),
          const SizedBox(width: SpTokens.space12),
          Expanded(
            flex: 1,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: SpTypography.tabular(SpTypography.bodyStrong),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleSlotRow extends StatelessWidget {
  const _ScheduleSlotRow({required this.slot});

  final ScheduleSlot slot;

  @override
  Widget build(BuildContext context) {
    final statusLabel = slot.isPaid
        ? 'Paid'
        : (slot.isOverdue
            ? 'Overdue'
            : (slot.isDueToday ? 'Due today' : 'Upcoming'));
    final statusColor = slot.isPaid
        ? SpColors.successText
        : (slot.isOverdue
            ? SpColors.errorText
            : (slot.isDueToday ? SpColors.warningText : SpColors.textSecondary));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: SpTokens.space12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'EMI ${slot.installmentNumber} · ${SpFormatters.formatDate(slot.dueDate)}',
                      style: SpTypography.tabular(SpTypography.bodyStrong),
                    ),
                    const SizedBox(height: SpTokens.space4),
                    Text(
                      statusLabel,
                      style: SpTypography.labelSm.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: SpTokens.space12),
              SpAmountText(
                SpFormatters.formatPkr(slot.amountPaisa),
                style: SpTypography.bodyStrong,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _PaymentHistoryRow extends StatelessWidget {
  const _PaymentHistoryRow({required this.payment});

  final PaymentRecord payment;

  @override
  Widget build(BuildContext context) {
    final title =
        payment.isDownPayment ? 'Down Payment' : 'Installment Payment';
    final taxNote = payment.taxIncludedPaisa > 0
        ? ' · incl. ${SpFormatters.formatPkr(payment.taxIncludedPaisa)} tax'
        : '';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: SpTokens.space12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: SpTypography.bodyStrong),
                    const SizedBox(height: SpTokens.space4),
                    Text(
                      '${SpFormatters.formatDate(payment.paymentDate)} · ${payment.method}$taxNote',
                      style: SpTypography.tabular(SpTypography.labelSm),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: SpTokens.space12),
              SpAmountText(
                SpFormatters.formatPkr(payment.amountPaisa),
                style: SpTypography.bodyStrong,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
