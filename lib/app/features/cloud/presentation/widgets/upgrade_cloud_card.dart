import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/constants/app_radius.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';
import 'package:intl/intl.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';

import '../../domain/cloud_offer.dart';
import '../controllers/upgrade_cloud_controller.dart';
import 'cloud_plan_picker.dart';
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
      final kept = c.remembered.value;
      if (kept != null) return _PausedPlan(kept, onTurnOn: c.onGoOnline);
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
              _PlanPicker(c, offer),
              if (offer.plans.isEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text('Prices will be shown here soon.', style: AppTypography.body()),
              ],
              if (c.lifetime && offer.plans.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text('Lifetime license: ${offer.lifetimeDiscountPercent}% off every plan.',
                    style: AppTypography.caption(color: Colors.green.shade700)),
              ],
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              key: const Key('cloud.goOnline'),
              text: c.chosenPlan == null
                      ? 'Start free trial'
                      : 'Continue with ${c.chosenPlan!.name} · ${c.shownPeriod.label}',
              icon: Icons.cloud_upload_outlined,
              onPressed: c.onGoOnline,
            ),
          ],
        ),
      );
    });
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
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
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
          if (c.canChoosePlan && c.offer.value != null && c.offer.value!.plans.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            _PlanPicker(c, c.offer.value!),
          ],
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

/// Cloud was turned off on this PC with a paid plan still running: the
/// plan is remembered, and signing in again turns Cloud back on.
/// Cloud was turned off on a paid plan: the plan is still paid, so it is
/// shown (not sold again) and one sign-in turns Cloud back on.
class _PausedPlan extends StatelessWidget {
  const _PausedPlan(this.r, {required this.onTurnOn});
  final RememberedPlan r;
  final VoidCallback? onTurnOn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.7);
    final today = DateTime.now();
    final daysLeft = r.paidUntil.difference(DateTime(today.year, today.month, today.day)).inDays;
    final features = [
      if (r.phones != null) '${r.phones} owner ${r.phones == 1 ? 'phone' : 'phones'}',
      if (r.branches != null) '${r.branches} ${r.branches == 1 ? 'branch' : 'branches'} · coming soon',
      if (r.staff != null) '${r.staff} staff logins · coming soon',
      if (r.phones != null) r.prioritySupport ? 'Priority support' : 'Normal support',
    ];
    return Container(
      key: const Key('cloud.pausedPlan'),
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
        color: scheme.primary.withValues(alpha: 0.04),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(shape: BoxShape.circle, color: scheme.primary.withValues(alpha: 0.12)),
            child: Icon(Icons.cloud_off_outlined, color: scheme.primary, size: 28),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Cloud is off', style: AppTypography.h2()),
              Text('Your plan is still paid. Your data stays on this PC and keeps working offline.',
                  style: AppTypography.body(color: muted)),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpacing.lg),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 560),
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: scheme.primary.withValues(alpha: 0.5), width: 1.5),
            color: scheme.primary.withValues(alpha: 0.06),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.workspace_premium_outlined, size: 16, color: scheme.primary),
                  const SizedBox(width: 4),
                  Text(r.name.toUpperCase(),
                      style: AppTypography.caption(color: scheme.primary).copyWith(letterSpacing: 0.8)),
                ]),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(child: Text(r.plan, style: AppTypography.h3())),
            ]),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Paid until ${DateFormat('d MMM yyyy').format(r.paidUntil)}'
              '${daysLeft >= 0 ? ' · $daysLeft ${daysLeft == 1 ? 'day' : 'days'} left' : ''}',
              style: AppTypography.bodyBold(),
            ),
            if (features.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              for (final f in features)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    Icon(Icons.check, size: 18, color: scheme.primary),
                    const SizedBox(width: AppSpacing.sm),
                    Text(f, style: AppTypography.body()),
                  ]),
                ),
            ],
          ]),
        ),
        const SizedBox(height: AppSpacing.base),
        Text(
          'Sign in to turn Cloud on again: your plan and your online copy carry on, nothing is set up again.',
          style: AppTypography.caption(color: muted),
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          key: const Key('cloud.goOnline'),
          text: 'Sign in to turn Cloud on',
          icon: Icons.login,
          onPressed: onTurnOn,
        ),
      ]),
    );
  }
}

/// The free trial and the categories for the chosen period, as selectable
/// cards; the choice is kept for Go Online.
class _PlanPicker extends StatelessWidget {
  const _PlanPicker(this.c, this.offer);
  final UpgradeCloudController c;
  final CloudOffer offer;

  @override
  Widget build(BuildContext context) => Obx(() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Choose your plan: try it free for ${offer.trialDays} days, or start a paid plan.',
              style: AppTypography.bodyBold()),
          const SizedBox(height: AppSpacing.md),
          CloudPlanPicker(
            offer: offer,
            period: c.period.value,
            onPeriod: c.choosePeriod,
            selected: c.choice.value,
            onSelect: c.choose,
            lifetime: c.lifetime,
            keyPrefix: 'cloud',
            trialDays: offer.trialDays,
          ),
        ],
      ));
}
// Authored by: Moazzam Samoo
