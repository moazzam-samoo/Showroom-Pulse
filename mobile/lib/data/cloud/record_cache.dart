import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:showroom_sync/showroom_sync.dart';

import '../workspace_source.dart';

/// Where the cache key lives.
abstract interface class CacheKeyStore {
  Future<List<int>?> read();
  Future<void> write(List<int> key);
  Future<void> delete();
}

/// The key in Android's Keystore-backed secure storage (not backed up).
class SecureCacheKeyStore implements CacheKeyStore {
  SecureCacheKeyStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  static const _name = 'records_cache_key';

  @override
  Future<List<int>?> read() async {
    final text = await _storage.read(key: _name);
    return text == null ? null : base64Decode(text);
  }

  @override
  Future<void> write(List<int> key) => _storage.write(key: _name, value: base64Encode(key));

  @override
  Future<void> delete() => _storage.delete(key: _name);
}

/// A key kept in memory (tests).
class MemoryCacheKeyStore implements CacheKeyStore {
  List<int>? _key;
  @override
  Future<List<int>?> read() async => _key;
  @override
  Future<void> write(List<int> key) async => _key = List.of(key);
  @override
  Future<void> delete() async => _key = null;
}

/// The last complete copy on the phone: slim records (§E), up to
/// [appliedSeq], with the heartbeat and subscription read with it.
class CacheSnapshot {
  static const currentSchemaVersion = 2;

  const CacheSnapshot({
    required this.workspace,
    required this.appliedSeq,
    required this.heartbeat,
    required this.records,
    this.subscription,
    this.behindSince,
    this.schemaVersion = currentSchemaVersion,
  });

  final int schemaVersion;
  final String workspace;
  final int appliedSeq;
  final Heartbeat heartbeat;
  final Map<String, Object?>? subscription;

  /// Slim records by key (`type_uid`).
  final Map<String, SyncRecord> records;

  /// When the phone first saw the PC's upload not finished (for the 15-minute
  /// stuck alert); null while uploads finish.
  final DateTime? behindSince;

  Map<String, Object?> toJson() => {
        'schemaVersion': schemaVersion,
        'workspace': workspace,
        'appliedSeq': appliedSeq,
        'heartbeat': heartbeat.toJson(),
        'subscription': subscription,
        'behindSince': behindSince?.toIso8601String(),
        'records': [
          for (final r in records.values) {'type': r.type, 'uid': r.uid, 'branchId': r.branchId, 'data': r.data},
        ],
      };

  static CacheSnapshot fromJson(Map<String, Object?> j) => CacheSnapshot(
        schemaVersion: j['schemaVersion'] as int? ?? 1,
        workspace: j['workspace'] as String,
        appliedSeq: j['appliedSeq'] as int,
        heartbeat: Heartbeat.fromJson((j['heartbeat'] as Map).cast<String, Object?>()),
        subscription: (j['subscription'] as Map?)?.cast<String, Object?>(),
        behindSince: j['behindSince'] == null ? null : DateTime.parse(j['behindSince'] as String),
        records: {
          for (final r in (j['records'] as List).cast<Map>())
            '${r['type']}_${r['uid']}': SyncRecord(
              type: r['type'] as String,
              uid: r['uid'] as String,
              branchId: r['branchId'] as String,
              data: (r['data'] as Map).cast<String, Object?>(),
            ),
        },
      );
}

/// The cache file, AES-GCM encrypted with a random 256-bit key from
/// [CacheKeyStore]. A key that cannot be read, or a file that does not
/// decrypt, deletes the cache (it is pulled again). Saving writes a temp
/// file and renames it, so a cut keeps the old copy.
class RecordCache {
  RecordCache(this.file, this.keys, {Future<void> Function()? beforeRename}) : _beforeRename = beforeRename;

  final File file;
  final CacheKeyStore keys;
  final Future<void> Function()? _beforeRename;
  static final _aes = AesGcm.with256bits();

  /// Firestore timestamps arrive as [DateTime] (subscription `syncUntil`,
  /// record fields); JSON has no date, so they are saved tagged.
  static const _dateTag = r'$date';

  static Object? _encode(Object? v) =>
      v is DateTime ? {_dateTag: v.toUtc().toIso8601String()} : throw JsonUnsupportedObjectError(v);

  static Object? _revive(Object? v) => switch (v) {
        Map m when m.length == 1 && m[_dateTag] is String => DateTime.parse(m[_dateTag] as String),
        Map m => {for (final e in m.entries) e.key: _revive(e.value)},
        List l => [for (final e in l) _revive(e)],
        _ => v,
      };

  Future<CacheSnapshot?> load() async {
    if (!await file.exists()) return null;
    final key = await keys.read();
    if (key == null || key.length != 32) {
      await _drop();
      return null;
    }
    try {
      final bytes = await file.readAsBytes();
      final box = SecretBox.fromConcatenation(bytes, nonceLength: 12, macLength: 16);
      final clear = await _aes.decrypt(box, secretKey: SecretKey(key));
      return CacheSnapshot.fromJson((_revive(jsonDecode(utf8.decode(clear))) as Map).cast<String, Object?>());
    } catch (_) {
      await _drop();
      return null;
    }
  }

  Future<void> save(CacheSnapshot snapshot) async {
    var key = await keys.read();
    if (key == null || key.length != 32) {
      final random = Random.secure();
      key = List<int>.generate(32, (_) => random.nextInt(256));
      await keys.write(key);
    }
    final box = await _aes.encrypt(utf8.encode(jsonEncode(snapshot.toJson(), toEncodable: _encode)), secretKey: SecretKey(key));
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(box.concatenation(), flush: true);
    await _beforeRename?.call();
    await temp.rename(file.path);
  }

  /// Deletes the file and the key (LocalWipe).
  Future<void> clear() async {
    await _drop();
    await keys.delete();
  }

  Future<void> _drop() async {
    for (final f in [file, File('${file.path}.tmp')]) {
      if (await f.exists()) await f.delete();
    }
  }
}
// Authored by: Moazzam Samoo
