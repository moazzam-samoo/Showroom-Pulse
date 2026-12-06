import 'package:showroom_domain/showroom_domain.dart';

/// Mirrors the eight Windows Cloud subscription lifecycle states.
enum CloudPlanKind {
  trial,
  trialEnding,
  unpaid,
  paymentPending,
  active,
  grace,
  expired,
  deleted,
}

class SubscriptionInfo {
  const SubscriptionInfo({
    required this.kind,
    required this.planName,
    required this.period,
    required this.statusBadge,
    required this.untilText,
    required this.daysLeft,
    required this.phonesUsed,
    required this.phonesLimit,
    required this.syncing,
    this.bannerText,
  });

  final CloudPlanKind kind;
  final String planName;
  final BillingPeriod? period;
  final String statusBadge;
  final String untilText;
  final int daysLeft;
  final int phonesUsed;
  final int phonesLimit;
  final bool syncing;
  final String? bannerText;

  String get title =>
      period == null ? planName : '$planName · ${period!.label}';

  String get phonesUsageLabel => '$phonesUsed / $phonesLimit';

  String get renewalGuidance => 'Renew on your Windows PC: Settings → Cloud';
}
// Authored by: Moazzam Samoo
