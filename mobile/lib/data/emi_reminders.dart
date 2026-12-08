import '../core/utils/sp_formatters.dart';
import 'fixtures/fixture_ledger_builder.dart';

class EmiReminder {
  const EmiReminder(this.when, this.count, this.paisa);

  final DateTime when;
  final int count;
  final int paisa;

  String get message =>
      '$count ${count == 1 ? 'EMI' : 'EMIs'} due today · ${SpFormatters.formatPkr(paisa)}';

  static List<EmiReminder> forDataset(WorkspaceDataset dataset, DateTime now) {
    final firstMorning =
        DateTime(now.year, now.month, now.day + (now.hour >= 9 ? 1 : 0), 9);
    final counts = List<int>.filled(14, 0);
    final amounts = List<int>.filled(14, 0);
    final firstDay =
        DateTime.utc(firstMorning.year, firstMorning.month, firstMorning.day);
    for (final contract in dataset.activeContracts) {
      final due = contract.nextDueDate(now);
      if (due == null) continue;
      final day = DateTime.utc(due.year, due.month, due.day)
          .difference(firstDay)
          .inDays;
      if (day >= counts.length) continue;
      final index = day < 0 ? 0 : day;
      counts[index]++;
      final morning = DateTime(
          firstMorning.year, firstMorning.month, firstMorning.day + index, 9);
      amounts[index] += contract.amountDueNowPaisa(morning);
    }
    return [
      for (var i = 0; i < counts.length; i++)
        if (counts[i] > 0)
          EmiReminder(
              DateTime(firstMorning.year, firstMorning.month,
                  firstMorning.day + i, 9),
              counts[i],
              amounts[i]),
    ];
  }
}

abstract interface class EmiNotificationPort {
  Future<bool> requestPermission();
  Future<void> cancelAll();
  Future<void> schedule(int id, EmiReminder reminder);
}

class EmiReminders {
  EmiReminders(this.port);

  final EmiNotificationPort port;
  Future<void> _tail = Future.value();

  Future<bool> requestPermission() => port.requestPermission();

  Future<void> replace(List<EmiReminder> reminders) {
    final work = _tail.then((_) async {
      await port.cancelAll();
      for (final (id, reminder) in reminders.indexed) {
        await port.schedule(id, reminder);
      }
    });
    _tail = work.catchError((Object _) {});
    return work;
  }
}
// Authored by: Moazzam Samoo
