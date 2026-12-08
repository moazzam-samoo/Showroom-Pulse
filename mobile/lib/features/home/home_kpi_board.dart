import 'package:flutter/material.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/utils/sp_motion.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_bottom_sheet.dart';
import '../../data/app_clock.dart';
import '../../data/fixtures/fixture_ledger_builder.dart';
import '../../data/models/home_kpi.dart';
import '../../state/mock_app_controller.dart';
import 'home_kpi_details.dart';

class HomeKpiBoard extends StatelessWidget {
  const HomeKpiBoard(
      {super.key, required this.controller, required this.dataset});

  final MockAppController controller;
  final WorkspaceDataset dataset;

  static const _gap = SpTokens.space12;

  @override
  Widget build(BuildContext context) {
    final order = controller.homeKpis;
    return LayoutBuilder(
      builder: (context, constraints) {
        final fullWidth = constraints.maxWidth;
        final halfWidth = (fullWidth - _gap) / 2;
        Widget card(int index, double width) => _slot(
              context,
              kpi: order[index],
              index: index,
              width: width,
            );

        return AnimatedSize(
          alignment: Alignment.topCenter,
          duration: SpMotion.duration(context, SpMotion.push),
          curve: SpMotion.standardOut,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              card(0, fullWidth),
              const SizedBox(height: _gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: card(1, halfWidth)),
                    const SizedBox(width: _gap),
                    Expanded(child: card(2, halfWidth)),
                  ],
                ),
              ),
              const SizedBox(height: _gap),
              card(3, fullWidth),
            ],
          ),
        );
      },
    );
  }

  Widget _slot(
    BuildContext context, {
    required HomeKpi kpi,
    required int index,
    required double width,
  }) {
    final (value, caption, onTap) = _value(context, kpi);

    Widget content({VoidCallback? action}) => _KpiCard(
          key: ValueKey(kpi),
          kpi: kpi,
          icon: _icon(kpi),
          value: value,
          caption: caption,
          dataset: dataset,
          featured: index == 0,
          tinted: index == 1,
          onTap: action,
        );

    return DragTarget<HomeKpi>(
      onWillAcceptWithDetails: (details) => details.data != kpi,
      onAcceptWithDetails: (details) => _swap(details.data, kpi),
      builder: (context, candidates, _) => LongPressDraggable<HomeKpi>(
        data: kpi,
        maxSimultaneousDrags: 1,
        feedback: Material(
          color: SpColors.white,
          elevation: 8,
          borderRadius: BorderRadius.circular(SpTokens.radiusCard),
          child: SizedBox(width: width, child: content()),
        ),
        childWhenDragging: Opacity(opacity: 0.35, child: content()),
        child: AnimatedContainer(
          duration: SpMotion.duration(context, SpMotion.update),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SpTokens.radiusCard),
            border: Border.all(
              color: candidates.isEmpty ? Colors.transparent : SpColors.navy,
              width: 2,
            ),
          ),
          child: AnimatedSwitcher(
            duration: SpMotion.duration(context, SpMotion.push),
            switchInCurve: SpMotion.standardOut,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 0.08), end: Offset.zero)
                    .animate(animation),
                child: child,
              ),
            ),
            layoutBuilder: (current, previous) => Stack(
              alignment: AlignmentDirectional.topStart,
              fit: StackFit.passthrough,
              children: [
                for (final old in previous)
                  IgnorePointer(child: ExcludeSemantics(child: old)),
                if (current != null) current,
              ],
            ),
            child: content(action: onTap),
          ),
        ),
      ),
    );
  }

  void _swap(HomeKpi from, HomeKpi to) {
    final order = controller.homeKpis.toList();
    final origin = order.indexOf(from);
    final target = order.indexOf(to);
    if (origin == -1 || target == -1 || origin == target) return;
    order[origin] = to;
    order[target] = from;
    controller.setHomeKpis(order);
  }

  static Future<void> customize(
      BuildContext context, MockAppController controller) async {
    final current = await _pickCard(
      context,
      title: 'Customize cards',
      hint:
          'Touch and hold a card on Home to move it. Choose a card below to replace it.',
      cards: controller.homeKpis,
      replacing: true,
    );
    if (current == null || !context.mounted) return;

    final selected = await _pickCard(
      context,
      title: 'Replace ${current.label}',
      hint: 'Pick a card for this spot.',
      cards: HomeKpi.values.where((kpi) => !controller.homeKpis.contains(kpi)),
      replacing: false,
    );
    if (selected == null || !context.mounted) return;

    final order = controller.homeKpis.toList();
    final index = order.indexOf(current);
    if (index != -1 && !order.contains(selected)) {
      order[index] = selected;
      await controller.setHomeKpis(order);
    }
  }

  static Future<HomeKpi?> _pickCard(
    BuildContext context, {
    required String title,
    required String hint,
    required Iterable<HomeKpi> cards,
    required bool replacing,
  }) =>
      SpBottomSheet.show<HomeKpi>(
        context,
        builder: (sheet) => ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(SpTokens.space16),
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: SpTypography.headlineMd)),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(sheet),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(hint, style: SpTypography.bodyMd),
              const SizedBox(height: _gap),
              for (final card in cards)
                ListTile(
                  leading: Icon(_icon(card), color: SpColors.navy),
                  title: Text(card.label),
                  onTap: () => Navigator.pop(sheet, card),
                  trailing: replacing
                      ? IconButton(
                          tooltip: 'Replace ${card.label}',
                          onPressed: () => Navigator.pop(sheet, card),
                          icon: const Icon(Icons.swap_horiz_rounded),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                ),
            ],
          ),
        ),
      );

  (String, String, VoidCallback) _value(BuildContext context, HomeKpi kpi) {
    final ds = dataset;
    final month = ds.clock.today();
    return switch (kpi) {
      HomeKpi.monthlySales => (
          SpFormatters.formatPkr(ds.thisMonthSalesPaisa),
          '${ds.thisMonthSales.length} ${ds.thisMonthSales.length == 1 ? 'bike' : 'bikes'} in ${SpFormatters.formatMonthYear(month)}',
          () => controller.setTabIndex(1),
        ),
      HomeKpi.availableCash => (
          SpFormatters.formatPkr(ds.availableCashPaisa),
          '${SpFormatters.formatCompactLakhs(ds.totalInvestedPaisa)} capital · ${SpFormatters.formatCompactLakhs(ds.capitalAllocatedPaisa)} allocated',
          () => SpWorkspaceNavigator.openInvestment(context),
        ),
      HomeKpi.unitsInStock => (
          '${ds.availableBikes.length} units',
          '${SpFormatters.formatPkr(ds.availableStockCostPaisa)} cost',
          () => SpWorkspaceNavigator.openStock(context),
        ),
      HomeKpi.dueEmis => (
          '${ds.dueTodayAndOverdueCount} due',
          SpFormatters.formatPkr(ds.dueTodayAndOverduePaisa),
          () => SpWorkspaceNavigator.openInstallments(context),
        ),
      HomeKpi.installmentValue => (
          SpFormatters.formatPkr(ds.totalVerifiedRemainingPaisa),
          '${ds.activeContracts.length} active ${ds.activeContracts.length == 1 ? 'contract' : 'contracts'}',
          () => SpWorkspaceNavigator.openInstallments(context),
        ),
      HomeKpi.totalProfit ||
      HomeKpi.totalExpenses ||
      HomeKpi.maintenanceSpend =>
        _financialValue(context, kpi),
    };
  }

  (String, String, VoidCallback) _financialValue(
      BuildContext context, HomeKpi kpi) {
    final details = HomeKpiDetails(kpi, dataset);
    return (details.totalLabel, 'All time', () => details.show(context));
  }

  static IconData _icon(HomeKpi kpi) => switch (kpi) {
        HomeKpi.monthlySales => Icons.trending_up_rounded,
        HomeKpi.availableCash => Icons.account_balance_wallet_outlined,
        HomeKpi.unitsInStock => Icons.two_wheeler_outlined,
        HomeKpi.dueEmis => Icons.event_busy_outlined,
        HomeKpi.installmentValue => Icons.receipt_long_outlined,
        HomeKpi.totalProfit => Icons.bar_chart_rounded,
        HomeKpi.totalExpenses => Icons.payments_outlined,
        HomeKpi.maintenanceSpend => Icons.build_outlined,
      };
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    super.key,
    required this.kpi,
    required this.icon,
    required this.value,
    required this.caption,
    required this.dataset,
    required this.featured,
    required this.tinted,
    this.onTap,
  });

  final HomeKpi kpi;
  final IconData icon;
  final String value;
  final String caption;
  final WorkspaceDataset dataset;
  final bool featured;
  final bool tinted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final titleColor = featured
        ? SpColors.white.withValues(alpha: 0.96)
        : SpColors.textSecondary;
    final captionStyle =
        SpTypography.tabular(SpTypography.labelSm).copyWith(color: titleColor);
    final radius = BorderRadius.circular(SpTokens.radiusCard);

    return Material(
      color: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      borderRadius: radius,
      child: Ink(
        decoration: BoxDecoration(
          color: featured
              ? null
              : tinted
                  ? SpColors.surfaceKpiCyan
                  : SpColors.surfaceCard,
          gradient: featured
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF46607E), Color(0xFF4D7094)],
                )
              : null,
          borderRadius: radius,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: EdgeInsets.all(featured ? 20 : SpTokens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        kpi.label,
                        style: (featured
                                ? SpTypography.bodyMd
                                : SpTypography.labelSm)
                            .copyWith(color: titleColor),
                      ),
                    ),
                    Icon(icon,
                        size: featured ? 22 : 18,
                        color: featured ? SpColors.cyan : SpColors.navy),
                  ],
                ),
                const SizedBox(height: SpTokens.space8),
                SpAmountText(
                  value,
                  style: (featured
                          ? SpTypography.displayLg
                          : SpTypography.headlineMd)
                      .copyWith(
                          color:
                              featured ? SpColors.white : SpColors.textPrimary),
                  textAlign: TextAlign.start,
                  maxLines: 2,
                ),
                const SizedBox(height: SpTokens.space4),
                Text(caption,
                    style: captionStyle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                if (kpi == HomeKpi.monthlySales) ...[
                  const SizedBox(height: SpTokens.space8),
                  Divider(height: 1, color: titleColor.withValues(alpha: 0.22)),
                  const SizedBox(height: SpTokens.space8),
                  Wrap(
                    spacing: SpTokens.space8,
                    children: [
                      Text("Today's Sales", style: captionStyle),
                      Text(
                        SpFormatters.formatPkr(dataset.todaySalesPaisa),
                        style: SpTypography.bodyStrong.copyWith(
                            color: featured
                                ? SpColors.white
                                : SpColors.textPrimary),
                      ),
                    ],
                  ),
                  Text(
                    '${dataset.todaySalesCount} ${dataset.todaySalesCount == 1 ? 'bike' : 'bikes'} today',
                    style: captionStyle,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
