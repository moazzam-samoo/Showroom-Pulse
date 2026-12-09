import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/utils/sp_motion.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_bottom_sheet.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_filter_pills.dart';
import '../../core/widgets/sp_kpi_card.dart';
import '../../core/widgets/sp_list_row.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/sync_status.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';
import '../home/home_kpi_details.dart';
import 'reports_calculator.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int? _selectedBucketIndex;
  ReportRangeFilter? _lastRange;
  String? _lastChartPeriod;
  int _chartAnimEpoch = 0;
  int _lastTabIndex = -1;
  bool? _lastTabularMode;

  Future<void> _pickRange(
    BuildContext context,
    MockAppController controller,
  ) async {
    await SpBottomSheet.show<void>(
      context,
      builder: (ctx) {
        final current = controller.currentWorkspace.reportRange;
        return Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Select Report Period',
                  style: SpTypography.headlineMd),
              const SizedBox(height: SpTokens.space12),
              for (final r in ReportRangeFilter.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    ReportsCalculator.labelForRange(r),
                    style: r == current
                        ? SpTypography.bodyStrong
                        : SpTypography.bodyMd,
                  ),
                  trailing: r == current
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: SpColors.cyan,
                        )
                      : null,
                  onTap: () {
                    controller.setReportRange(r);
                    Navigator.of(ctx).pop();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    final isDeleted = controller.isOnlineCopyDeleted;
    final isBlocked = !controller.showsCachedData || isDeleted;

    final summary = ReportsCalculator.compute(ds, ws.reportRange);

    return Scaffold(
      appBar: SpAppBar(
        title: 'Reports',
        subtitle: isBlocked
            ? ds.branchName
            : '${ds.branchName} · ${summary.periodSubtitle}',
        actions: [
          if (!isBlocked)
            Padding(
              padding: const EdgeInsets.only(right: SpTokens.space4),
              child: OutlinedButton.icon(
                onPressed: () => _pickRange(context, controller),
                style: OutlinedButton.styleFrom(
                  foregroundColor: SpColors.navy,
                  backgroundColor: SpColors.white,
                  side: const BorderSide(color: SpColors.borderControl),
                  padding: const EdgeInsets.symmetric(
                    horizontal: SpTokens.space12,
                    vertical: SpTokens.space4,
                  ),
                  minimumSize: const Size(SpTokens.minTouchTarget, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(SpTokens.radiusControl),
                  ),
                ),
                icon: const Icon(Icons.calendar_today_outlined, size: 16),
                label: Text(
                  summary.rangeLabel,
                  style: SpTypography.bodyStrong,
                ),
              ),
            ),
        ],
      ),
      body: _buildBody(
        context,
        controller: controller,
        summary: summary,
        isDeleted: isDeleted,
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required MockAppController controller,
    required ReportPeriodSummary summary,
    required bool isDeleted,
  }) {
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    final sync = controller.syncScenario;

    if (isDeleted) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.empty(
            icon: Icons.cloud_off_rounded,
            title: 'Online copy deleted',
            message:
                'No Cloud reports are available until you Go Online again on your Windows PC.',
          ),
        ),
      );
    }

    final block = controller.pcBlock;
    if (!controller.showsCachedData && block != null) {
      final update = block == PcBlock.needsPcUpdate;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.empty(
            icon: Icons.hourglass_empty_rounded,
            title: update
                ? 'Update Showroom Pulse on your PC'
                : 'Waiting for your PC',
            message: update
                ? 'Install the latest Showroom Pulse on your PC to load reports.'
                : 'Keep Showroom Pulse open on your PC until its first upload finishes.',
            actionLabel: 'Check Again',
            onAction: controller.pullToRefresh,
          ),
        ),
      );
    }

    if (!controller.showsCachedData &&
        (sync == SyncScenario.offlineNoCache ||
            sync == SyncScenario.errorRetry)) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.error(
            title: sync == SyncScenario.offlineNoCache
                ? 'Offline: No saved data'
                : 'Unable to load reports',
            message:
                'Connect to the internet at least once to load report summaries onto this phone.',
            onRetry: controller.pullToRefresh,
          ),
        ),
      );
    }

    if (!controller.showsCachedData) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.loading(
              message: 'Loading reports for ${ds.branchName}...'),
        ),
      );
    }

    final selectedSection = ws.selectedReportSection;
    final chartPeriod = summary.buckets.last.periodLabel;
    if (_lastRange != ws.reportRange || _lastChartPeriod != chartPeriod) {
      _lastRange = ws.reportRange;
      _lastChartPeriod = chartPeriod;
      _selectedBucketIndex = null;
    }
    if (ws.activeTabIndex == 1 && _lastTabIndex != 1) {
      _chartAnimEpoch += 1;
    }
    _lastTabIndex = ws.activeTabIndex;
    if (_lastTabularMode == true && !ws.reportsTabularMode) {
      _chartAnimEpoch += 1;
    }
    _lastTabularMode = ws.reportsTabularMode;
    final activeBucket = _selectedBucketIndex != null &&
            _selectedBucketIndex! < summary.buckets.length
        ? summary.buckets[_selectedBucketIndex!]
        : null;
    final displayedBikesCount = activeBucket?.salesCount ?? summary.salesCount;
    final displayedSalesPaisa = activeBucket?.salesPaisa ?? summary.salesPaisa;
    final displayedNetProfitPaisa =
        activeBucket?.netProfitPaisa ?? summary.netProfitPaisa;
    final displayedGrossProfitPaisa =
        activeBucket?.grossProfitPaisa ?? summary.grossProfitPaisa;
    final displayedExpensesPaisa =
        activeBucket?.expensesPaisa ?? summary.expensesPaisa;
    final periodCaption = activeBucket == null
        ? summary.chartTitleSuffix
        : '${activeBucket.label} · ${activeBucket.periodLabel}';

    return RefreshIndicator(
      onRefresh: controller.pullToRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(SpTokens.space16),
        children: [
          if (sync == SyncScenario.offlineCached) ...[
            SpStatusBanner(
              message:
                  'Offline. Showing saved report as of ${SpFormatters.formatShortDateTime(ws.lastUpdated)}.',
              icon: Icons.cloud_off_rounded,
              tone: SpBannerTone.warning,
            ),
            const SizedBox(height: SpTokens.space12),
          ],
          if (sync == SyncScenario.errorRetry) ...[
            SpStatusBanner(
              message: 'Could not refresh. Showing the last saved copy.',
              icon: Icons.error_outline_rounded,
              tone: SpBannerTone.error,
              actionLabel: 'Retry',
              onAction: controller.pullToRefresh,
            ),
            const SizedBox(height: SpTokens.space12),
          ],
          SpFilterPills<ReportRangeFilter>(
            options: ReportRangeFilter.values,
            selected: ws.reportRange,
            labelBuilder: ReportsCalculator.labelForRange,
            onSelected: controller.setReportRange,
          ),
          const SizedBox(height: SpTokens.space12),
          SpKpiCard(
            selected: selectedSection == ReportSectionKind.salesAndProfit,
            onTap: () => controller
                .setSelectedReportSection(ReportSectionKind.salesAndProfit),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Sales & Profit',
                        style: SpTypography.headlineMd,
                      ),
                    ),
                    TextButton(
                      onPressed: controller.toggleReportsTabularMode,
                      style: TextButton.styleFrom(
                        foregroundColor: SpColors.navy,
                        minimumSize: const Size(48, 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: SpTokens.space8,
                        ),
                      ),
                      child: Text(
                        ws.reportsTabularMode ? 'Chart' : 'Table',
                        style: SpTypography.bodyStrong,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: SpTokens.space4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (activeBucket != null)
                      TextButton(
                        onPressed: () =>
                            setState(() => _selectedBucketIndex = null),
                        style: TextButton.styleFrom(
                          foregroundColor: SpColors.cyan,
                          minimumSize: const Size(36, 28),
                          padding: const EdgeInsets.symmetric(
                            horizontal: SpTokens.space8,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'All',
                          style: SpTypography.bodyStrong,
                        ),
                      ),
                    Flexible(
                      child: Text(
                        periodCaption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SpTypography.labelSm.copyWith(
                          color: activeBucket != null
                              ? SpColors.navy
                              : SpColors.textSecondary,
                          fontWeight: activeBucket != null
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: SpTokens.space12),
                if (ws.reportsTabularMode)
                  _ReportDataTable(buckets: summary.buckets)
                else
                  SalesBarChart(
                    buckets: summary.buckets,
                    animationKey: '${ws.reportRange.name}_$_chartAnimEpoch',
                    selectedIndex: _selectedBucketIndex,
                    onBarTap: (idx) {
                      controller.setSelectedReportSection(
                        ReportSectionKind.salesAndProfit,
                      );
                      setState(() {
                        _selectedBucketIndex =
                            _selectedBucketIndex == idx ? null : idx;
                      });
                    },
                  ),
                const SizedBox(height: SpTokens.space12),
                const Divider(height: 1),
                const SizedBox(height: SpTokens.space12),
                AnimatedSwitcher(
                  duration: SpMotion.duration(
                    context,
                    const Duration(milliseconds: 240),
                  ),
                  switchInCurve: SpMotion.standardOut,
                  switchOutCurve: SpMotion.standardOut,
                  transitionBuilder: (child, animation) {
                    if (SpMotion.isReduced(context)) {
                      return FadeTransition(opacity: animation, child: child);
                    }
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.12),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: Column(
                    key: ValueKey(
                      '${ws.reportRange.name}_${_selectedBucketIndex ?? 'all'}',
                    ),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _MetricLine(
                        label:
                            'Total sales ($displayedBikesCount ${displayedBikesCount == 1 ? 'bike' : 'bikes'})',
                        value: SpFormatters.formatPkr(displayedSalesPaisa),
                        emphasized: true,
                      ),
                      const SizedBox(height: SpTokens.space8),
                      _MetricLine(
                        label: 'Net profit',
                        value: SpFormatters.formatPkr(displayedNetProfitPaisa),
                        emphasized: true,
                      ),
                      const SizedBox(height: SpTokens.space4),
                      Text(
                        'Gross profit ${SpFormatters.formatPkr(displayedGrossProfitPaisa)} − expenses ${SpFormatters.formatPkr(displayedExpensesPaisa)}',
                        style: SpTypography.tabular(SpTypography.labelSm),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: SpTokens.space12),
          const Divider(height: 1),
          _SelectableReportRow(
            title: 'Outstanding EMIs',
            subtitle: '${summary.activeContractsCount} active contracts',
            amount: SpFormatters.formatPkr(summary.outstandingEmisPaisa),
            selected: selectedSection == ReportSectionKind.outstandingEmis,
            onTap: () => controller
                .setSelectedReportSection(ReportSectionKind.outstandingEmis),
          ),
          _SelectableReportRow(
            title: 'Stock Valuation',
            subtitle: '${summary.availableBikesCount} bikes at cost',
            amount: SpFormatters.formatPkr(summary.stockValuationPaisa),
            selected: selectedSection == ReportSectionKind.stockValuation,
            onTap: () => controller
                .setSelectedReportSection(ReportSectionKind.stockValuation),
          ),
          _SelectableReportRow(
            title: 'Tax Collected',
            subtitle: 'Liability separate from profit',
            amount: SpFormatters.formatPkr(summary.taxCollectedPaisa),
            selected: selectedSection == ReportSectionKind.taxSummary,
            onTap: () => controller
                .setSelectedReportSection(ReportSectionKind.taxSummary),
          ),
          SpListRow(
            title: 'Expenses',
            subtitle:
                '${summary.filteredExpenses.length} ${summary.filteredExpenses.length == 1 ? 'entry' : 'entries'} · Tap to view',
            trailing: SpAmountText(
              SpFormatters.formatPkr(summary.expensesPaisa),
              style: SpTypography.bodyStrong,
            ),
            onTap: () => HomeKpiDetails.showPeriodExpenses(
              context,
              periodLabel: summary.periodSubtitle,
              expenses: summary.filteredExpenses,
            ),
          ),
          if (selectedSection != ReportSectionKind.salesAndProfit) ...[
            const SizedBox(height: SpTokens.space12),
            _SelectedDetailCard(
              section: selectedSection,
              summary: summary,
            ),
          ],
          const SizedBox(height: SpTokens.space24),
          SpPrimaryButton(
            label: 'Download PDF',
            icon: Icons.picture_as_pdf_outlined,
            onPressed: () {
              final spec = ReportsCalculator.buildPdfSpec(
                ds: ds,
                range: ws.reportRange,
                section: selectedSection,
                asOf: ws.lastUpdated,
                salesBucket: activeBucket,
              );
              SpWorkspaceNavigator.openPdfPreview(context, spec: spec);
            },
          ),
        ],
      ),
    );
  }
}

class SalesBarChart extends StatelessWidget {
  const SalesBarChart({
    super.key,
    required this.buckets,
    required this.animationKey,
    this.selectedIndex,
    this.onBarTap,
  });

  final List<ReportChartBucket> buckets;
  final Object animationKey;
  final int? selectedIndex;
  final ValueChanged<int>? onBarTap;

  @override
  Widget build(BuildContext context) {
    final maxSales = buckets.fold<int>(
      0,
      (max, b) => math.max(max, b.salesPaisa),
    );
    final reduced = SpMotion.isReduced(context);

    return TweenAnimationBuilder<double>(
      key: ValueKey(animationKey),
      tween: Tween<double>(begin: reduced ? 1.0 : 0.0, end: 1.0),
      duration: SpMotion.duration(
        context,
        const Duration(milliseconds: 480),
      ),
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) {
        return SizedBox(
          height: 132,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < buckets.length; i++) ...[
                if (i > 0) const SizedBox(width: SpTokens.space12),
                Expanded(
                  child: _InteractiveBarColumn(
                    barKey: Key('report_bar_$i'),
                    bucket: buckets[i],
                    maxSales: maxSales,
                    progress: progress,
                    isActive: selectedIndex != null
                        ? selectedIndex == i
                        : buckets[i].isCurrent,
                    showTopAmount: selectedIndex == i,
                    onTap: onBarTap == null ? null : () => onBarTap!(i),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _InteractiveBarColumn extends StatelessWidget {
  const _InteractiveBarColumn({
    required this.barKey,
    required this.bucket,
    required this.maxSales,
    required this.progress,
    required this.isActive,
    required this.showTopAmount,
    required this.onTap,
  });

  final Key barKey;
  final ReportChartBucket bucket;
  final int maxSales;
  final double progress;
  final bool isActive;
  final bool showTopAmount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isActive,
      label:
          '${bucket.periodLabel}: ${SpFormatters.formatPkr(bucket.salesPaisa)}',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(SpTokens.radiusControl),
        child: InkWell(
          key: barKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          splashColor: SpColors.surfaceSelected,
          highlightColor: SpColors.surfaceSelected,
          child: AnimatedContainer(
            duration: SpMotion.duration(
              context,
              const Duration(milliseconds: 260),
            ),
            curve: SpMotion.standardOut,
            padding: const EdgeInsets.symmetric(
              horizontal: SpTokens.space4,
              vertical: SpTokens.space4,
            ),
            decoration: BoxDecoration(
              color:
                  showTopAmount ? SpColors.surfaceKpiCyan : Colors.transparent,
              borderRadius: BorderRadius.circular(SpTokens.radiusControl),
              border: showTopAmount
                  ? Border.all(color: SpColors.cyan, width: 1.25)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (showTopAmount)
                  Padding(
                    padding: const EdgeInsets.only(bottom: SpTokens.space4),
                    child: Text(
                      SpFormatters.formatCompactLakhs(bucket.salesPaisa),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          SpTypography.tabular(SpTypography.labelSm).copyWith(
                        color: SpColors.navy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final targetRatio = maxSales == 0
                            ? 0.14
                            : (bucket.salesPaisa / maxSales).clamp(0.14, 1.0);
                        final barHeight = math.min(
                          constraints.maxHeight,
                          math.max(
                            6.0,
                            constraints.maxHeight * targetRatio * progress,
                          ),
                        );
                        return AnimatedContainer(
                          duration: SpMotion.duration(
                            context,
                            const Duration(milliseconds: 260),
                          ),
                          curve: SpMotion.standardOut,
                          width: double.infinity,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: isActive ? SpColors.cyan : SpColors.navy,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(SpTokens.radiusControl),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: SpTokens.space8),
                Text(
                  bucket.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: isActive
                      ? SpTypography.bodyStrong.copyWith(color: SpColors.navy)
                      : SpTypography.labelSm,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReportDataTable extends StatelessWidget {
  const _ReportDataTable({required this.buckets});

  final List<ReportChartBucket> buckets;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            const Expanded(
              flex: 2,
              child: Text('Period', style: SpTypography.labelSm),
            ),
            const Expanded(
              flex: 2,
              child: Text(
                'Sales',
                textAlign: TextAlign.end,
                style: SpTypography.labelSm,
              ),
            ),
            const Expanded(
              flex: 2,
              child: Text(
                'Net Profit',
                textAlign: TextAlign.end,
                style: SpTypography.labelSm,
              ),
            ),
          ],
        ),
        const Divider(height: SpTokens.space12),
        for (final b in buckets)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: SpTokens.space4),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(b.periodLabel, style: SpTypography.bodyMd),
                ),
                Expanded(
                  flex: 2,
                  child: SpAmountText(
                    SpFormatters.formatPkr(b.salesPaisa),
                    style: SpTypography.bodyStrong,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: SpAmountText(
                    SpFormatters.formatPkr(b.netProfitPaisa),
                    style: SpTypography.bodyMd,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MetricLine extends StatelessWidget {
  const _MetricLine({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: SpTypography.bodyMd.copyWith(color: SpColors.textSecondary),
          ),
        ),
        const SizedBox(width: SpTokens.space8),
        SpAmountText(
          value,
          style: emphasized ? SpTypography.bodyStrong : SpTypography.bodyMd,
        ),
      ],
    );
  }
}

class _SelectableReportRow extends StatelessWidget {
  const _SelectableReportRow({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String amount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SpListRow(
      title: title,
      subtitle: subtitle,
      leading: selected
          ? Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: SpColors.cyan,
                shape: BoxShape.circle,
              ),
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SpAmountText(amount, style: SpTypography.bodyStrong),
          const SizedBox(width: SpTokens.space4),
          const Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: SpColors.textSecondary,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

class _SelectedDetailCard extends StatelessWidget {
  const _SelectedDetailCard({
    required this.section,
    required this.summary,
  });

  final ReportSectionKind section;
  final ReportPeriodSummary summary;

  @override
  Widget build(BuildContext context) {
    final heading = switch (section) {
      ReportSectionKind.outstandingEmis => 'Outstanding EMIs Summary',
      ReportSectionKind.stockValuation => 'Stock Valuation Summary',
      ReportSectionKind.taxSummary => 'Tax Summary (Separate Liability)',
      ReportSectionKind.salesAndProfit => 'Sales & Profit',
    };
    final rows = ReportsCalculator.summaryRowsFor(summary, section);

    return Container(
      padding: const EdgeInsets.all(SpTokens.space16),
      decoration: BoxDecoration(
        color: SpColors.surfaceKpiCyan,
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
        border: Border.all(color: SpColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(heading, style: SpTypography.bodyStrong),
          const SizedBox(height: SpTokens.space8),
          for (final row in rows) ...[
            _MetricLine(label: row.$1, value: row.$2, emphasized: true),
            const SizedBox(height: SpTokens.space4),
          ],
        ],
      ),
    );
  }
}
// Authored by: Moazzam Samoo
