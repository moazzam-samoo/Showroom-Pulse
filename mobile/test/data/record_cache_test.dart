import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_cache.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_sync/showroom_sync.dart';

import 'record_samples.dart';

/// Plan §E: the cache is encrypted, a lost key deletes it, a cut mid-write
/// keeps the old copy.
void main() {
  late Directory dir;
  late File file;
  late MemoryCacheKeyStore keys;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sp_cache_');
    file = File('${dir.path}/records.cache');
    keys = MemoryCacheKeyStore();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  CacheSnapshot snapshot(int seq, {String showroom = 'Parity Motors'}) {
    final s = RecordSamples.settings();
    final settings = SyncRecord(
        type: s.type, uid: s.uid, branchId: s.branchId, data: {...s.data, 'showroomName': showroom}, seq: seq);
    return CacheSnapshot(
      workspace: 'ws-1',
      appliedSeq: seq,
      heartbeat: Heartbeat(pcSeenAt: DateTime(2026, 12, 10, 17), pcCloudOn: true, publishedSeq: seq),
      subscription: const {'planName': 'Pro'},
      records: {settings.key: settings},
    );
  }

  test('saves and loads the same snapshot', () async {
    final cache = RecordCache(file, keys);
    await cache.save(snapshot(7));
    final back = (await RecordCache(file, keys).load())!;
    expect(back.workspace, 'ws-1');
    expect(back.appliedSeq, 7);
    expect(back.heartbeat.pcSeenAt, DateTime(2026, 12, 10, 17));
    expect(back.heartbeat.publishedSeq, 7);
    expect(back.subscription, {'planName': 'Pro'});
    expect(back.records.values.single.data['showroomName'], 'Parity Motors');
  });

  test('Firestore timestamps (DateTime) in the subscription and records are saved and come back', () async {
    final s = RecordSamples.settings();
    final at = DateTime.utc(2027, 12, 1, 19);
    final rec = SyncRecord(
        type: s.type, uid: s.uid, branchId: s.branchId, data: {...s.data, 'updatedAt': at}, seq: 3);
    await RecordCache(file, keys).save(CacheSnapshot(
      workspace: 'ws-1',
      appliedSeq: 3,
      heartbeat: Heartbeat(pcSeenAt: DateTime(2026, 12, 10, 17), pcCloudOn: true, publishedSeq: 3),
      subscription: {
        'planName': 'Max',
        'syncUntil': at,
        'history': [
          {'at': at}
        ],
      },
      records: {rec.key: rec},
    ));
    final back = (await RecordCache(file, keys).load())!;
    expect(back.subscription!['syncUntil'], at);
    expect(((back.subscription!['history'] as List).single as Map)['at'], at);
    expect(back.records.values.single.data['updatedAt'], at);
  });

    test('the file on disk is not readable JSON', () async {
    await RecordCache(file, keys).save(snapshot(7));
    final bytes = file.readAsBytesSync();
    final text = utf8.decode(bytes, allowMalformed: true);
    expect(text, isNot(contains('Parity Motors')));
    expect(text, isNot(contains('showroomName')));
    expect(() => jsonDecode(text), throwsFormatException);
  });

  test('a lost key deletes the cache', () async {
    await RecordCache(file, keys).save(snapshot(7));
    await keys.delete();
    expect(await RecordCache(file, keys).load(), isNull);
    expect(file.existsSync(), isFalse);
  });

  test('a damaged file or a key from another install deletes the cache', () async {
    await RecordCache(file, keys).save(snapshot(7));
    await keys.write(List<int>.filled(32, 7));
    expect(await RecordCache(file, keys).load(), isNull);
    expect(file.existsSync(), isFalse);
  });

  test('a cut mid-write keeps the old cache', () async {
    await RecordCache(file, keys).save(snapshot(7, showroom: 'Old copy'));
    final cut = RecordCache(file, keys, beforeRename: () async => throw const FileSystemException('power cut'));
    await expectLater(cut.save(snapshot(8, showroom: 'New copy')), throwsA(isA<FileSystemException>()));
    final back = (await RecordCache(file, keys).load())!;
    expect(back.appliedSeq, 7);
    expect(back.records.values.single.data['showroomName'], 'Old copy');
  });

  test('clear deletes the file and the key', () async {
    final cache = RecordCache(file, keys);
    await cache.save(snapshot(7));
    await cache.clear();
    expect(file.existsSync(), isFalse);
    expect(await keys.read(), isNull);
    expect(await cache.load(), isNull);
  });
}
// Authored by: Moazzam Samoo
