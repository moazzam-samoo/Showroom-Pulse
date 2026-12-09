import '../core/utils/sp_formatters.dart';
import '../state/app_scenarios.dart';
import 'fixtures/fixture_ledger_builder.dart';
import 'models/alert_record.dart';
import 'models/subscription_info.dart';
import 'workspace_source.dart';

abstract final class AlertBuilder {
  static List<AlertRecord> build(
      WorkspaceDataset dataset, SyncScenario sync, DateTime now,
      {Heartbeat? heartbeat, SubscriptionInfo? subscription}) {
    final today = DateTime(now.year, now.month, now.day);
    final alerts = <AlertRecord>[];
    for (final contract in dataset.activeContracts) {
      final due = contract.nextDueDate(now);
      if (due == null) continue;
      final days = DateTime.utc(due.year, due.month, due.day)
          .difference(DateTime.utc(now.year, now.month, now.day))
          .inDays;
      if (days > 3) continue;
      final daysText = '${days.abs()} ${days.abs() == 1 ? 'day' : 'days'}';
      final status = days < 0
          ? 'EMI overdue $daysText'
          : days == 0
              ? 'EMI due today'
              : 'EMI due in $daysText';
      alerts.add(AlertRecord(
        id: 'emi_${contract.uid}_${_key(due)}',
        kind: days < 0 ? AlertKind.overdueEmi : AlertKind.dueEmi,
        title:
            dataset.customerByUid(contract.customerUid)?.fullName ?? 'Customer',
        subtitle: status,
        date: due,
        isTodayGroup: days >= 0,
        amountPaisa: contract.amountDueNowPaisa(now),
        contractUid: contract.uid,
      ));
    }
    final seen = heartbeat?.pcSeenAt ?? dataset.lastSyncedAt;
    if (sync == SyncScenario.staleOverOneDay ||
        sync == SyncScenario.cloudTurnedOff) {
      final off = sync == SyncScenario.cloudTurnedOff;
      alerts.add(AlertRecord(
        id: 'sync_${off ? 'off' : 'stale'}_${_key(seen)}',
        kind: AlertKind.systemSync,
        title: off
            ? 'Cloud is off on your PC'
            : 'Your PC has not sent data since ${SpFormatters.formatShortDateTime(seen)}',
        subtitle: 'Open Showroom Pulse on your PC for updates.',
        date: today,
        isTodayGroup: true,
      ));
    }
    final proof = heartbeat?.proofState;
    final plan = subscription?.kind;
    final needsAttention = plan == CloudPlanKind.trialEnding ||
        plan == CloudPlanKind.grace ||
        plan == CloudPlanKind.unpaid ||
        plan == CloudPlanKind.expired ||
        plan == CloudPlanKind.paymentPending;
    if (proof == 'waiting' || proof == 'rejected' || needsAttention) {
      final payment = proof == 'waiting'
          ? 'Payment being checked'
          : proof == 'rejected'
              ? 'Payment not accepted'
              : null;
      alerts.add(AlertRecord(
        id: 'plan_${payment == null ? plan?.name : proof}_${heartbeat?.proofAt?.toIso8601String() ?? subscription?.untilText ?? 'current'}',
        kind: AlertKind.billing,
        title: payment ?? 'Cloud plan',
        subtitle: payment != null
            ? 'Check Settings → Cloud on your PC.'
            : subscription?.bannerText ?? 'Check your Cloud plan.',
        date: today,
        isTodayGroup: true,
      ));
    }
    alerts.sort((a, b) => b.date.compareTo(a.date));
    return alerts;
  }

  static String _key(DateTime date) => date.toIso8601String().split('T').first;
}
// Authored by: Moazzam Samoo
