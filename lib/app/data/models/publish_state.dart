import 'package:isar_community/isar.dart';

part 'publish_state.g.dart';

/// Local to this PC, never synced and never in backups: what the publisher
/// last sent to the cloud. A restored database starts without it, and the
/// publisher then compares with the cloud itself.
@collection
class PublishState {
  Id id = 1;

  /// The workspace the state belongs to; a different one starts over.
  String workspace = '';

  /// The workspace `changeSeq` after this PC's last publish.
  int lastSeq = 0;
}

/// One record as last published: its key (`type_uid`) and content hash.
@collection
class PublishedRecord {
  PublishedRecord();

  PublishedRecord.of({
    required this.key,
    required this.type,
    required this.uid,
    required this.branchId,
    required this.hash,
    required this.deleted,
  }) : id = fastHash(key);

  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String key;
  late String type;
  late String uid;
  late String branchId;
  late String hash;
  bool deleted = false;

  /// FNV-1a 64-bit, the hash the Isar docs use for String ids.
  static int fastHash(String s) {
    var h = 0xcbf29ce484222325;
    var i = 0;
    while (i < s.length) {
      final c = s.codeUnitAt(i++);
      h ^= c >> 8;
      h *= 0x100000001b3;
      h ^= c & 0xFF;
      h *= 0x100000001b3;
    }
    return h;
  }
}
// Authored by: Moazzam Samoo
