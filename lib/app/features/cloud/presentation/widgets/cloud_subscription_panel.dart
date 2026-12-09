import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:tahir_showroom/app/core/constants/app_radius.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';
import 'package:tahir_showroom/app/core/utils/price_formatter.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';

import '../../domain/cloud_offer.dart';
import '../../domain/cloud_subscription.dart';
import '../../domain/phone_pairing.dart';
import '../controllers/cloud_subscription_controller.dart';
import 'cloud_banner.dart';
import 'sync_indicator.dart';

/// Screen 5, Cloud & Subscription (plan §4.6, W4): the plan, Pay / Renew,
/// the sync, phones, Export data and Turn off Cloud.
class CloudSubscriptionPanel extends StatelessWidget {
  const CloudSubscriptionPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<CloudSubscriptionController>();
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.7);
    Widget section(String title, List<Widget> children, {Widget? trailing}) => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(title, style: AppTypography.bodyBold(color: muted)),
              if (trailing != null) ...[const SizedBox(width: AppSpacing.sm), trailing],
            ]),
            const SizedBox(height: AppSpacing.sm),
            ...children,
          ]),
        );
    return Obx(() {
      final sub = c.status.subscription.value;
      final s = c.status.status;
      final checked = c.status.lastChecked.value;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.cloud_done, color: scheme.primary, size: 28),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text('Cloud & Subscription', style: AppTypography.h2())),
              IconButton(
                key: const Key('cloud.refresh'),
                tooltip: 'Check again',
                icon: const Icon(Icons.refresh),
                onPressed: c.status.refresh,
              ),
            ]),
            const SizedBox(height: AppSpacing.base),
            const CloudBanner(),
            if (c.status.offline.value)
              Text(
                  'You are offline: this is the plan as last checked'
                  '${checked == null ? '' : ' (${DateFormat('d MMM, h:mm a').format(checked)})'}.',
                  style: AppTypography.caption(color: muted)),
            if (c.status.signedOut.value)
              Container(
                key: const Key('cloud.signedOut'),
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: scheme.errorContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                      'This PC is signed out of its online account, so the plan below is the last one read. '
                      'Sign in again to pay, sync and pair phones. If this online showroom was removed, '
                      'Turn off Cloud and Go Online again.',
                      style: AppTypography.body()),
                  if (c.onSignIn != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    AppButton(
                        key: const Key('cloud.signIn'),
                        text: 'Sign in again',
                        icon: Icons.login,
                        onPressed: c.onSignIn),
                  ],
                ]),
              ),
            if (s == null)
              Text('The plan could not be read yet. Press Check again.', style: AppTypography.body())
            else ...[
              if (sub != null && sub.paidUntil != null && sub.planName.isNotEmpty)
                _YourPlan(sub: sub, status: s)
              else ...[
                Text(s.title, style: AppTypography.h3()),
                Text(s.untilText, style: AppTypography.body()),
              ],
              if (sub?.lifetime ?? false)
                Text('Lifetime license: you get the Lifetime discount on every plan.',
                    style: AppTypography.caption(color: Colors.green.shade700)),
              const SizedBox(height: AppSpacing.md),
              if (!c.status.signedOut.value)
                AppButton(
                  key: const Key('cloud.pay'),
                  text:
                      s.kind == CloudPlanKind.active || s.kind == CloudPlanKind.grace || s.kind == CloudPlanKind.expired
                          ? 'Renew'
                          : 'Pay / Renew',
                  icon: Icons.payments_outlined,
                  onPressed: s.canPay ? c.onPay : null,
                ),
              if (s.kind == CloudPlanKind.deleted && c.onGoOnlineAgain != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: AppButton(
                    key: const Key('cloud.goOnlineAgain'),
                    text: 'Go Online again',
                    icon: Icons.cloud_upload_outlined,
                    onPressed: c.onGoOnlineAgain,
                  ),
                ),
              if (c.onPay == null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child:
                      Text('Paying from the app comes in the next update.', style: AppTypography.caption(color: muted)),
                ),
              if (c.onTopPlan)
                section('Upgrade', [
                  Text("You're on the top plan: everything Cloud offers is included.",
                      key: const Key('cloud.topPlan'), style: AppTypography.body()),
                ])
              else if (c.upgrades.isNotEmpty && s.kind != CloudPlanKind.deleted && !c.status.signedOut.value)
                section('Upgrade', [
                  Text('The unused part of your plan is taken off the price. The new plan starts today.',
                      style: AppTypography.caption(color: muted)),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(key: const Key('cloud.upgrades'), spacing: AppSpacing.md, runSpacing: AppSpacing.md, children: [
                    for (final u in c.upgrades)
                      _UpgradeTile(
                        key: Key('cloud.upgrade.${u.plan.id}'),
                        plan: u.plan,
                        period: u.period,
                        quote: u.quote,
                        onTap: c.onUpgrade == null ? null : () => c.onUpgrade!(u.plan.id, u.period),
                      ),
                  ]),
                ]),
            ],
            section('Sync', const [SyncIndicator(expanded: true)]),
            section('Phones', trailing: c.limit.value == null ? null : _PhoneCount(c.phones.length, c.limit.value!), [
              if (c.phones.isEmpty)
                Text('No phones paired yet.', style: AppTypography.body())
              else
                for (final p in c.phones)
                  Row(key: Key('cloud.phone.${p.uid}'), children: [
                    const Icon(Icons.smartphone, size: 20),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.name, style: AppTypography.bodyBold()),
                        if (p.pairedAt != null)
                          Text('Paired ${DateFormat('d MMM yyyy').format(p.pairedAt!.toLocal())}',
                              style: AppTypography.caption(color: muted)),
                      ]),
                    ),
                    TextButton(
                      key: Key('cloud.revoke.${p.uid}'),
                      onPressed: c.busy.value ? null : () => _confirmRevoke(context, c, p),
                      child: const Text('Revoke'),
                    ),
                  ]),
              if (c.onPairPhone != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: AppButton(
                    key: const Key('cloud.pairPhone'),
                    text: 'Pair a phone',
                    icon: Icons.qr_code_2,
                    variant: AppButtonVariant.secondary,
                    onPressed: c.phonesFull ? null : c.onPairPhone,
                  ),
                ),
              if (c.phonesFull)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                      'Your plan includes ${c.limit.value} phone${c.limit.value == 1 ? '' : 's'}. '
                      'Revoke one to pair another, or choose a plan with more phones.',
                      style: AppTypography.caption(color: muted)),
                ),
            ]),
            section('Your data', [
              Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
                AppButton(
                  key: const Key('cloud.backup'),
                  text: 'Back up this PC',
                  icon: Icons.save_alt_outlined,
                  variant: AppButtonVariant.secondary,
                  isLoading: c.busy.value,
                  onPressed: c.busy.value ? null : c.export,
                ),
                AppButton(
                  key: const Key('cloud.turnOff'),
                  text: 'Turn off Cloud',
                  icon: Icons.cloud_off_outlined,
                  variant: AppButtonVariant.text,
                  onPressed: c.busy.value ? null : () => _confirmTurnOff(context, c),
                ),
              ]),
              if (c.message.value.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: SelectableText(c.message.value, style: AppTypography.body()),
                ),
              if (c.error.value.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(c.error.value, style: AppTypography.body(color: scheme.error)),
                ),
            ]),
          ],
        ),
      );
    });
  }

  static Future<void> _confirmRevoke(BuildContext context, CloudSubscriptionController c, PairedPhone p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Revoke ${p.name}?'),
        content: const Text('The phone stops seeing this showroom at once. You can pair it again later.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            key: const Key('cloud.revokeConfirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
    if (ok == true) await c.revoke(p.uid);
  }

  static Future<void> _confirmTurnOff(BuildContext context, CloudSubscriptionController c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Turn off Cloud on this PC?'),
        content: const Text(
          'This PC keeps all its data and keeps working offline.\n\n'
          'Changes on this PC are no longer sent online, and phones stop getting new data. '
          'Your plan is not cancelled: it stays paid until its date, and the online copy stays '
          'until your trial or plan ends.\n\n'
          'You can turn Cloud on again with Go Online.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            key: const Key('cloud.turnOffConfirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Turn off Cloud'),
          ),
        ],
      ),
    );
    if (ok == true) await c.confirmTurnOff();
  }
}

