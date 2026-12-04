import 'model.dart';

/// The device's queue of commands not yet sent. In the app it is an Isar
/// collection written in the same transaction as the change itself.
abstract interface class Outbox {
  Future<void> add(SyncCommand command);

  /// Unsent commands, oldest first.
  Future<List<SyncCommand>> pending();

  Future<void> markSent(String uid);
}

/// Where the device's pull stopped: the last `changeSeq` it applied.
abstract interface class SyncCursor {
  Future<int> read();
  Future<void> write(int seq);
}

class MemoryOutbox implements Outbox {
  final _items = <SyncCommand>[];

  @override
  Future<void> add(SyncCommand command) async => _items.add(command);

  @override
  Future<List<SyncCommand>> pending() async => List.of(_items);

  @override
  Future<void> markSent(String uid) async => _items.removeWhere((c) => c.uid == uid);
}

class MemoryCursor implements SyncCursor {
  int _seq = 0;

  @override
  Future<int> read() async => _seq;

  @override
  Future<void> write(int seq) async => _seq = seq;
}
// Authored by: Moazzam Samoo
