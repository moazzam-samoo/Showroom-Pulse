import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/alert_builder.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/emi_reminders.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';

import 'record_samples.dart';

void main() {
  final now = DateTime(2026, 12, 10, 8);
  final late = RecordSamples.contract('late', firstDueDate: '2026-12-08');
  final due = RecordSamples.contract('due', firstDueDate: '2026-12-10');
  final soon = RecordSamples.contract('soon', firstDueDate: '2026-12-13');
  final data = RecordMapper.toDataset(
      [RecordSamples.customer('customer-1'), late, due, soon],
      workspace: 'ws-test', heartbeat: const Heartbeat());

  test(
      'alerts distinguish overdue, today, next three days and cloud status with stable IDs',
      () {
    final alerts = AlertBuilder.build(data, SyncScenario.cloudTurnedOff, now);
    expect(alerts.where((a) => a.contractUid != null).map((a) => a.id).toSet(),
        {'emi_late_2026-12-08', 'emi_due_2026-12-10', 'emi_soon_2026-12-13'});
    expect(alerts.singleWhere((a) => a.contractUid == 'late').subtitle,
        contains('2 days'));
    expect(
        alerts.singleWhere((a) => a.contractUid == 'due').isTodayGroup, isTrue);
    expect(alerts.singleWhere((a) => a.contractUid == 'soon').subtitle,
        contains('3 days'));
    expect(alerts.any((a) => a.title.contains('Cloud is off')), isTrue);
    expect(
        AlertBuilder.build(data, SyncScenario.cloudTurnedOff, now)
            .map((a) => a.id),
        alerts.map((a) => a.id));
  });

  test(
      'only nonempty mornings within 14 days schedule, with overdue bundled on the first day',
      () {
    final schedule = EmiReminder.forDataset(data, now);
    expect(schedule.map((r) => r.when),
        [DateTime(2026, 12, 10, 9), DateTime(2026, 12, 13, 9)]);
    expect(schedule.first.count, 2);
    expect(schedule.last.count, 1);
  });

  test(
      'read marks and reminder preferences are scoped to the paired workspace and wiped',
      () async {
    final store = SessionStore.memory();
    await store.setReadAlerts('one', {'a'});
    await store.setDueEmiAlerts('one', true);
    expect(store.readAlerts('one'), {'a'});
    expect(store.readAlerts('two'), isEmpty);
    expect(store.dueEmiAlerts('one'), isTrue);
    expect(store.dueEmiAlerts('two'), isFalse);
    await store.clearForWipe();
    expect(store.readAlerts('one'), isEmpty);
    expect(store.dueEmiAlerts('one'), isFalse);
  });
}
// Authored by: Moazzam Samoo
