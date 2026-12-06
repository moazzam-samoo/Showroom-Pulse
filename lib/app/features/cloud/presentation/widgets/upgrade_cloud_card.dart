import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/constants/app_radius.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';
import 'package:tahir_showroom/app/core/utils/price_formatter.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';

import '../../domain/cloud_offer.dart';
import '../controllers/upgrade_cloud_controller.dart';
import 'sync_indicator.dart';

/// Screen 1 (plan §4.6, W1): what Cloud gives, the plans and prices from
/// the cloud, and Go Online. The offline app keeps working without it.
class UpgradeCloudCard extends StatelessWidget {
  const UpgradeCloudCard({super.key});

  static const benefits = [
    (Icons.phone_android, 'See your showroom on your phone: stock, sales and installments'),
    (Icons.cloud_done_outlined, 'A safe online copy of your data, kept up to date by itself'),
    (Icons.store_mall_directory_outlined, 'Branches and staff logins (coming next)'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = Get.find<UpgradeCloudController>();
    final scheme = Theme.of(context).colorScheme;
    return Obx(() {
      if (c.stage.value == CloudStage.connected) return const _Connected();
      if (c.stage.value == CloudStage.inProgress) return _InProgress(c);
      final offer = c.offer.value;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
          color: scheme.primary.withValues(alpha: 0.04),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.cloud_outlined, color: scheme.primary, size: 28),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text('Upgrade to Cloud', style: AppTypography.h2())),
            ]),
            const SizedBox(height: AppSpacing.base),
            for (final (icon, text) in benefits)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icon, size: 20, color: scheme.primary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(text, style: AppTypography.body())),
                ]),
              ),
            const SizedBox(height: AppSpacing.sm),
            Text('The offline app keeps working without Cloud. Your data stays on this PC.',
                style: AppTypography.caption(color: scheme.onSurface.withValues(alpha: 0.7))),
            const SizedBox(height: AppSpacing.lg),
            if (c.loading.value && offer == null)
              const LinearProgressIndicator()
            else if (c.offline.value)
              _Offline(onRetry: c.load)
            else if (offer != null) ...[
              Text('Start with ${offer.trialDays} days free. Then choose a plan:', style: AppTypography.bodyBold()),
              const SizedBox(height: AppSpacing.md),
              if (offer.plans.isEmpty)
                Text('Prices will be shown here soon.', style: AppTypography.body())
              else
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  children: [for (final p in offer.plans) _PlanTile(offer, p, lifetime: c.lifetime)],
                ),
              if (c.lifetime && offer.plans.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text('Lifetime license: ${offer.lifetimeDiscountPercent}% off every plan.',
                    style: AppTypography.caption(color: Colors.green.shade700)),
              ],
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              key: const Key('cloud.goOnline'),
              text: c.stage.value == CloudStage.inProgress ? 'Continue Go Online' : 'Go Online',
              icon: Icons.cloud_upload_outlined,
              onPressed: c.onGoOnline,
            ),
          ],
        ),
      );
    });
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile(this.offer, this.plan, {required this.lifetime});
  final CloudOffer offer;
  final OfferPlan plan;
  final bool lifetime;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final price = offer.priceFor(plan, lifetime: lifetime);
    final discounted = price != plan.pricePkr;
    return Container(
      width: 160,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(plan.name, style: AppTypography.bodyBold(), maxLines: 2, overflow: TextOverflow.ellipsis),
          Text(CloudOffer.lengthLabel(plan.days),
              style: AppTypography.caption(color: scheme.onSurface.withValues(alpha: 0.7))),
          const SizedBox(height: AppSpacing.sm),
          if (discounted)
            Text(PriceFormatter.formatPKR(plan.pricePkr.toDouble()),
                style: AppTypography.caption(color: scheme.onSurface.withValues(alpha: 0.6))
                    .copyWith(decoration: TextDecoration.lineThrough)),
          Text(PriceFormatter.formatPKR(price.toDouble()), style: AppTypography.h3(color: scheme.primary)),
        ],
      ),
    );
  }
}

class _Offline extends StatelessWidget {
  const _Offline({required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Row(children: [
        const Icon(Icons.wifi_off, size: 20),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text('Connect to the internet to see plans.', style: AppTypography.body())),
        AppButton(
          key: const Key('cloud.retryPlans'),
          text: 'Retry',
          variant: AppButtonVariant.text,
          onPressed: onRetry,
        ),
      ]);
}

/// Online already: the plan and payments come with screen 5 (Cloud & Subscription).
class _Connected extends StatelessWidget {
  const _Connected();

  @override
  Widget build(BuildContext context) {
    final c = Get.find<UpgradeCloudController>();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: Colors.green.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.cloud_done, color: Colors.green, size: 28),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text('Your showroom is online', style: AppTypography.h2())),
          ]),
          const SizedBox(height: AppSpacing.sm),
          Text('Changes on this PC are sent online by themselves.', style: AppTypography.body()),
          const SizedBox(height: AppSpacing.base),
          const SyncIndicator(expanded: true),
          const SizedBox(height: AppSpacing.base),
          AppButton(
            key: const Key('cloud.openWizard'),
            text: 'Open Go Online',
            variant: AppButtonVariant.secondary,
            onPressed: c.onGoOnline,
          ),
        ],
      ),
    );
  }
}
/// Go Online was started on this PC and not finished: where it stopped
/// and Continue (the plans were already chosen in the wizard).
class _InProgress extends StatelessWidget {
  const _InProgress(this.c);
  final UpgradeCloudController c;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
        color: scheme.primary.withValues(alpha: 0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.cloud_sync_outlined, color: scheme.primary, size: 28),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text('Go Online in progress', style: AppTypography.h2())),
          ]),
          const SizedBox(height: AppSpacing.sm),
          Text(UpgradeCloudController.nextText(c.lastStep.value), style: AppTypography.body()),
          const SizedBox(height: AppSpacing.sm),
          Text('The offline app keeps working meanwhile. Your data stays on this PC.',
              style: AppTypography.caption(color: scheme.onSurface.withValues(alpha: 0.7))),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            key: const Key('cloud.goOnline'),
            text: 'Continue Go Online',
            icon: Icons.arrow_forward,
            onPressed: c.onGoOnline,
          ),
        ],
      ),
    );
  }
}
// Authored by: Moazzam Samoo
