enum CloudPlanKind {
  trial,
  trialEnding,
  unpaid,
  paymentPending,
  active,
  grace,
  expired,
  deleted
}

enum CloudPlanSeverity { info, warning, error }

const cloudGraceDays = 14;

class CloudPlanState {
  const CloudPlanState(this.kind, this.daysLeft, this.until, this.syncing,
      this.inReview, this.severity);

  final CloudPlanKind kind;
  final int daysLeft;
  final DateTime until;
  final bool syncing;
  final bool inReview;
  final CloudPlanSeverity severity;

  static CloudPlanState on(
    DateTime now, {
    required DateTime trialEndsAt,
    required DateTime deleteAt,
    DateTime? paidUntil,
    DateTime? deletedAt,
    bool paymentPending = false,
    String? proofState,
  }) {
    DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    final today = day(now);
    final review = paymentPending || proofState == 'waiting';
    if (deletedAt != null) {
      return CloudPlanState(CloudPlanKind.deleted, 0, day(deletedAt), false,
          false, CloudPlanSeverity.error);
    }
    if (paidUntil != null) {
      final paid = day(paidUntil);
      final left = paid.difference(today).inDays;
      final grace = left + 1 + cloudGraceDays;
      if (left >= 0) {
        return CloudPlanState(CloudPlanKind.active, left, paid, true, review,
            review ? CloudPlanSeverity.info : CloudPlanSeverity.warning);
      }
      if (grace > 0) {
        return CloudPlanState(
            CloudPlanKind.grace,
            grace,
            paid.add(const Duration(days: cloudGraceDays)),
            true,
            review,
            review ? CloudPlanSeverity.info : CloudPlanSeverity.warning);
      }
      return CloudPlanState(CloudPlanKind.expired, 0, paid, false, review,
          review ? CloudPlanSeverity.info : CloudPlanSeverity.error);
    }
    final trial = day(trialEndsAt);
    final trialLeft = trial.difference(today).inDays;
    final lastFree = trial.subtract(const Duration(days: 1));
    if (trialLeft > 0) {
      return CloudPlanState(
          trialLeft <= 3 ? CloudPlanKind.trialEnding : CloudPlanKind.trial,
          trialLeft,
          lastFree,
          true,
          review,
          trialLeft <= 3 && !review
              ? CloudPlanSeverity.warning
              : CloudPlanSeverity.info);
    }
    if (review)
      return CloudPlanState(CloudPlanKind.paymentPending, 0, lastFree, false,
          true, CloudPlanSeverity.info);
    final deletion = day(deleteAt);
    return CloudPlanState(
        CloudPlanKind.unpaid,
        deletion.difference(today).inDays.clamp(0, 9999),
        deletion,
        false,
        false,
        CloudPlanSeverity.error);
  }
}
// Authored by: Moazzam Samoo
