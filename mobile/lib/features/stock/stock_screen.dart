import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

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
import '../../core/widgets/sp_filter_pills.dart';
import '../../core/widgets/sp_search_field.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/models/bike_record.dart';
import '../../data/models/pdf_document_spec.dart';
import '../../data/models/subscription_info.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class StockScreen extends StatefulWidget {
  const StockScreen({super.key});

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  late final TextEditingController _searchController;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final query = AppStateScope.read(context).currentWorkspace.stockQuery;
      _searchController = TextEditingController(text: query);
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<BikeRecord> _applyFilters({
    required List<BikeRecord> bikes,
    required String query,
    required StockStatusFilter statusFilter,
    required StockConditionFilter conditionFilter,
  }) {
    final q = query.trim().toLowerCase();
    return bikes.where((b) {
      if (statusFilter == StockStatusFilter.available &&
          b.status != BikeStatus.available) {
        return false;
      }
      if (statusFilter == StockStatusFilter.installment &&
          b.status != BikeStatus.installment) {
        return false;
      }
      if (statusFilter == StockStatusFilter.sold && b.status != BikeStatus.sold) {
        return false;
      }
      if (conditionFilter == StockConditionFilter.newBike &&
          b.condition != BikeCondition.newBike) {
        return false;
      }
      if (conditionFilter == StockConditionFilter.usedBike &&
          b.condition != BikeCondition.usedBike) {
        return false;
      }
      if (q.isEmpty) return true;
      return b.maker.toLowerCase().contains(q) ||
          b.variant.toLowerCase().contains(q) ||
          b.displayName.toLowerCase().contains(q) ||
          b.engineNumber.toLowerCase().contains(q) ||
          b.chassisNumber.toLowerCase().contains(q);
    }).toList();
  }

  PdfDocumentSpec _buildStockPdf(
    MockAppController controller,
    List<BikeRecord> filtered,
  ) {
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    final totalAskingPaisa = filtered.fold<int>(
      0,
      (sum, b) => sum + b.cashSalePricePaisa,
    );
    final totalCostPaisa = filtered.fold<int>(
      0,
      (sum, b) => sum + b.purchasePricePaisa,
    );

    final statusPart = switch (ws.stockStatusFilter) {
      StockStatusFilter.all => 'All Statuses',
      StockStatusFilter.available => 'Available',
      StockStatusFilter.installment => 'Installment',
      StockStatusFilter.sold => 'Sold',
    };
    final condPart = switch (ws.stockConditionFilter) {
      StockConditionFilter.all => 'New & Used',
      StockConditionFilter.newBike => 'New only',
      StockConditionFilter.usedBike => 'Used only',
    };

    return PdfDocumentSpec(
      kind: PdfDocumentKind.stock,
      title: 'Stock Inventory List',
      showroomName: ds.showroomName,
      branchName: ds.branchName,
      periodLabel: '$statusPart · $condPart',
      asOfLabel: 'As of ${SpFormatters.formatShortDateTime(ws.lastUpdated)}',
      pageCount: (filtered.length / 8).ceil().clamp(1, 5),
      suggestedFileName: 'ShowroomPulse_${ds.branchName}_Stock.pdf',
      summaryRows: [
        PdfLineItem(label: 'Bikes shown', value: '${filtered.length}'),
        PdfLineItem(
          label: 'Total asking price',
          value: SpFormatters.formatPkr(totalAskingPaisa),
        ),
        PdfLineItem(
          label: 'Total purchase cost',
          value: SpFormatters.formatPkr(totalCostPaisa),
        ),
      ],
      sections: [
        PdfSection(
          heading: 'Filtered Bikes',
          items: [
            for (final b in filtered)
              PdfLineItem(
                label: '${b.displayName} · ${b.modelYear} (${b.statusLabel})',
                value: SpFormatters.formatPkr(b.cashSalePricePaisa),
                sublabel:
                    '${b.conditionLabel} · ${b.engineNumber} · ${b.chassisNumber}',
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

    final filtered = isBlocked
        ? const <BikeRecord>[]
        : _applyFilters(
            bikes: ds.bikes,
            query: ws.stockQuery,
            statusFilter: ws.stockStatusFilter,
            conditionFilter: ws.stockConditionFilter,
          );

    final availCount =
        ds.bikes.where((b) => b.status == BikeStatus.available).length;
    final instCount =
        ds.bikes.where((b) => b.status == BikeStatus.installment).length;
    final soldCount = ds.bikes.where((b) => b.status == BikeStatus.sold).length;

    return Scaffold(
      appBar: SpAppBar(
        title: 'Stock',
        subtitle: isBlocked
            ? ds.branchName
            : '${ds.branchName} · ${filtered.length} ${filtered.length == 1 ? 'bike' : 'bikes'}',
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
                              'Offline cached stock as of ${SpFormatters.formatShortDateTime(ws.lastUpdated)}.',
                          icon: Icons.cloud_off_rounded,
                          tone: SpBannerTone.warning,
                        ),
                        const SizedBox(height: SpTokens.space12),
                      ],
                      SpSearchField(
                        controller: _searchController,
                        hintText: 'Maker, variant, engine or chassis',
                        onChanged: controller.setStockSearchQuery,
                      ),
                      const SizedBox(height: SpTokens.space8),
                      SpFilterPills<StockStatusFilter>(
                        options: StockStatusFilter.values,
                        selected: ws.stockStatusFilter,
                        labelBuilder: (f) => switch (f) {
                          StockStatusFilter.all => 'All (${ds.bikes.length})',
                          StockStatusFilter.available =>
                            'Available ($availCount)',
                          StockStatusFilter.installment =>
                            'Installment ($instCount)',
                          StockStatusFilter.sold => 'Sold ($soldCount)',
                        },
                        onSelected: controller.setStockStatusFilter,
                      ),
                      const SizedBox(height: SpTokens.space8),
                      _ConditionSegmentBar(
                        selected: ws.stockConditionFilter,
                        onSelected: controller.setStockConditionFilter,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(SpTokens.space16),
                            child: SpStateView.empty(
                              icon: Icons.two_wheeler_outlined,
                              title: 'No matching bikes',
                              message:
                                  'Try clearing search text or switching status and condition filters.',
                              actionLabel: 'Reset Filters',
                              onAction: () {
                                _searchController.clear();
                                controller.clearStockFilters();
                              },
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                            horizontal: SpTokens.space16,
                          ),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final bike = filtered[index];
                            return _BikeListTile(
                              bike: bike,
                              branchName: ds.branchName,
                              onTap: () => SpWorkspaceNavigator.openBikeDetail(
                                context,
                                bikeUid: bike.uid,
                              ),
                            );
                          },
                        ),
                ),
                if (filtered.isNotEmpty)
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
                          spec: _buildStockPdf(controller, filtered),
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
          child: SpStateView.loading(message: 'Loading stock snapshot...'),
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
                'Stock is unavailable until you Go Online again on your Windows PC.',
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
              : 'Unable to load stock',
          message:
              'Connect to the internet at least once to load inventory onto this phone.',
          onRetry: controller.pullToRefresh,
        ),
      ),
    );
  }
}

