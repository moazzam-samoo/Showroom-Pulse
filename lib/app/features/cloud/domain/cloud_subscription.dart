import 'package:intl/intl.dart';
import 'package:showroom_domain/showroom_domain.dart' show BillingPeriod;

import 'payment_proof.dart';

/// Where the online showroom stands, for screen 5 and the banner.
enum CloudPlanKind { trial, trialEnding, unpaid, paymentPending, active, grace, expired, deleted }

/// Days a paid plan keeps syncing after its last paid day (plan §4.3; the
/// License Manager writes the same into `syncUntil`).
const cloudGraceDays = 14;

enum BannerSeverity { info, warning, error }

/// What the owner is told, on one day.
class CloudPlanStatus {
  const CloudPlanStatus({
    required this.kind,
    required this.title,
    required this.untilText,
    required this.daysLeft,
    required this.syncing,
    required this.canPay,
    this.banner,
    this.severity = BannerSeverity.info,
  });

  final CloudPlanKind kind;

  /// "Free trial" or the plan's name.
  final String title;

  /// "Paid until 20 Jan 2027", "Free until 20 Dec 2026", …
  final String untilText;

  /// Days to the next date that matters (trial end, delete, plan end).
  final int daysLeft;

  /// The security rules still allow sync.
  final bool syncing;

  /// Pay / Renew is offered.
  final bool canPay;

  /// Null: no banner.
  final String? banner;
  final BannerSeverity severity;
}

/// `subscriptions/<ws>` as the License Manager writes it (dates as
/// yyyy-MM-dd). The rules (`syncUntil`) decide the sync; this only explains
/// it, with the same day rules as `SubscriptionRepository.stateOf`.
class CloudSubscription {
  const CloudSubscription({
    required this.trialEndsAt,
    required this.deleteAt,
    this.paidUntil,
    this.planName = '',
    this.paymentPending = false,
    this.deletedAt,
    this.lifetime = false,
    this.proof,
    this.phones,
    this.planId = '',
    this.period,
    this.paidFrom,
    this.pricePaidPkr = 0,
    this.branches,
    this.staff,
    this.prioritySupport = false,
  });

  /// The category paid for (`plans/<id>`), its period, the day the paid
  /// period started and what it is worth (for the upgrade credit).
  final String planId;
  final BillingPeriod? period;
  final DateTime? paidFrom;
  final int pricePaidPkr;

  /// Branches and staff logins of the category (null before categories).
  final int? branches;
  final int? staff;
  final bool prioritySupport;

  /// "Pro · Yearly" (or just the plan name before categories).
  String get planLabel => period == null ? planName : '$planName · ${period!.label}';

  /// Owner phones the plan paid for includes (written by the License
  /// Manager at payment); null on subscriptions written before.
  final int? phones;

  /// First day without the trial.
  final DateTime trialEndsAt;
  final DateTime deleteAt;

  /// Last paid day.
  final DateTime? paidUntil;
  final String planName;
  final bool paymentPending;
  final DateTime? deletedAt;
  final bool lifetime;

  /// The owner's payment proof (`payment_proofs/<ws>`), if any.
  final ProofState? proof;

  CloudSubscription withProof(ProofState? p) => CloudSubscription(
        trialEndsAt: trialEndsAt,
        deleteAt: deleteAt,
        paidUntil: paidUntil,
        planName: planName,
        paymentPending: paymentPending,
        deletedAt: deletedAt,
        lifetime: lifetime,
        proof: p,
        phones: phones,
        planId: planId,
        period: period,
        paidFrom: paidFrom,
        pricePaidPkr: pricePaidPkr,
        branches: branches,
        staff: staff,
        prioritySupport: prioritySupport,
      );

