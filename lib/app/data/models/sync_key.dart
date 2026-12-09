import 'dart:math';

import 'package:isar_community/isar.dart';

/// Ids for sync (R0.2). The Isar `id` is local to one PC; [SyncKeyed.uid]
/// is the same on every device, so the cloud and the phone use it.
abstract final class SyncKeys {
  /// The branch new records belong to: the main branch uid from
  /// `AppSettings.mainBranchUid`, set at startup by `SyncKeyRepair`.
  static String branchId = '';

  static final _random = Random.secure();

  /// A random UUID v4, e.g. `3f2b6c1e-9a4d-4e7b-8c21-5d0f6a9b1e44`.
  static String newUid() {
    final b = List<int>.generate(16, (_) => 0);
    for (var i = 0; i < 16; i += 4) {
      final n = _random.nextInt(1 << 32);
      b[i] = n >> 24 & 0xff;
      b[i + 1] = n >> 16 & 0xff;
      b[i + 2] = n >> 8 & 0xff;
      b[i + 3] = n & 0xff;
    }
    b[6] = (b[6] & 0x0f) | 0x40; // version 4
    b[8] = (b[8] & 0x3f) | 0x80; // RFC 4122 variant
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }
}

/// Added to every synced collection (all except `User`, which stays on the PC).
/// A new object gets a fresh [uid] and the current main branch; Isar then
/// overwrites both with the stored values when a saved row is read. Rows
/// saved before R0.2 read back empty and are filled by `SyncKeyRepair`.
mixin SyncKeyed {
  @Index(type: IndexType.hash)
  String uid = SyncKeys.newUid();

  String branchId = SyncKeys.branchId;
}

/// Backup helpers. A backup without these keys (made before R0.2) leaves
/// them empty, so the startup repair fills them for the restored database.
extension SyncKeyJson on SyncKeyed {
  Map<String, String> get syncKeyJson => {'uid': uid, 'branchId': branchId};

  void readSyncKey(Map<String, dynamic> json) {
    uid = json['uid'] as String? ?? '';
    branchId = json['branchId'] as String? ?? '';
  }
}
// Authored by: Moazzam Samoo