/// Your plan: the category badge, "Pro · Yearly", until when it is paid
/// and what it includes.
class _YourPlan extends StatelessWidget {
  const _YourPlan({required this.sub, required this.status});
  final CloudSubscription sub;
  final CloudPlanStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.7);
    String n(int v, String one, String many) => '$v ${v == 1 ? one : many}';
    final features = [
      if (sub.phones != null) n(sub.phones!, 'owner phone', 'owner phones'),
      if (sub.branches != null) '${n(sub.branches!, 'branch', 'branches')} · coming soon',
      if (sub.staff != null) '${n(sub.staff!, 'staff login', 'staff logins')} · coming soon',
      if (sub.period != null) sub.prioritySupport ? 'Priority support' : 'Normal support',
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
          key: const Key('cloud.planBadge'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.workspace_premium_outlined, size: 16, color: scheme.primary),
            const SizedBox(width: 4),
            Text(sub.planName.toUpperCase(), style: AppTypography.caption(color: scheme.primary)),
          ]),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(sub.planLabel, style: AppTypography.h3())),
      ]),
      const SizedBox(height: AppSpacing.xs),
      Text(
        status.kind == CloudPlanKind.active
            ? '${status.untilText} · ${status.daysLeft} day${status.daysLeft == 1 ? '' : 's'} left'
            : status.untilText,
        style: AppTypography.body(),
      ),
      if (features.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.sm),
        for (final f in features)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(children: [
              Icon(Icons.check, size: 16, color: scheme.primary),
              const SizedBox(width: 6),
              Text(f, style: AppTypography.body(color: muted)),
            ]),
          ),
      ],
    ]);
  }
}