  static DateTime? _date(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse('${v}T00:00:00Z') : null;

  static String _iso(DateTime? d) => d == null ? '' : DateFormat('yyyy-MM-dd').format(d);

  static CloudSubscription fromDoc(Map<String, Object?> d) => CloudSubscription(
        trialEndsAt: _date(d['trialEndsAt']) ?? DateTime.utc(2000),
        deleteAt: _date(d['deleteAt']) ?? DateTime.utc(2000),
        paidUntil: _date(d['paidUntil']),
        planName: d['planName'] is String ? d['planName'] as String : '',
        paymentPending: d['paymentPending'] == true,
        deletedAt: _date(d['deletedAt']),
        lifetime: d['lifetime'] == true,
        proof: d['proof'] is Map ? ProofState.fromDoc((d['proof'] as Map).cast<String, Object?>()) : null,
        phones: d['phones'] is int ? d['phones'] as int : null,
        planId: d['planId'] is String ? d['planId'] as String : '',
        period: BillingPeriod.parse(d['period']),
        paidFrom: _date(d['paidFrom']),
        pricePaidPkr: d['pricePaidPkr'] is int ? d['pricePaidPkr'] as int : 0,
        branches: d['branches'] is int ? d['branches'] as int : null,
        staff: d['staff'] is int ? d['staff'] as int : null,
        prioritySupport: d['support'] == 'priority',
      );

  /// For the prefs cache (offline shows the last one read).
  Map<String, Object?> toJson() => {
        'trialEndsAt': _iso(trialEndsAt),
        'deleteAt': _iso(deleteAt),
        'paidUntil': _iso(paidUntil),
        'planName': planName,
        'paymentPending': paymentPending,
        'deletedAt': _iso(deletedAt),
        'lifetime': lifetime,
        if (proof != null) 'proof': proof!.toJson(),
        if (phones != null) 'phones': phones,
        'planId': planId,
        if (period != null) 'period': period!.name,
        'paidFrom': _iso(paidFrom),
        'pricePaidPkr': pricePaidPkr,
        if (branches != null) 'branches': branches,
        if (staff != null) 'staff': staff,
        'support': prioritySupport ? 'priority' : 'normal',
      };

  static CloudSubscription fromJson(Map<String, Object?> m) => fromDoc(m);

  static String _show(DateTime d) => DateFormat('d MMM yyyy').format(d);
  static String _days(int n) => '$n day${n == 1 ? '' : 's'}';

  CloudPlanStatus statusOn(DateTime now) {
    final s = _planOn(now, pending: paymentPending || proof?.status == ProofStatus.sent);
    final p = proof;
    // A rejected payment: say why, unless there is nothing to pay for now.
    if (p == null || p.status != ProofStatus.rejected || !s.canPay || s.banner == null) return s;
    return CloudPlanStatus(
      kind: s.kind,
      title: s.title,
      untilText: s.untilText,
      daysLeft: s.daysLeft,
      syncing: s.syncing,
      canPay: true,
      banner: 'Your payment was not accepted: ${p.reason.isEmpty ? 'no reason given' : p.reason}. '
          'Check it and send it again.',
      severity: BannerSeverity.error,
    );
  }

  CloudPlanStatus _planOn(DateTime now, {required bool pending}) {
    final paymentPending = pending;
    final today = DateTime.utc(now.year, now.month, now.day);
    int until(DateTime d) => d.difference(today).inDays;
    const safe = 'Your data on this PC is safe.';

    final deleted = deletedAt;
    if (deleted != null) {
      return CloudPlanStatus(
        kind: CloudPlanKind.deleted,
        title: planName.isEmpty ? 'Free trial' : planName,
        untilText: 'Online copy deleted ${_show(deleted)}',
        daysLeft: 0,
        syncing: false,
        canPay: false,
        banner: 'The online copy was deleted on ${_show(deleted)}. $safe',
        severity: BannerSeverity.error,
      );
    }
    final paid = paidUntil;
    if (paid != null) {
      final left = until(paid);
      final name = planName.isEmpty ? 'Cloud plan' : planName;
      final graceLeft = left + 1 + cloudGraceDays;
      if (left < 0 && graceLeft > 0) {
        return CloudPlanStatus(
          kind: CloudPlanKind.grace,
          title: name,
          untilText: 'Ended ${_show(paid)}, sync until ${_show(paid.add(const Duration(days: cloudGraceDays)))}',
          daysLeft: graceLeft,
          syncing: true,
          canPay: !paymentPending,
          banner: paymentPending
              ? 'Your payment is being checked.'
              : 'Your Cloud plan ended on ${_show(paid)}. Sync continues for '
                  '$graceLeft more day${graceLeft == 1 ? '' : 's'}. Renew to keep syncing.',
          severity: paymentPending ? BannerSeverity.info : BannerSeverity.warning,
        );
      }
      if (left < 0) {
        return CloudPlanStatus(
          kind: CloudPlanKind.expired,
          title: name,
          untilText: 'Ended ${_show(paid)}',
          daysLeft: 0,
          syncing: false,
          canPay: !paymentPending,
          banner: paymentPending
              ? 'Your payment is being checked. Sync starts again once it is confirmed. $safe'
              : 'Your Cloud plan ended on ${_show(paid)}. Sync stopped. $safe Renew to sync again.',
          severity: paymentPending ? BannerSeverity.info : BannerSeverity.error,
        );
      }
      return CloudPlanStatus(
        kind: CloudPlanKind.active,
        title: name,
        untilText: 'Paid until ${_show(paid)}',
        daysLeft: left,
        syncing: true,
        canPay: !paymentPending,
        banner: paymentPending
            ? 'Your payment is being checked.'
            : left <= 7
                ? (left == 0
                    ? 'Your Cloud plan ends today. Renew to keep syncing.'
                    : 'Your Cloud plan ends in ${_days(left)}. Renew to keep syncing.')
                : null,
        severity: paymentPending ? BannerSeverity.info : BannerSeverity.warning,
      );
    }
    final trialLeft = until(trialEndsAt);
    final lastFree = trialEndsAt.subtract(const Duration(days: 1));
    if (trialLeft > 0) {
      return CloudPlanStatus(
        kind: trialLeft <= 3 ? CloudPlanKind.trialEnding : CloudPlanKind.trial,
        title: 'Free trial',
        untilText: 'Free until ${_show(lastFree)}',
        daysLeft: trialLeft,
        syncing: true,
        canPay: !paymentPending,
        banner: paymentPending ? 'Your payment is being checked.' : 'Trial: ${_days(trialLeft)} left',
        severity: trialLeft <= 3 && !paymentPending ? BannerSeverity.warning : BannerSeverity.info,
      );
    }
    if (paymentPending) {
      return CloudPlanStatus(
        kind: CloudPlanKind.paymentPending,
        title: 'Free trial',
        untilText: 'Trial ended ${_show(lastFree)}',
        daysLeft: 0,
        syncing: false,
        canPay: false,
        banner: 'Your payment is being checked. Sync starts again once it is confirmed. $safe',
      );
    }
    final deleteIn = until(deleteAt).clamp(0, 9999);
    return CloudPlanStatus(
      kind: CloudPlanKind.unpaid,
      title: 'Free trial',
      untilText: 'Online copy deleted on ${_show(deleteAt)} if unpaid',
      daysLeft: deleteIn,
      syncing: false,
      canPay: true,
      banner: deleteIn == 0
          ? 'Sync stopped. Pay today or the online copy is deleted. $safe'
          : 'Sync stopped. Pay within ${_days(deleteIn)} or the online copy is deleted. $safe',
      severity: BannerSeverity.error,
    );
  }
}
// Authored by: Moazzam Samoo
