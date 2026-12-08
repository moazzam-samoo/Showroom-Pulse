import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/cloud_workspace_source.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_cache.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:showroom_sync/showroom_sync.dart';

import 'record_samples.dart';

/// Plan §A: the phone applies only complete copies of the PC's data.
void main() {
  const ws = 'ws-1';
  const uid = 'phone-1';

  late Directory dir;
  late _Cloud cloud;
  late RecordCache cache;
  late _Clock clock;
  late List<Duration> waits;
  late int generation;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sp_source_');
    cloud = _Cloud();
    cache = RecordCache(File('${dir.path}/records.cache'), MemoryCacheKeyStore());
    clock = _Clock(DateTime(2026, 12, 10, 18));
    waits = [];
    generation = 0;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  CloudWorkspaceSource source() => CloudWorkspaceSource(
        workspace: ws,
        uid: uid,
        store: cloud.store,
        readDoc: cloud.read,
        cache: cache,
        clock: clock,
        wait: (d) async => waits.add(d),
        generation: () => generation,
      );

  Future<void> publishBikes(int from, int count, {bool complete = true}) async {
    await cloud.publish([for (var i = from; i < from + count; i++) RecordSamples.bike('bike-$i')]);
    if (complete) cloud.publishedSeq = await cloud.store.changeSeq(ws);
  }

  test('first pull fills the cache', () async {
    await cloud.publish([RecordSamples.settings()]);
    await publishBikes(0, 3);

    final load = await source().refresh();

    expect(load, isA<Loaded>());
    final loaded = load as Loaded;
    expect(loaded.dataset.bikes, hasLength(3));
    expect(loaded.dataset.showroomName, 'Parity Motors');
    expect(loaded.heartbeat.publishedSeq, 4);
    final saved = (await cache.load())!;
    expect(saved.appliedSeq, 4);
    expect(saved.records, hasLength(4));
    expect((await source().cached())!.bikes, hasLength(3));
  });

  test('decrypting the stored pull reveals only the allowed owner fields', () async {
    await cloud.publish([
      RecordSamples.rec('customer', 'buyer', {
        'fullName': 'Fixture buyer', 'phoneNumber': '03001234567',
        'cnicNumber': '35202-1234567-1', 'fatherName': 'Hidden father',
        'address': 'Hidden address', 'alternativePhone': 'Hidden number',
        'notes': 'Hidden note',
      }),
      RecordSamples.rec('bike', 'bike', {
        ...RecordSamples.bike('bike').data,
        'purchaserPhone': 'Hidden seller', 'notes': 'Hidden vehicle note',
      }),
      RecordSamples.rec('witness', 'witness', {'fullName': 'Hidden witness'}),
      RecordSamples.rec('supplier', 'supplier', {'name': 'Hidden supplier'}),
      RecordSamples.rec('batch', 'batch', {'billImageFilename': 'Hidden bill'}),
      RecordSamples.rec('taxConfig', 'tax', {'enabled': true, 'strn': 'Hidden STRN'}),
    ]);
    cloud.publishedSeq = await cloud.store.changeSeq(ws);
    expect(await source().refresh(), isA<Loaded>());

    final snapshot = (await cache.load())!;
    final plain = jsonEncode(snapshot.toJson());
    expect(snapshot.records.values.map((record) => record.type).toSet(),
        {'bike', 'customer', 'taxConfig'});
    expect(plain, contains('Fixture buyer'));
    expect(plain, contains('03001234567'));
    expect(plain, isNot(contains('35202-1234567-1')));
    expect(plain, isNot(contains('Hidden')));
    final encrypted = File('${dir.path}/records.cache').readAsBytesSync();
    expect(utf8.decode(encrypted, allowMalformed: true),
        isNot(contains('Fixture buyer')));
  });

  test('pulls in pages and resumes after appliedSeq', () async {
    await publishBikes(0, 1200);
    final s = source();
    expect(await s.refresh(), isA<Loaded>());
    expect(cloud.pulledAfter, [0, 500, 1000]);

    await publishBikes(1200, 1);
    cloud.pulledAfter.clear();
    final load = await s.refresh() as Loaded;
    expect(cloud.pulledAfter, [1200]);
    expect(load.dataset.bikes, hasLength(1201));
  });

  test('publishedSeq == appliedSeq skips the records read', () async {
    await publishBikes(0, 3);
    final s = source();
    await s.refresh();
    cloud.pulledAfter.clear();
    final load = await s.refresh();
    expect(load, isA<Loaded>());
    expect(cloud.pulledAfter, isEmpty);
  });

  test('upgrades old cache with the original profit even if no records changed', () async {
    final sale = RecordSamples.investment('profit', type: 'bikeSale');
    final full = RecordSamples.rec('investment', sale.uid, {
      ...sale.data,
      'profitAmountPaisa': 12300,
    });
    await cloud.publish([full]);
    cloud.publishedSeq = await cloud.store.changeSeq(ws);
    final old = RecordSamples.rec('investment', sale.uid, {
      ...sale.data,
    }..remove('profitAmountPaisa'));
    final snapshot = CacheSnapshot(
      workspace: ws,
      appliedSeq: cloud.publishedSeq!,
      heartbeat: Heartbeat(publishedSeq: cloud.publishedSeq),
      records: {old.key: old},
    );
    await cache.save(CacheSnapshot.fromJson(snapshot.toJson()..remove('schemaVersion')));

    final s = source();
    expect(await s.hasNews(), isTrue);
    expect(await s.refresh(), isA<Loaded>());
    expect(cloud.pulledAfter, [0]);
    expect((await cache.load())!.records[old.key]!.data['profitAmountPaisa'], 12300);
    cloud.pulledAfter.clear();
    expect(await s.refresh(), isA<Loaded>());
    expect(cloud.pulledAfter, isEmpty);
  });

  test('a pull during a publish keeps the last complete copy', () async {
    await publishBikes(0, 3);
    final s = source();
    await s.refresh();

    // The PC is publishing: its changeSeq moves between the phone's two
    // workspace reads on every try.
    await publishBikes(3, 2);
    cloud.onWorkspaceRead = (n) async {
      if (n.isEven) await publishBikes(100 + n, 1, complete: false);
    };
    final load = await s.refresh();

    expect(load, isA<Incomplete>());
    expect((load as Incomplete).cached!.bikes, hasLength(3));
    expect(waits, isNotEmpty);
    expect(waits.every((d) => d == const Duration(seconds: 30)), isTrue);
    expect(waits.length, lessThanOrEqualTo(3));
    expect((await cache.load())!.appliedSeq, 3);
  });

  test('changeSeq ahead of publishedSeq is not applied', () async {
    await publishBikes(0, 3);
    await publishBikes(3, 2, complete: false); // changeSeq 5, publishedSeq 3
    cloud.publishedSeq = 3;
    final load = await source().refresh();
    expect(load, isA<Incomplete>());
    expect((load as Incomplete).cached, isNull);
    expect(await cache.load(), isNull);
  });

  test('a PC that stopped after chunk 1 is never applied', () async {
    await publishBikes(0, 3);
    final s = source();
    await s.refresh();
    // Chunk 1 of the next round, then the PC closed: changeSeq moved and
    // stays still, publishedSeq stayed.
    await publishBikes(3, 2, complete: false);
    for (var i = 0; i < 2; i++) {
      final load = await s.refresh();
      final shown = switch (load) {
        Loaded(:final dataset) => dataset,
        Incomplete(:final cached) => cached,
        _ => null,
      };
      expect(shown!.bikes, hasLength(3));
    }
    expect((await cache.load())!.appliedSeq, 3);
  });

  test('no publishedSeq and no pcSeenAt gives NeedsPcUpdate', () async {
    await publishBikes(0, 3, complete: false);
    cloud
      ..publishedSeq = null
      ..pcSeenAt = null;
    expect(await source().refresh(), isA<NeedsPcUpdate>());
    expect(cloud.pulledAfter, isEmpty);
  });

  test('pcSeenAt without publishedSeq gives WaitingFirstUpload', () async {
    await publishBikes(0, 3, complete: false);
    cloud.publishedSeq = null;
    expect(await source().refresh(), isA<WaitingFirstUpload>());
  });

  test('publishedSeq behind changeSeq for 15 minutes raises the stuck-upload alert', () async {
    await publishBikes(0, 3);
    final s = source();
    await s.refresh();
    await publishBikes(3, 2, complete: false);

    final first = await s.refresh() as Loaded;
    expect(first.uploadStuck, isFalse);
    clock.at = clock.at.add(const Duration(minutes: 14));
    expect((await s.refresh() as Loaded).uploadStuck, isFalse);
    clock.at = clock.at.add(const Duration(minutes: 2));
    expect((await s.refresh() as Loaded).uploadStuck, isTrue);

    cloud.publishedSeq = await cloud.store.changeSeq(ws);
    expect((await s.refresh() as Loaded).uploadStuck, isFalse);
  });

  test('offline with no cache returns Offline without data', () async {
    cloud.fail = const SyncNetworkException('no network');
    final load = await source().refresh();
    expect(load, isA<Offline>());
    expect((load as Offline).cached, isNull);
  });

  test('offline returns Offline with the cache', () async {
    await publishBikes(0, 3);
    final s = source();
    await s.refresh();
    cloud.fail = const SyncNetworkException('no network');
    final load = await s.refresh();
    expect(load, isA<Offline>());
    expect((load as Offline).cached!.bikes, hasLength(3));
  });

  test('5xx with no cache gives Failed without cache; with a cache, Failed with the cache', () async {
    cloud.fail = const SyncNetworkException.http('HTTP 503', 503);
    final none = await source().refresh();
    expect(none, isA<Failed>());
    expect((none as Failed).cached, isNull);

    cloud.fail = null;
    await publishBikes(0, 3);
    final s = source();
    await s.refresh();
    cloud.fail = const SyncNetworkException.http('HTTP 500', 500);
    final withCache = await s.refresh();
    expect(withCache, isA<Failed>());
    expect((withCache as Failed).cached!.bikes, hasLength(3));
  });

  test('member revoked gives Revoked', () async {
    await publishBikes(0, 3);
    cloud.member = {'status': 'revoked', 'role': 'ownerPhone'};
    expect(await source().refresh(), isA<Revoked>());
  });

  test('member missing gives Deleted', () async {
    await publishBikes(0, 3);
    cloud.member = null;
    expect(await source().refresh(), isA<Deleted>());
  });

  test('workspace doc missing gives Deleted', () async {
    cloud.workspaceGone = true;
    expect(await source().refresh(), isA<Deleted>());
  });

  test('subscription deleting gives Deleted', () async {
    await publishBikes(0, 3);
    cloud.subscription = {'deleting': true, 'planName': 'Pro'};
    expect(await source().refresh(), isA<Deleted>());
    cloud.subscription = {'deletedAt': '2026-12-09'};
    expect(await source().refresh(), isA<Deleted>());
  });

  test('a refresh that finishes after the session ended saves nothing', () async {
    await publishBikes(0, 3);
    final s = source();
    await s.refresh();
    final before = File('${dir.path}/records.cache').readAsBytesSync();

    await publishBikes(3, 2);
    cloud.onSubscriptionRead = () async => generation++; // the session ends mid-refresh
    final load = await s.refresh();

    expect(load, isA<Discarded>());
    expect(File('${dir.path}/records.cache').readAsBytesSync(), before);
  });

  test('a tombstone removes the row from the cache', () async {
    await publishBikes(0, 3);
    final s = source();
    await s.refresh();
    await cloud.publish([RecordSamples.rec('bike', 'bike-1', {}, deleted: true)]);
    cloud.publishedSeq = await cloud.store.changeSeq(ws);
    final load = await s.refresh() as Loaded;
    expect(load.dataset.bikes.map((b) => b.uid), ['bike-0', 'bike-2']);
    expect((await cache.load())!.records.keys, isNot(contains('bike_bike-1')));
  });

  group('hasNews: the auto refresh check (one read)', () {
    Future<CloudWorkspaceSource> synced() async {
      await publishBikes(0, 2);
      final s = source();
      expect(await s.refresh(), isA<Loaded>());
      cloud.reads.clear();
      return s;
    }

    test('nothing new: false, and only the workspace doc is read', () async {
      final s = await synced();
      expect(await s.hasNews(), isFalse);
      expect(cloud.reads, ['workspaces/ws-1']);
    });

    test('a new complete publish from the PC: true', () async {
      final s = await synced();
      await publishBikes(2, 1);
      expect(await s.hasNews(), isTrue);
    });

    test('a publish still in progress (changeSeq ahead, publishedSeq the same): false', () async {
      final s = await synced();
      await publishBikes(2, 1, complete: false);
      expect(await s.hasNews(), isFalse);
    });

    test('Cloud turned off on the PC or the payment state changed: true', () async {
      final s = await synced();
      cloud.pcCloudOn = false;
      expect(await s.hasNews(), isTrue);
      cloud.pcCloudOn = true;
      cloud.proofState = 'waiting';
      expect(await s.hasNews(), isTrue);
    });

    test('the PC heartbeat moved 5 minutes or more: true (the chip time stays fresh)', () async {
      final s = await synced();
      cloud.pcSeenAt = cloud.pcSeenAt!.add(const Duration(minutes: 4));
      expect(await s.hasNews(), isFalse);
      cloud.pcSeenAt = cloud.pcSeenAt!.add(const Duration(minutes: 1));
      expect(await s.hasNews(), isTrue);
    });

    test('no copy on the phone yet: true', () async {
      await publishBikes(0, 1);
      expect(await source().hasNews(), isTrue);
    });

    test('offline: false; refused (a revoked phone) or the workspace gone: true, so a refresh tells why',
        () async {
      final s = await synced();
      cloud.fail = const SyncNetworkException('no network');
      expect(await s.hasNews(), isFalse);
      cloud.fail = const PermissionDeniedException('read workspace');
      expect(await s.hasNews(), isTrue);
      cloud.fail = null;
      cloud.workspaceGone = true;
      expect(await s.hasNews(), isTrue);
    });

    test('Cloud turned off then back on without new records returns pcCloudOn true on refresh',
        () async {
      final s = await synced();

      cloud.pcCloudOn = false;
      expect(await s.hasNews(), isTrue);
      final offLoad = await s.refresh();
      expect(offLoad, isA<Loaded>());
      expect((offLoad as Loaded).heartbeat.pcCloudOn, isFalse);

      cloud.pcCloudOn = true;
      expect(await s.hasNews(), isTrue);
      final onLoad = await s.refresh();
      expect(onLoad, isA<Loaded>());
      expect((onLoad as Loaded).heartbeat.pcCloudOn, isTrue);
    });
  });

  test('the cache keeps slim records only', () async {
    await cloud.publish([RecordSamples.customer('customer-1')]);
    cloud.publishedSeq = await cloud.store.changeSeq(ws);
    await source().refresh();
    final saved = (await cache.load())!.records.values.single;
    expect(saved.data.containsKey('cnicNumber'), isFalse);
    expect(saved.data.containsKey('address'), isFalse);
  });
}

