import 'package:flutter/material.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/utils/price_formatter.dart';

import '../../domain/cloud_offer.dart';
import 'cloud_plan_card.dart';

/// The Monthly | 6 Months | Yearly switch and the categories (Basic, Pro,
/// Max) for the chosen period, with the free trial first when it is
/// offered. Used by the Upgrade card, the Go Online wizard and Pay / Renew;
/// [keyPrefix] keeps each one's keys (`<prefix>.period.yearly`,
/// `<prefix>.plan.<id>`, `<prefix>.plan.trial`).
class CloudPlanPicker extends StatelessWidget {
  const CloudPlanPicker({
    super.key,
    required this.offer,
    required this.period,
    required this.onPeriod,
    required this.selected,
    required this.onSelect,
    required this.lifetime,
    required this.keyPrefix,
    this.trialDays,
    this.plans,
    this.noteFor,
    this.trialBadge = 'Start here',
  });

  final CloudOffer offer;
  final BillingPeriod period;
  final ValueChanged<BillingPeriod> onPeriod;

  /// The chosen plan id, or [trialId].
  final String? selected;
  final ValueChanged<String> onSelect;
  final bool lifetime;
  final String keyPrefix;

  /// Null: no free trial card.
  final int? trialDays;
  final String trialBadge;

  /// The categories to show (null: all offered).
  final List<OfferPlan>? plans;

  /// A note under a category's price (an upgrade's credit, "Renew").
  final String? Function(OfferPlan plan, BillingPeriod period)? noteFor;

  static const trialId = 'trial';

  /// The period to show: [wanted] when some category sells it.
  static BillingPeriod shown(CloudOffer offer, BillingPeriod wanted) {
    final ps = offer.periods;
    return ps.contains(wanted) || ps.isEmpty ? wanted : ps.first;
  }

  static String rs(int v) => PriceFormatter.formatPKR(v.toDouble());

  @override
  Widget build(BuildContext context) {
    final per = shown(offer, period);
    final cats = [
      for (final p in plans ?? offer.plans)
        if (p.priceOf(per) > 0) p
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (offer.periods.length > 1) ...[
          SegmentedButton<BillingPeriod>(
            showSelectedIcon: false,
            segments: [
              for (final p in offer.periods)
                ButtonSegment(value: p, label: Text(p.label, key: Key('$keyPrefix.period.${p.name}'))),
            ],
            selected: {per},
            onSelectionChanged: (s) => onPeriod(s.first),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            if (trialDays != null)
              CloudPlanCard(
                key: Key('$keyPrefix.plan.trial'),
                selected: selected == trialId,
                title: 'Free trial',
                subtitle: '$trialDays days free',
                price: 'Rs. 0',
                lines: const ['Online copy of your showroom', '1 owner phone', 'No payment now'],
                badge: trialBadge,
                onTap: () => onSelect(trialId),
              ),
            for (final p in cats)
              CloudPlanCard(
                key: Key('$keyPrefix.plan.${p.id}'),
                selected: selected == p.id,
                title: p.name,
                subtitle: per.label,
                price: rs(offer.priceFor(p, per, lifetime: lifetime)),
                oldPrice:
                    lifetime && offer.priceFor(p, per, lifetime: true) != p.priceOf(per) ? rs(p.priceOf(per)) : null,
                note: noteFor?.call(p, per),
                lines: p.features,
                onTap: () => onSelect(p.id),
              ),
          ],
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
