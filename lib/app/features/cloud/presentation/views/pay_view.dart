import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/constants/app_radius.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/constants/app_typography.dart';
import 'package:tahir_showroom/app/core/utils/price_formatter.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';
import 'package:tahir_showroom/app/core/widgets/app_text_field.dart';

import '../../domain/cloud_offer.dart';
import '../../domain/payment_proof.dart';
import '../controllers/pay_controller.dart';

/// Screen 3, Pay / Renew (plan §4.6, W2b), as a page.
class PayPanel extends StatelessWidget {
  const PayPanel({super.key, this.embedded = false});

  /// Inside the Go Online wizard: no card or title of its own.
  final bool embedded;

  static String rs(int v) => PriceFormatter.formatPKR(v.toDouble());

  @override
  Widget build(BuildContext context) {
    final c = Get.find<PayController>();
    final body = Obx(() {
            final offer = c.offer.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!embedded) ...[
                  Text('Pay / Renew', style: AppTypography.h3()),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Pay from your phone or bank, then send the transaction ID here. '
                    'Sync carries on as soon as the payment is confirmed.',
                    style: AppTypography.bodyMedium(),
                  ),
                  const SizedBox(height: AppSpacing.base),
                ],
                if (c.loading.value && offer == null)
                  const Center(child: CircularProgressIndicator())
                else if (offer == null)
                  _LoadError(c)
                else if (c.waiting)
                  _Waiting(c)
                else
                  _Form(c, offer),
              ],
            );
          });
    if (embedded) return body;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: Card(child: Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: body)),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError(this.c);
  final PayController c;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Note(c.loadError.value.isEmpty ? 'The plans could not be loaded.' : c.loadError.value, error: true),
          const SizedBox(height: AppSpacing.sm),
          AppButton(key: const Key('pay.retry'), text: 'Try again', onPressed: c.load),
        ],
      );
}

class _Waiting extends StatelessWidget {
  const _Waiting(this.c);
  final PayController c;

  @override
  Widget build(BuildContext context) {
    final p = c.proof.value!;
    return Container(
      key: const Key('pay.waiting'),
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.hourglass_top, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text('Your payment is being checked', style: AppTypography.bodyBold())),
          ]),
          const SizedBox(height: AppSpacing.sm),
          Text(
            [
              if (p.tid.isNotEmpty) 'TID ${p.tid}',
              if (p.amountPkr > 0) PayPanel.rs(p.amountPkr),
            ].join(' · '),
            style: AppTypography.bodyMedium(),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'This is usually done within one working day. Sync starts again once it is confirmed. '
            'Your data on this PC is safe.',
            style: AppTypography.bodyMedium(),
          ),
        ],
      ),
    );
  }
}