class _Clock implements AppClock {
  _Clock(this.at);
  DateTime at;
  @override
  DateTime now() => at;
  @override
  void serverDate(DateTime utc) {}
}

/// The cloud as the phone sees it: records in a [MemorySyncStore], the
/// member, workspace and subscription documents.
class _Cloud {
  final store = _CountingStore(MemorySyncStore());
  List<int> get pulledAfter => store.pulledAfter;

  int? publishedSeq = 0;
  DateTime? pcSeenAt = DateTime.utc(2026, 12, 10, 12, 55);
  Map<String, Object?>? member = {'status': 'active', 'role': 'ownerPhone', 'name': 'SM-A175F'};
  Map<String, Object?>? subscription = {'planName': 'Pro', 'paidUntil': '2027-01-31'};
  bool workspaceGone = false;
  bool pcCloudOn = true;
  String? proofState;
  final reads = <String>[];
  Exception? fail;
  int _workspaceReads = 0;
  Future<void> Function(int n)? onWorkspaceRead;
  Future<void> Function()? onSubscriptionRead;

  Future<void> publish(List<SyncRecord> records) async =>
      store.publish('ws-1', records, afterSeq: await store.changeSeq('ws-1'));

  Future<Map<String, Object?>?> read(String path) async {
    reads.add(path);
    if (fail != null) throw fail!;
    if (path == 'workspaces/ws-1/members/phone-1') return member;
    if (path == 'subscriptions/ws-1') {
      await onSubscriptionRead?.call();
      return subscription;
    }
    if (path == 'workspaces/ws-1') {
      if (workspaceGone) return null;
      final n = ++_workspaceReads;
      await onWorkspaceRead?.call(n);
      final doc = {
        'changeSeq': await store.changeSeq('ws-1'),
        if (publishedSeq != null) 'publishedSeq': publishedSeq,
        if (pcSeenAt != null) 'pcSeenAt': pcSeenAt,
        'pcCloudOn': pcCloudOn,
        if (proofState != null) 'proofState': proofState,
      };
      return doc;
    }
    throw StateError('unexpected read $path');
  }
}

class _CountingStore implements SyncStore {
  _CountingStore(this.inner);
  final MemorySyncStore inner;
  final pulledAfter = <int>[];

  @override
  Future<List<SyncRecord>> changesAfter(String workspace, int seq, {int limit = 500, Set<String>? branches}) {
    pulledAfter.add(seq);
    return inner.changesAfter(workspace, seq, limit: limit, branches: branches);
  }

  @override
  Future<int> changeSeq(String workspace) => inner.changeSeq(workspace);

  @override
  Future<int> publish(String workspace, List<SyncRecord> records, {required int afterSeq}) =>
      inner.publish(workspace, records, afterSeq: afterSeq);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}
// Authored by: Moazzam Samoo
