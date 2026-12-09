import 'package:showroom_domain/showroom_domain.dart';

import '../../core/utils/sp_formatters.dart';

export 'package:showroom_domain/showroom_domain.dart' show CloudPlanKind;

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
    this.paymentState,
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
  final String? paymentState;

  bool get inReview => kind == CloudPlanKind.paymentPending || paymentState == 'waiting';

  String? get paymentLine => switch (paymentState) {
        'waiting' => 'Payment being checked',
        'rejected' => 'Payment not accepted. Check Settings → Cloud on your PC.',
        _ => null,
      };

  static DateTime? _date(Object? raw) => raw is String ? DateTime.tryParse(raw) : null;

  factory SubscriptionInfo.fromCloud(Map<String, Object?>? fields, DateTime now, {String? proofState}) {
    if (fields == null) {
      return const SubscriptionInfo(kind: CloudPlanKind.active, planName: 'Cloud plan', period: null,
          statusBadge: 'Status unavailable', untilText: '—', daysLeft: 0, phonesUsed: 1, phonesLimit: 1, syncing: false);
    }
    final trial = _date(fields['trialEndsAt']) ?? DateTime.utc(2000);
    final paid = _date(fields['paidUntil']);
    final pending = fields['paymentPending'] == true;
    final result = CloudPlanState.on(now, trialEndsAt: trial,
        deleteAt: _date(fields['deleteAt']) ?? trial, paidUntil: paid,
        deletedAt: _date(fields['deletedAt']), paymentPending: pending, proofState: proofState);
    final label = switch (result.kind) {
      CloudPlanKind.trial => 'Trial', CloudPlanKind.trialEnding => 'Trial ending',
      CloudPlanKind.paymentPending => 'In review', CloudPlanKind.active => 'Active',
      CloudPlanKind.grace => 'Grace period', CloudPlanKind.expired => 'Expired',
      CloudPlanKind.unpaid => 'Unpaid', CloudPlanKind.deleted => 'Deleted',
    };
    final date = SpFormatters.formatDate(result.until);
    final storedName = fields['planName'];
    final title = paid == null ? 'Free trial' : (storedName is String && storedName.trim().isNotEmpty ? storedName : 'Cloud plan');
    final banner = switch (result.kind) {
      CloudPlanKind.trialEnding => 'Your free trial ends soon.',
      CloudPlanKind.grace => 'Your plan has ended. Updates continue until $date.',
      CloudPlanKind.expired || CloudPlanKind.unpaid => 'Cloud sync has stopped. Check Settings → Cloud on your PC.',
      CloudPlanKind.paymentPending => 'Payment being checked.',
      _ => null,
    };
    return SubscriptionInfo(
      kind: result.kind, planName: title, period: BillingPeriod.parse(fields['period']),
      statusBadge: label, untilText: date, daysLeft: result.daysLeft,
      phonesUsed: 1, phonesLimit: fields['phones'] is int ? fields['phones'] as int : 1,
      syncing: result.syncing, bannerText: banner,
      paymentState: proofState == 'rejected' ? proofState : result.inReview ? 'waiting' : proofState,
    );
  }

  String get title =>
      period == null ? planName : '$planName · ${period!.label}';

  String get phonesUsageLabel => '$phonesUsed / $phonesLimit';

  String get renewalGuidance => 'Cloud plan is managed on your Windows PC: Settings → Cloud';
}
// Authored by: Moazzam Samoo