/// A higher category on Your plan: its price for the period, what is due
/// today and the credit.
class _UpgradeTile extends StatelessWidget {
  const _UpgradeTile({super.key, required this.plan, required this.period, required this.quote, this.onTap});
  final OfferPlan plan;
  final BillingPeriod period;
  final PaymentQuote quote;
  final VoidCallback? onTap;

  static String _rs(int v) => PriceFormatter.formatPKR(v.toDouble());

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        width: 200,
        padding: const EdgeInsets.all(AppSpacing.base),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${plan.name} · ${period.label}', style: AppTypography.bodyBold()),
          Text(_rs(quote.pricePkr), style: AppTypography.caption()),
          const SizedBox(height: AppSpacing.xs),
          Text('${_rs(quote.duePkr)} today, ${_rs(quote.creditPkr)} credit',
              style: AppTypography.body(color: scheme.primary)),
          const SizedBox(height: AppSpacing.xs),
          for (final f in plan.features) Text(f, style: AppTypography.caption()),
          const SizedBox(height: AppSpacing.xs),
          Text('Upgrade', style: AppTypography.bodyBold(color: scheme.primary)),
        ]),
      ),
    );
  }
}

/// "1 / 2": phones in use of the plan's phones; red when full.
class _PhoneCount extends StatelessWidget {
  const _PhoneCount(this.used, this.limit);
  final int used;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = used >= limit ? scheme.error : scheme.primary;
    return Container(
      key: const Key('cloud.phoneCount'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text('$used / $limit', style: AppTypography.caption(color: color)),
    );
  }
}
// Authored by: Moazzam Samoo
