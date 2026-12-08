import 'package:showroom_domain/showroom_domain.dart';
import 'package:test/test.dart';

void main() {
  final end = DateTime.utc(2026, 12, 15);
  final deletion = DateTime.utc(2026, 12, 20);
  for (final (day, paid, deleted, proof, kind, days) in [
    (1, null, null, null, CloudPlanKind.trial, 14),
    (12, null, null, null, CloudPlanKind.trialEnding, 3),
    (15, null, null, null, CloudPlanKind.unpaid, 5),
    (15, null, null, 'waiting', CloudPlanKind.paymentPending, 0),
    (15, 15, null, null, CloudPlanKind.active, 0),
    (16, 15, null, null, CloudPlanKind.grace, 14),
    (30, 15, null, null, CloudPlanKind.expired, 0),
    (16, null, 16, null, CloudPlanKind.deleted, 0),
  ]) {
    test('shared plan state ${kind.name}', () {
      final result = CloudPlanState.on(
        DateTime(2026, 12, day, 23),
        trialEndsAt: end,
        deleteAt: deletion,
        proofState: proof,
        paidUntil: paid == null ? null : DateTime.utc(2026, 12, paid),
        deletedAt: deleted == null ? null : DateTime.utc(2026, 12, deleted),
      );
      expect(result.kind, kind);
      expect(result.daysLeft, days);
    });
  }

  test('a payment being checked can coexist with an active plan', () {
    final status = CloudPlanState.on(DateTime(2026, 12, 1),
        trialEndsAt: end,
        deleteAt: deletion,
        paidUntil: end,
        proofState: 'waiting');
    expect(status.kind, CloudPlanKind.active);
    expect(status.inReview, isTrue);
    expect(status.syncing, isTrue);
  });
}
// Authored by: Moazzam Samoo
