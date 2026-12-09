import 'package:showroom_sync/showroom_sync.dart';

const workspace = 'ws-1';

var _n = 0;

/// A `RecordPayment` command for [contract], as a device would create it.
SyncCommand payment(String contract, int amountPaisa,
        {String branch = 'SDR', String device = 'PC-A', String? uid}) =>
    SyncCommand(
      uid: uid ?? 'cmd-${++_n}',
      type: 'RecordPayment',
      schemaVersion: 1,
      branchId: branch,
      deviceId: device,
      payload: {'contract': contract, 'amountPaisa': amountPaisa},
      clientTime: DateTime.utc(2026, 12, 4, 10, _n % 60),
    );

/// The branch PC's local view of contracts: remaining balance in paisa.
/// Applies `RecordPayment` with the same checks the app makes (> 0, not
/// more than the balance) and returns the records to publish.
class ContractBook {
  ContractBook(this.remaining);
  final Map<String, int> remaining;

  CommandOutcome handle(SyncCommand c) {
    if (c.type != 'RecordPayment') return CommandOutcome.rejected('unknownCommand');
    final contract = c.payload['contract'] as String;
    final amount = c.payload['amountPaisa'] as int;
    final left = remaining[contract];
    if (left == null) return CommandOutcome.rejected('contractNotFound');
    if (amount <= 0) return CommandOutcome.rejected('amountNotPositive');
    if (amount > left) return CommandOutcome.rejected('overpayment');
    remaining[contract] = left - amount;
    return CommandOutcome.applied([
      SyncRecord(type: 'payment', uid: c.uid, branchId: c.branchId, data: {
        'contract': contract,
        'amountPaisa': amount,
      }),
      SyncRecord(type: 'contract', uid: contract, branchId: c.branchId, data: {
        'remainingPaisa': left - amount,
      }),
    ]);
  }
}

/// What a pulling device has applied locally, keyed by `type_uid`.
class Replica {
  final records = <String, SyncRecord>{};
  var applyCalls = 0;

  Future<void> apply(List<SyncRecord> page) async {
    applyCalls++;
    for (final r in page) {
      records[r.key] = r;
    }
  }

  List<SyncRecord> ofType(String type) =>
      records.values.where((r) => r.type == type).toList();
}
// Authored by: Moazzam Samoo
