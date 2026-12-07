import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_cache.dart';
import 'package:showroom_pulse_mobile/data/local_wipe.dart';
import 'package:showroom_pulse_mobile/data/pin_store.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('wipe_test');
    LocalWipe.steps.clear();
  });

  tearDown(() async {
    LocalWipe.steps.clear();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('removes cache file, cache key, PIN, session, read marks, reminders and the PDF folder', () async {
    final keys = MemoryCacheKeyStore();
    final cache = RecordCache(File('${dir.path}/records.bin'), keys);
    await cache.save(const CacheSnapshot(
        workspace: 'ws-1', appliedSeq: 1, heartbeat: Heartbeat(), records: {}));
    expect(await File('${dir.path}/records.bin').exists(), isTrue);
    expect(await keys.read(), isNotNull);

    final pin = PinStore.memory();
    await pin.save('4821');
    final sessions = SessionStore.memory();
    await sessions.setSession(const SavedSession(ws: 'ws-1', showroom: 'Parity Motors', phoneName: 'SM-A175F'));
    await sessions.setPendingRelease('ws-1');
    final pdfs = await Directory('${dir.path}/pdfs').create();
    await File('${pdfs.path}/statement.pdf').writeAsString('pdf');
    var readMarks = 0, reminders = 0;

    final data = LocalData(
      cache: cache,
      pin: pin,
      sessions: sessions,
      pdfDir: pdfs,
      extras: [() async => readMarks++, () async => reminders++],
    );
    await data.wipe();

    expect(await File('${dir.path}/records.bin').exists(), isFalse);
    expect(await keys.read(), isNull);
    expect(await pin.isSet, isFalse);
    expect(sessions.session, isNull);
    expect(sessions.pendingRelease, 'ws-1', reason: 'the slot still to release survives the wipe');
    expect(await pdfs.exists(), isFalse);
    expect((readMarks, reminders), (1, 1));
  });

  test('all() raises the generation, then runs the steps in order with the end', () async {
    final before = LocalWipe.generation;
    final seen = <String>[];
    LocalWipe.steps
      ..add((end) async => seen.add('close ${LocalWipe.generation - before} $end'))
      ..add((end) async => seen.add('data'));
    await LocalWipe.all(end: WipeEnd.removed);
    expect(seen, ['close 1 WipeEnd.removed', 'data']);
  });

  test('one failing step does not stop the others', () async {
    final seen = <String>[];
    LocalWipe.steps
      ..add((_) async => throw StateError('route gone'))
      ..add((_) async => seen.add('data'));
    await LocalWipe.all(end: WipeEnd.signedOut);
    expect(seen, ['data']);
  });
}
// Authored by: Moazzam Samoo
