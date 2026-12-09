import 'package:flutter/material.dart';

import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_bike_placeholder.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../state/app_state_scope.dart';
import 'stock_sync_state.dart';

class BikeDetailScreen extends StatelessWidget {
  const BikeDetailScreen({super.key, required this.bikeUid});

  final String bikeUid;

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    if (!controller.showsCachedData || controller.isOnlineCopyDeleted) {
      return Scaffold(
        appBar: const SpAppBar(title: 'Bike Detail', showBack: true),
        body: StockBlockedView(controller: controller),
      );
    }

    final ds = controller.currentWorkspace.dataset;
    final bike = ds.bikeByUid(bikeUid);

    if (bike == null) {
      return Scaffold(
        appBar: const SpAppBar(title: 'Bike Detail', showBack: true),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(SpTokens.space16),
            child: SpStateView.empty(
              icon: Icons.two_wheeler_outlined,
              title: 'Bike not found',
              message: 'We could not find this bike in ${ds.branchName}.',
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: SpAppBar(
        title: '${bike.displayName} · ${bike.modelYear}',
        subtitle: '${ds.branchName} · ${bike.statusLabel}',
        showBack: true,
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: SpTokens.space8),
              child: SpStatusBadge(label: bike.conditionLabel),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: controller.pullToRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(SpTokens.space16),
          children: [
            StockCacheBanner(controller: controller),
            const SpBikePlaceholder(isHero: true),
            const SizedBox(height: SpTokens.space16),
            Container(
              padding: const EdgeInsets.all(SpTokens.space16),
              decoration: BoxDecoration(
                color: SpColors.surfaceCard,
                borderRadius: BorderRadius.circular(SpTokens.radiusCard),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Asking Price',
                    style: SpTypography.labelSm.copyWith(
                      color: SpColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: SpTokens.space4),
                  SpAmountText(
                    SpFormatters.formatPkr(bike.cashSalePricePaisa),
                    style: SpTypography.displayLg,
                    textAlign: TextAlign.start,
                  ),
                  const SizedBox(height: SpTokens.space12),
                  const Divider(height: 1),
                  const SizedBox(height: SpTokens.space12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Purchase cost (owner)',
                          style: SpTypography.bodyMd.copyWith(
                            color: SpColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: SpTokens.space8),
                      SpAmountText(
                        SpFormatters.formatPkr(bike.purchasePricePaisa),
                        style: SpTypography.bodyStrong,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: SpTokens.space24),
            const Text('Identifiers & Papers', style: SpTypography.headlineMd),
            const SizedBox(height: SpTokens.space12),
            const Divider(height: 1),
            _DetailRow(label: 'Maker & Variant', value: bike.displayName),
            const Divider(height: 1),
            _DetailRow(
              label: 'Year & Color',
              value: '${bike.modelYear} · ${bike.color}',
            ),
            const Divider(height: 1),
            _DetailRow(label: 'Engine number', value: bike.engineNumber),
            const Divider(height: 1),
            _DetailRow(label: 'Chassis number', value: bike.chassisNumber),
            const Divider(height: 1),
            _DetailRow(
              label: 'Registration / Papers',
              value: bike.registrationNumber == null
                  ? bike.papersSummary
                  : '${bike.registrationNumber} · ${bike.papersSummary}',
            ),
            const Divider(height: 1),
            const SizedBox(height: SpTokens.space16),
            Text(
              'To move or sell bikes, use your showroom computer.',
              style:
                  SpTypography.labelSm.copyWith(color: SpColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: SpTokens.space12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: SpTypography.bodyMd.copyWith(color: SpColors.textSecondary),
          ),
          const SizedBox(width: SpTokens.space12),
          Expanded(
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
// Authored by: Moazzam Samoo
