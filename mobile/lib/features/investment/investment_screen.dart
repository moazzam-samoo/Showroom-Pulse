import 'package:flutter/material.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/fixtures/fixture_ledger_builder.dart';
import '../../data/models/investment_record.dart';
import '../../data/models/pdf_document_spec.dart';
import '../../data/models/subscription_info.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class InvestmentScreen extends StatelessWidget {
  const InvestmentScreen({super.key});

  PdfDocumentSpec _buildInvestmentPdf(
    MockAppController controller,
    WorkspaceDataset ds,
  ) {
    final ws = controller.currentWorkspace;
    return PdfDocumentSpec(
      kind: PdfDocumentKind.investmentSummary,
      title: 'Investment & Capital Summary',
      showroomName: ds.showroomName,
      branchName: ds.branchName,
      periodLabel: 'All Sources of Capital',
      asOfLabel: 'As of ${SpFormatters.formatShortDateTime(ws.lastUpdated)}',
      pageCount: 1,
      suggestedFileName: 'ShowroomPulse_${ds.branchName}_Investment.pdf',
      summaryRows: [
        PdfLineItem(
          label: 'Total invested capital',
          value: SpFormatters.formatPkr(ds.totalInvestedPaisa),
        ),
        PdfLineItem(
          label: 'Allocated in bikes',
          value: SpFormatters.formatPkr(ds.totalAllocatedCostPaisa),
        ),
        PdfLineItem(
          label: 'Returned capital',
          value: SpFormatters.formatPkr(ds.totalReturnsPaisa),
        ),
        PdfLineItem(
          label: 'Available cash',
          value: SpFormatters.formatPkr(ds.availableCashPaisa),
        ),
      ],
      sections: [
        PdfSection(
          heading: 'Capital Pools',
          items: [
            for (final p in ds.poolSummaries)
              PdfLineItem(
                label: p.label,
                value: SpFormatters.formatPkr(p.injectedPaisa),
                sublabel:
                    '${p.subtitle} · Avail ${SpFormatters.formatPkr(p.availablePaisa)}',
              ),
          ],
        ),
        PdfSection(
          heading: 'Tax Liability (Held Separately)',
          items: [
            PdfLineItem(
              label: 'Net Tax Liability',
              value: SpFormatters.formatPkr(ds.netTaxLiabilityPaisa),
            ),
            PdfLineItem(
              label: 'Tax collected (active)',
              value: SpFormatters.formatPkr(ds.activeTaxCollectedPaisa),
            ),
            PdfLineItem(
              label: 'Remitted to authority',
              value: SpFormatters.formatPkr(ds.totalRemittancesPaisa),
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

    return Scaffold(
      appBar: SpAppBar(
        title: 'Investment & Capital',
        subtitle: ds.branchName,
        showBack: true,
      ),
      body: isBlocked
          ? _buildBlocked(controller, sync, isDeleted)
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(SpTokens.space16),
                    children: [
                      if (sync == SyncScenario.offlineCached) ...[
                        SpStatusBanner(
                          message:
                              'Offline. Showing saved capital summary as of ${SpFormatters.formatShortDateTime(ws.lastUpdated)}.',
                          icon: Icons.cloud_off_rounded,
                          tone: SpBannerTone.warning,
                        ),
                        const SizedBox(height: SpTokens.space12),
                      ],
                      Container(
                        padding: const EdgeInsets.all(SpTokens.space16),
                        decoration: BoxDecoration(
                          color: SpColors.surfaceKpiCyan,
                          borderRadius:
                              BorderRadius.circular(SpTokens.radiusCard),
                          border: Border.all(
                            color: SpColors.cyan.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Total Invested Capital',
                              style: SpTypography.labelSm.copyWith(
                                color: SpColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: SpTokens.space4),
                            SpAmountText(
                              SpFormatters.formatPkr(ds.totalInvestedPaisa),
                              style: SpTypography.displayLg,
                              textAlign: TextAlign.start,
                            ),
                            const SizedBox(height: SpTokens.space12),
                            const Divider(height: 1),
                            const SizedBox(height: SpTokens.space12),
                            Row(
                              children: [
                                Expanded(
                                  child: _MiniCapitalMetric(
                                    label: 'Allocated',
                                    value: SpFormatters.formatCompactLakhs(
                                      ds.totalAllocatedCostPaisa,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: SpTokens.space8),
                                Expanded(
                                  child: _MiniCapitalMetric(
                                    label: 'Returned',
                                    value: SpFormatters.formatCompactLakhs(
                                      ds.totalReturnsPaisa,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: SpTokens.space8),
                                Expanded(
                                  child: _MiniCapitalMetric(
                                    label: 'Available',
                                    value: SpFormatters.formatCompactLakhs(
                                      ds.availableCashPaisa,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: SpTokens.space24),
                      const Text(
                        'Capital Pools',
                        style: SpTypography.headlineMd,
                      ),
                      const SizedBox(height: SpTokens.space8),
                      const Divider(height: 1),
                      for (final pool in ds.poolSummaries) _PoolRow(pool: pool),
                      const SizedBox(height: SpTokens.space24),
                      const Text(
                        'Tax Liability',
                        style: SpTypography.headlineMd,
                      ),
                      const SizedBox(height: SpTokens.space12),
                      Container(
                        padding: const EdgeInsets.all(SpTokens.space16),
                        decoration: BoxDecoration(
                          color: SpColors.surfaceCard,
                          borderRadius:
                              BorderRadius.circular(SpTokens.radiusCard),
                          border: Border.all(color: SpColors.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _TaxSummaryRow(
                              label: 'Net Tax Liability',
                              value: SpFormatters.formatPkr(
                                ds.netTaxLiabilityPaisa,
                              ),
                              strongValue: true,
                            ),
                            const SizedBox(height: SpTokens.space8),
                            _TaxSummaryRow(
                              label: 'Tax collected (active)',
                              value: SpFormatters.formatPkr(
                                ds.activeTaxCollectedPaisa,
                              ),
                            ),
                            const SizedBox(height: SpTokens.space8),
                            _TaxSummaryRow(
                              label: 'Remitted to authority',
                              value: SpFormatters.formatPkr(
                                ds.totalRemittancesPaisa,
                              ),
                            ),
                            const SizedBox(height: SpTokens.space12),
                            const Divider(height: 1),
                            const SizedBox(height: SpTokens.space8),
                            Text(
                              'Held separately from showroom capital and profit.',
                              style: SpTypography.labelSm.copyWith(
                                color: SpColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: SpTokens.space16),
                      Text(
                        'To add or withdraw capital, use your showroom computer.',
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
                    border: Border(
                      top: BorderSide(color: SpColors.borderSubtle),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: SpPrimaryButton(
                      label: 'Download PDF',
                      icon: Icons.picture_as_pdf_outlined,
                      onPressed: () => SpWorkspaceNavigator.openPdfPreview(
                        context,
                        spec: _buildInvestmentPdf(controller, ds),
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
          child: SpStateView.loading(message: 'Loading capital summary...'),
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
                'Investment and capital summaries are unavailable until you Go Online again on your Windows PC.',
          ),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(SpTokens.space16),
        child: SpStateView.error(
          title: sync == SyncScenario.offlineNoCache
              ? 'Offline: No saved data'
              : 'Could not load capital summary',
          message:
              'Connect to the internet at least once to load pool balances onto this phone.',
          onRetry: controller.pullToRefresh,
        ),
      ),
    );
  }
}

class _MiniCapitalMetric extends StatelessWidget {
  const _MiniCapitalMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: SpTypography.labelSm.copyWith(color: SpColors.textSecondary),
        ),
        const SizedBox(height: SpTokens.space4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SpAmountText(
            value,
            style: SpTypography.bodyStrong,
            textAlign: TextAlign.start,
          ),
        ),
      ],
    );
  }
}

class _PoolRow extends StatelessWidget {
  const _PoolRow({required this.pool});

  final PoolSummary pool;

  @override
  Widget build(BuildContext context) {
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
                    Text(pool.label, style: SpTypography.bodyStrong),
                    const SizedBox(height: SpTokens.space4),
                    Text(
                      '${pool.subtitle} · Avail ${SpFormatters.formatPkr(pool.availablePaisa)}',
                      style: SpTypography.tabular(SpTypography.labelSm),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: SpTokens.space12),
              SpAmountText(
                SpFormatters.formatPkr(pool.injectedPaisa),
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

class _TaxSummaryRow extends StatelessWidget {
  const _TaxSummaryRow({
    required this.label,
    required this.value,
    this.strongValue = false,
  });

  final String label;
  final String value;
  final bool strongValue;

  @override
  Widget build(BuildContext context) {
    return Row(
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
            style: SpTypography.tabular(
              strongValue ? SpTypography.labelLg : SpTypography.bodyStrong,
            ),
          ),
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
