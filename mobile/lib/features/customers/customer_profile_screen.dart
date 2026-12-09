import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:showroom_domain/showroom_domain.dart';
import 'package:showroom_pdf/showroom_pdf.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_bike_placeholder.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_list_row.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../data/fixtures/fixture_ledger_builder.dart';
import '../../data/models/bike_record.dart';
import '../../data/models/customer_record.dart';
import '../../data/models/pdf_document_spec.dart';
import '../../data/models/sale_record.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';
import 'customer_history.dart';
import 'customer_sync_state.dart';

class CustomerProfileScreen extends StatelessWidget {
  const CustomerProfileScreen({
    super.key,
    required this.customerUid,
    this.launchPhone,
  });

  final String customerUid;
  final Future<bool> Function(Uri)? launchPhone;

  static Uri? _dialUri(String phone) {
    final number = phone.replaceAll(RegExp(r'[\s().\-]'), '');
    if (!RegExp(r'^\+?\d+$').hasMatch(number)) return null;
    return Uri(scheme: 'tel', path: number);
  }

  Future<void> _call(BuildContext context, Uri? uri, String maskedPhone,
      {required bool demo}) async {
    if (demo) {
      _showCallMessage(context, 'Example call to $maskedPhone.');
      return;
    }
    if (uri == null) return;
    var opened = false;
    try {
      final dial = launchPhone;
      opened = dial == null
          ? await launchUrl(uri, mode: LaunchMode.externalApplication)
          : await dial(uri);
    } on PlatformException {
      // Some Android devices have no dialer registered for tel: links.
    } on MissingPluginException {
      // The launcher may be unavailable in a local preview build.
    }
    if (!opened && context.mounted) {
      _showCallMessage(context, 'Could not open the phone dialer.');
    }
  }

  void _showCallMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  PdfDocumentSpec _buildCustomerPdf(
    MockAppController controller,
    CustomerRecord customer,
    WorkspaceDataset ds,
    CustomerHistory history,
    List<SaleRecord> cashSales,
  ) {
    final ws = controller.currentWorkspace;
    final contracts = history.contracts;
    final date = DateFormat('dd/MM/yyyy');
    final sales = [...history.sales]..sort((a, b) => b.saleDate.compareTo(a.saleDate));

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
      reportContent: DesktopReports().customer({
        'fullName': customer.fullName,
        'phoneNumber': customer.maskedPhone,
        'cnicNumber': customer.maskedCnic,
      }, [
        for (final sale in sales)
          _statementRow(ds, sale, date),
      ]),
      summaryRows: [
        PdfLineItem(
          label: 'Total business value',
          value: SpFormatters.formatPkr(history.businessValuePaisa),
        ),
        PdfLineItem(
          label: 'Active EMI remaining',
          value: SpFormatters.formatPkr(
              history.activeRemainingPaisa(ds.clock.now())),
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

  Map<String, dynamic> _statementRow(
      WorkspaceDataset ds, SaleRecord sale, DateFormat date) {
    final installment = sale.saleType == SaleType.installment;
    final contract = ds.contractByUid(sale.contractUid ?? '');
    final total = contract?.totalAmountPaisa ?? sale.netAmountPaisa;
    final paid = installment
        ? contract?.totalPaidPaisa ?? sale.receivedPaisa
        : (sale.receivedPaisa > 0 ? sale.receivedPaisa : sale.netAmountPaisa);
    return {
      'date': date.format(sale.saleDate),
      'vehicle': ds.bikeByUid(sale.bikeUid)?.displayName ?? 'Vehicle',
      'type': installment ? 'Installment' : 'Cash',
      'totalPrice': (total + sale.taxPaisa) / 100,
      'amountPaid': (paid + sale.taxPaisa) / 100,
      if (sale.taxPaisa != 0) 'saleTax': sale.taxPaisa / 100,
      'amountRemaining': (total > paid ? total - paid : 0) / 100,
    };
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    if (!controller.showsCachedData || controller.isOnlineCopyDeleted) {
      return Scaffold(
        appBar: SpAppBar(
            title: 'Customer Profile', subtitle: ds.branchName, showBack: true),
        body: CustomerBlockedView(controller: controller, profile: true),
      );
    }

    final customer = ds.customerByUid(customerUid);
    if (customer == null) {
      return Scaffold(
        appBar: const SpAppBar(title: 'Customer Profile', showBack: true),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(SpTokens.space16),
            child: SpStateView.empty(
              icon: Icons.person_off_outlined,
              title: 'Customer not found',
              message: 'We could not find this customer in ${ds.branchName}.',
            ),
          ),
        ),
      );
    }

    final history = CustomerHistory.forCustomer(ds, customer.uid);
    final now = ds.clock.now();
    final contracts = history.contracts
      ..sort((a, b) => b.contractDate.compareTo(a.contractDate));
    final cashSales = history.sales
        .where((s) => s.saleType == SaleType.cash)
        .toList()
      ..sort((a, b) => b.saleDate.compareTo(a.saleDate));
    final linkedBikes = <BikeRecord>[
      for (final uid in history.bikeUids)
        if (ds.bikeByUid(uid) case final bike?) bike,
    ];
    final phoneUri = _dialUri(customer.phone);
    final demoCall = controller.isDemo || controller.ownerSource == null;

    return Scaffold(
      appBar: SpAppBar(
        title: customer.fullName,
        subtitle: ds.branchName,
        showBack: true,
      ),
      body: RefreshIndicator(
        onRefresh: controller.pullToRefresh,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(SpTokens.space16),
                children: [
                  CustomerCacheBanner(controller: controller, profile: true),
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
                                border:
                                    Border.all(color: SpColors.borderSubtle),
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
                          onPressed: demoCall || phoneUri != null
                              ? () => _call(
                                  context, phoneUri, customer.maskedPhone,
                                  demo: demoCall)
                              : null,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: SpColors.navy,
                            backgroundColor: SpColors.white,
                            side:
                                const BorderSide(color: SpColors.borderControl),
                            minimumSize:
                                const Size(SpTokens.minTouchTarget, 44),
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
                          label: const Text('Call',
                              style: SpTypography.bodyStrong),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: SpTokens.space12),
                  SpListRow(
                    title: 'Total business value',
                    trailing: SpAmountText(
                        SpFormatters.formatPkr(history.businessValuePaisa)),
                  ),
                  SpListRow(
                    title: 'Active EMI remaining',
                    trailing: SpAmountText(SpFormatters.formatPkr(
                        history.activeRemainingPaisa(now))),
                  ),
                  const SizedBox(height: SpTokens.space24),
                  const Text('Contracts & Bikes',
                      style: SpTypography.headlineMd),
                  const SizedBox(height: SpTokens.space8),
                  const Divider(height: 1),
                  if (contracts.isEmpty && linkedBikes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: SpTokens.space16,
                      ),
                      child: Text(
                        'This customer has no contracts or bike purchases to show.',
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
                            '${_contractStatus(c.derivedStatus(now))} · Remaining ${SpFormatters.formatPkr(c.remainingPaisa)}',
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
                      borderRadius:
                          BorderRadius.circular(SpTokens.radiusControl),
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
                          'View the original CNIC photos and signed agreements on your showroom computer.',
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
                      history,
                      cashSales,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _contractStatus(ContractStatusEnum status) => switch (status) {
        ContractStatusEnum.active => 'Active',
        ContractStatusEnum.partiallyPaid => 'Partially paid',
        ContractStatusEnum.overdue => 'Overdue',
        ContractStatusEnum.completed => 'Completed',
        ContractStatusEnum.defaulted => 'Defaulted',
      };
}
// Authored by: Moazzam Samoo
