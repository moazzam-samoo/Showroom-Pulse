import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_bike_placeholder.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_debug_sheet.dart';
import '../../core/widgets/sp_list_row.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/fixtures/fixture_ledger_builder.dart';
import '../../data/models/bike_record.dart';
import '../../data/models/contract_record.dart';
import '../../data/models/customer_record.dart';
import '../../data/models/pdf_document_spec.dart';
import '../../data/models/sale_record.dart';
import '../../data/models/subscription_info.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class CustomerProfileScreen extends StatelessWidget {
  const CustomerProfileScreen({
    super.key,
    required this.customerUid,
  });

  final String customerUid;

  void _simulateCall(BuildContext context, CustomerRecord customer) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Preview only: calling ${customer.maskedPhone} is simulated (no dialer or phone permission in R1).',
          ),
        ),
      );
  }

  PdfDocumentSpec _buildCustomerPdf(
    MockAppController controller,
    CustomerRecord customer,
    WorkspaceDataset ds,
    List<ContractRecord> contracts,
    List<SaleRecord> cashSales,
  ) {
    final ws = controller.currentWorkspace;
    final totalRemaining = contracts.fold<int>(
      0,
      (sum, c) => sum + c.remainingPaisa,
    );
    final totalGross = contracts.fold<int>(0, (sum, c) => sum + c.grossPaisa) +
        cashSales.fold<int>(0, (sum, s) => sum + s.netAmountPaisa + s.taxPaisa);

    return PdfDocumentSpec(
      kind: PdfDocumentKind.customerStatement,
      title: 'Customer Statement · ${customer.fullName}',
      showroomName: ds.showroomName,
      branchName: ds.branchName,
      periodLabel: '${customer.maskedPhone} · ${customer.maskedCnic}',
      asOfLabel: 'As of ${SpFormatters.formatShortDateTime(ws.lastUpdated)}',
      pageCount: 1,
      suggestedFileName:
          'ShowroomPulse_${customer.fullName.replaceAll(' ', '_')}.pdf',
      summaryRows: [
        PdfLineItem(
          label: 'Total business value',
          value: SpFormatters.formatPkr(totalGross),
        ),
        PdfLineItem(
          label: 'Active EMI remaining',
          value: SpFormatters.formatPkr(totalRemaining),
        ),
      ],
      sections: [
        if (contracts.isNotEmpty)
          PdfSection(
            heading: 'Installment Contracts',
            items: [
              for (final c in contracts)
                PdfLineItem(
                  label:
                      'Contract ${c.contractNumber} · ${ds.bikeByUid(c.bikeUid)?.displayName ?? ''}',
                  value: SpFormatters.formatPkr(c.remainingPaisa),
                  sublabel:
                      'Remaining · ${c.months} EMIs · Gross ${SpFormatters.formatPkr(c.grossPaisa)}',
                ),
            ],
          ),
        if (cashSales.isNotEmpty)
          PdfSection(
            heading: 'Cash Purchases',
            items: [
              for (final s in cashSales)
                PdfLineItem(
                  label:
                      'Invoice ${s.invoiceNumber} · ${ds.bikeByUid(s.bikeUid)?.displayName ?? ''}',
                  value: SpFormatters.formatPkr(s.netAmountPaisa),
                  sublabel: SpFormatters.formatDate(s.saleDate),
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

    final customer = ds.customerByUid(customerUid);
    if (!isBlocked && customer == null) {
      return Scaffold(
        appBar: const SpAppBar(title: 'Customer Profile', showBack: true),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(SpTokens.space16),
            child: SpStateView.empty(
              icon: Icons.person_off_outlined,
              title: 'Customer not found',
              message:
                  'This customer record is not present in the current ${ds.branchName} snapshot.',
            ),
          ),
        ),
      );
    }

    if (isBlocked || customer == null) {
      return Scaffold(
        appBar: SpAppBar(
          title: 'Customer Profile',
          subtitle: ds.branchName,
          showBack: true,
        ),
        body: _buildBlocked(controller, sync, isDeleted),
      );
    }

    final contracts =
        ds.contracts.where((c) => c.customerUid == customer.uid).toList();
    final customerSales =
        ds.sales.where((s) => s.customerUid == customer.uid).toList();
    final cashSales = customerSales
        .where((s) => s.saleType == SaleType.cash)
        .toList();

    final linkedBikeUids = <String>{
      for (final c in contracts) c.bikeUid,
      for (final s in customerSales) s.bikeUid,
    };
    final linkedBikes = <BikeRecord>[
      for (final uid in linkedBikeUids)
        if (ds.bikeByUid(uid) != null) ds.bikeByUid(uid)!,
    ];

    return Scaffold(
      appBar: SpAppBar(
        title: customer.fullName,
        subtitle: '${ds.branchName} · Read-only',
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
                        'Offline cached customer profile as of ${SpFormatters.formatShortDateTime(ws.lastUpdated)}.',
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
                  child: Wrap(
                    spacing: SpTokens.space12,
                    runSpacing: SpTokens.space12,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: SpColors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: SpColors.borderSubtle),
                            ),
                            child: Text(
                              customer.initials,
                              style: SpTypography.bodyStrong.copyWith(
                                color: SpColors.navy,
                              ),
                            ),
                          ),
                          const SizedBox(width: SpTokens.space12),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  customer.maskedPhone,
                                  style: SpTypography.tabular(
                                    SpTypography.labelLg,
                                  ),
                                ),
                                const SizedBox(height: SpTokens.space4),
                                Text(
                                  'CNIC: ${customer.maskedCnic}',
                                  style: SpTypography.tabular(
                                    SpTypography.labelSm,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _simulateCall(context, customer),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SpColors.navy,
                          backgroundColor: SpColors.white,
                          side: const BorderSide(color: SpColors.borderControl),
                          minimumSize: const Size(SpTokens.minTouchTarget, 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: SpTokens.space16,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              SpTokens.radiusControl,
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.phone_outlined, size: 18),
                        label: const Text('Call', style: SpTypography.bodyStrong),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: SpTokens.space24),
                const Text('Contracts & Bikes', style: SpTypography.headlineMd),
                const SizedBox(height: SpTokens.space8),
                const Divider(height: 1),
                if (contracts.isEmpty && linkedBikes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: SpTokens.space16,
                    ),
                    child: Text(
                      'No synced contracts or bike purchases for this customer.',
                      style: SpTypography.bodyMd.copyWith(
                        color: SpColors.textSecondary,
                      ),
                    ),
                  )
                else ...[
                  for (final c in contracts)
                    SpListRow(
                      title:
                          'Contract ${c.contractNumber} · ${ds.bikeByUid(c.bikeUid)?.displayName ?? ''}',
                      subtitle:
                          'Remaining ${SpFormatters.formatPkr(c.remainingPaisa)} · ${c.months} EMIs',
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: SpColors.textSecondary,
                      ),
                      onTap: () => SpWorkspaceNavigator.openContractDetail(
                        context,
                        contractUid: c.uid,
                      ),
                    ),
                  for (final sale in cashSales)
                    SpListRow(
                      title:
                          'Cash Purchase · ${ds.bikeByUid(sale.bikeUid)?.displayName ?? ''}',
                      subtitle:
                          'Invoice ${sale.invoiceNumber} · ${SpFormatters.formatPkr(sale.netAmountPaisa)} · ${SpFormatters.formatDate(sale.saleDate)}',
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: SpColors.textSecondary,
                      ),
                      onTap: () => SpWorkspaceNavigator.openBikeDetail(
                        context,
                        bikeUid: sale.bikeUid,
                      ),
                    ),
                  for (final b in linkedBikes)
                    SpListRow(
                      leading: const SpBikePlaceholder(),
                      title: '${b.displayName} · ${b.modelYear}',
                      subtitle: '${b.statusLabel} · ${b.engineNumber}',
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: SpColors.textSecondary,
                      ),
                      onTap: () => SpWorkspaceNavigator.openBikeDetail(
                        context,
                        bikeUid: b.uid,
                      ),
                    ),
                ],
                const SizedBox(height: SpTokens.space24),
                const Text('Documents', style: SpTypography.headlineMd),
                const SizedBox(height: SpTokens.space12),
                Container(
                  padding: const EdgeInsets.all(SpTokens.space16),
                  decoration: BoxDecoration(
                    color: SpColors.white,
                    borderRadius: BorderRadius.circular(SpTokens.radiusControl),
                    border: Border.all(color: SpColors.borderControl),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.verified_user_outlined,
                            color: SpColors.navy,
                            size: 20,
                          ),
                          const SizedBox(width: SpTokens.space8),
                          const Expanded(
                            child: Text(
                              'CNIC & Sale Agreement',
                              style: SpTypography.bodyStrong,
                            ),
                          ),
                          const SizedBox(width: SpTokens.space8),
                          const SpStatusBadge(label: 'PC only'),
                        ],
                      ),
                      const SizedBox(height: SpTokens.space8),
                      Text(
                        'Customer CNIC photos and signed agreements remain on your showroom Windows PC and are not synced to phones in R1.',
                        style: SpTypography.labelSm.copyWith(
                          color: SpColors.textSecondary,
                        ),
                      ),
                    ],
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
                  spec: _buildCustomerPdf(
                    controller,
                    customer,
                    ds,
                    contracts,
                    cashSales,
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
          child: SpStateView.loading(message: 'Loading customer profile...'),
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
                'Customer profiles are unavailable until you Go Online again on your Windows PC.',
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
              : 'Unable to load customer',
          message:
              'Connect to the internet at least once to load customer profiles onto this phone.',
          onRetry: controller.pullToRefresh,
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