class _ConditionSegmentBar extends StatelessWidget {
  const _ConditionSegmentBar({
    required this.selected,
    required this.onSelected,
  });

  final StockConditionFilter selected;
  final ValueChanged<StockConditionFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('stock_condition_segment'),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: SpColors.surfaceCard,
        borderRadius: BorderRadius.circular(SpTokens.radiusControl),
        border: Border.all(color: SpColors.borderSubtle),
      ),
      child: Row(
        children: [
          for (final option in StockConditionFilter.values)
            Expanded(
              child: _ConditionSegmentOption(
                label: switch (option) {
                  StockConditionFilter.all => 'All',
                  StockConditionFilter.newBike => 'New',
                  StockConditionFilter.usedBike => 'Used',
                },
                selected: option == selected,
                onTap: () => onSelected(option),
              ),
            ),
        ],
      ),
    );
  }
}

class _ConditionSegmentOption extends StatelessWidget {
  const _ConditionSegmentOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(
              vertical: 7,
              horizontal: SpTokens.space8,
            ),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? SpColors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(SpTokens.radiusControl),
              boxShadow: selected
                  ? const [
                      BoxShadow(
                        color: Color(0x140F172A),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SpTypography.labelSm.copyWith(
                color: selected ? SpColors.navy : SpColors.textSecondary,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BikeListTile extends StatelessWidget {
  const _BikeListTile({
    required this.bike,
    required this.branchName,
    required this.onTap,
  });

  final BikeRecord bike;
  final String branchName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SpColors.white,
      child: InkWell(
        onTap: onTap,
        splashColor: SpColors.surfaceSelected,
        highlightColor: SpColors.surfaceSelected,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: SpTokens.minTouchTarget + 16,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: SpTokens.space12),
            child: Row(
              children: [
                const SpBikePlaceholder(),
                const SizedBox(width: SpTokens.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${bike.displayName} · ${bike.modelYear}',
                        style: SpTypography.bodyStrong,
                      ),
                      const SizedBox(height: SpTokens.space4),
                      Text(
                        '${bike.conditionLabel} · $branchName · ${bike.engineNumber}',
                        style: SpTypography.tabular(SpTypography.labelSm),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: SpTokens.space8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SpAmountText(
                      SpFormatters.formatPkr(bike.cashSalePricePaisa),
                      style: SpTypography.bodyStrong,
                    ),
                    const SizedBox(height: SpTokens.space4),
                    SpStatusBadge(
                      label: bike.statusLabel,
                      emphasized: bike.status == BikeStatus.available,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
