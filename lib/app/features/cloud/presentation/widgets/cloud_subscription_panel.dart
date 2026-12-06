import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:tahir_showroom/app/core/constants/app_radius.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';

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
    Widget section(String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppTypography.bodyBold(color: muted)),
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
            if (s == null)
              Text('The plan could not be read yet. Press Check again.', style: AppTypography.body())
            else ...[
              Text(s.title, style: AppTypography.h3()),
              Text(s.untilText, style: AppTypography.body()),
              if (sub?.lifetime ?? false)
                Text('Lifetime license: you get the Lifetime discount on every plan.',
                    style: AppTypography.caption(color: Colors.green.shade700)),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                key: const Key('cloud.pay'),
                text: s.kind == CloudPlanKind.active || s.kind == CloudPlanKind.grace || s.kind == CloudPlanKind.expired ? 'Renew' : 'Pay / Renew',
                icon: Icons.payments_outlined,
                onPressed: s.canPay ? c.onPay : null,
              ),
              if (c.onPay == null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text('Paying from the app comes in the next update.',
                      style: AppTypography.caption(color: muted)),
                ),
            ],
            section('Sync', const [SyncIndicator(expanded: true)]),
            section('Phones', [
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
                    onPressed: c.onPairPhone,
                  ),
                ),
            ]),
            section('Your data', [
              Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
                AppButton(
                  key: const Key('cloud.export'),
                  text: 'Export data',
                  icon: Icons.download_outlined,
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
          'The online copy stays until your trial or plan ends.\n\n'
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
// Authored by: Moazzam Samoo