class _Form extends StatelessWidget {
  const _Form(this.c, this.offer);
  final PayController c;
  final CloudOffer offer;

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final lifetime = c.isLifetime();
    final reason = c.rejectedReason;
    final ways = offer.accounts.methods;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (reason != null) ...[
          _Note(
            'Your last payment was not accepted: ${reason.isEmpty ? 'no reason given' : reason}. '
            'Check the details and send them again.',
            error: true,
            key: const Key('pay.rejected'),
          ),
          const SizedBox(height: AppSpacing.base),
        ],
        Text('1. Choose a plan', style: AppTypography.bodyBold()),
        const SizedBox(height: AppSpacing.sm),
        if (offer.plans.isEmpty)
          const _Note('No plans are on sale right now.', error: true)
        else
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [for (final p in offer.plans) _PlanTile(c, offer, p, lifetime: lifetime)],
          ),
        const SizedBox(height: AppSpacing.lg),
        Text('2. Pay', style: AppTypography.bodyBold()),
        const SizedBox(height: AppSpacing.sm),
        if (ways.isEmpty)
          const _Note(
            'The ways to pay are not set yet. Please contact Showroom Pulse support.',
            error: true,
            key: Key('pay.noAccounts'),
          )
        else ...[
          Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
            for (final m in ways)
              PayMethodTile(
                key: Key('pay.method.${m.name}'),
                method: m,
                selected: c.method.value == m,
                onTap: () => c.chooseMethod(m),
              ),
          ]),
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.base),
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (c.amount != null)
                  Text('Send ${PayPanel.rs(c.amount!)} to:', style: AppTypography.bodyMedium()),
                const SizedBox(height: AppSpacing.xs),
                for (final line in c.details) SelectableText(line, style: AppTypography.body()),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('3. Send the payment details', style: AppTypography.bodyBold()),
        const SizedBox(height: AppSpacing.sm),
        AppTextField(
          key: const Key('pay.tid'),
          label: 'Transaction ID (TID)',
          hint: 'From the SMS or the bank receipt',
          prefixIcon: Icons.receipt_long,
          onChanged: (v) => c.tid.value = v,
        ),
        const SizedBox(height: AppSpacing.sm),
        _Receipt(c),
        if (c.error.value.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.base),
          _Note(c.error.value, error: true),
        ],
        const SizedBox(height: AppSpacing.base),
        AppButton(
          key: const Key('pay.send'),
          text: 'Send payment details',
          icon: Icons.send,
          isLoading: c.sending.value,
          onPressed: ways.isEmpty ? null : c.submit,
        ),
      ],
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile(this.c, this.offer, this.plan, {required this.lifetime});
  final PayController c;
  final CloudOffer offer;
  final OfferPlan plan;
  final bool lifetime;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = c.plan.value?.id == plan.id;
    final price = offer.priceFor(plan, lifetime: lifetime);
    return InkWell(
      key: Key('pay.plan.${plan.id}'),
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () => c.choosePlan(plan),
      child: Container(
        width: 200,
        padding: const EdgeInsets.all(AppSpacing.base),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: selected ? scheme.primary : Theme.of(context).dividerColor, width: selected ? 2 : 1),
          color: selected ? scheme.primary.withValues(alpha: 0.06) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(plan.name, style: AppTypography.bodyBold()),
            Text(CloudOffer.lengthLabel(plan.days), style: AppTypography.caption()),
            const SizedBox(height: AppSpacing.xs),
            if (lifetime && price != plan.pricePkr)
              Text(
                PayPanel.rs(plan.pricePkr),
                style: AppTypography.caption().copyWith(decoration: TextDecoration.lineThrough),
              ),
            Text(PayPanel.rs(price), style: AppTypography.body().copyWith(fontWeight: FontWeight.w700)),
            if (lifetime && price != plan.pricePkr)
              Text('Lifetime discount ${offer.lifetimeDiscountPercent}%', style: AppTypography.caption()),
          ],
        ),
      ),
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt(this.c);
  final PayController c;

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final picture = c.image.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (picture == null)
          AppButton(
            key: const Key('pay.pickReceipt'),
            text: 'Attach a picture of the receipt (optional)',
            icon: Icons.image_outlined,
            variant: AppButtonVariant.text,
            isLoading: c.picking.value,
            onPressed: c.pickReceipt,
          )
        else
          Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Image.memory(picture, height: 80, fit: BoxFit.cover),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppButton(
              key: const Key('pay.removeReceipt'),
              text: 'Remove picture',
              variant: AppButtonVariant.text,
              onPressed: c.removeReceipt,
            ),
          ]),
        if (c.imageError.value.isNotEmpty) _Note(c.imageError.value, error: true),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.error = false, super.key});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(text, style: AppTypography.bodyMedium().copyWith(color: color)),
    );
  }
}
/// A way to pay with its own icon and colour; a tap chooses it.
class PayMethodTile extends StatelessWidget {
  const PayMethodTile({super.key, required this.method, required this.selected, required this.onTap});
  final PayMethod method;
  final bool selected;
  final VoidCallback onTap;

  static (IconData, Color) look(PayMethod m) => switch (m) {
        PayMethod.jazzCash => (Icons.phone_android, const Color(0xFFE11B22)),
        PayMethod.easyPaisa => (Icons.account_balance_wallet_outlined, const Color(0xFF2EAD4B)),
        PayMethod.bank => (Icons.account_balance, const Color(0xFF2563EB)),
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = look(method);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 190,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: selected ? color : Theme.of(context).dividerColor, width: selected ? 2 : 1),
            color: selected ? color.withValues(alpha: 0.10) : scheme.surface,
          ),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.sm + 4)),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(method.label, style: AppTypography.bodyBold())),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: Icon(selected ? Icons.check_circle : Icons.circle_outlined,
                  key: ValueKey(selected), size: 18, color: selected ? color : scheme.outline),
            ),
          ]),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
