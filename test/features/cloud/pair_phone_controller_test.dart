import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/cloud/domain/phone_pairing.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/pair_phone_controller.dart';

/// `pairings/` and `members/` in memory, as the rules allow them.
class MemoryPairings implements PairingStore {
  final pairings = <String, Map<String, Object?>>{};
  final members = <String, Map<String, PairedPhone>>{};

  /// Codes other showrooms are using.
  final taken = <String>{};
  Object? fail;

  /// What the phone does: asks on a waiting code.
  bool request(String code, String uid, String name, {String? phoneId}) {
    final p = pairings[code];
    if (p == null || p['status'] != 'waiting') return false;
    pairings[code] = {
      ...p,
      'status': 'requested',
      'phoneUid': uid,
      'phoneName': name,
      if (phoneId != null) 'phoneId': phoneId,
    };
    return true;
  }

  @override
  Future<bool> create(String code, {required String workspace, required String showroom}) async {
    if (fail != null) throw fail!;
    if (taken.contains(code) || pairings.containsKey(code)) return false;
    pairings[code] = {'ws': workspace, 'showroom': showroom, 'status': 'waiting'};
    return true;
  }

  @override
  Future<PairingState?> read(String code) async {
    if (fail != null) throw fail!;
    final p = pairings[code];
    return p == null ? null : PairingState.fromDoc(p);
  }

  @override
  Future<void> allow(String code,
      {required String workspace,
      required String phoneUid,
      required String phoneName,
      String phoneId = '',
      List<String> replaces = const []}) async {
    final p = pairings[code]!;
    if (p['status'] != 'requested' || p['phoneUid'] != phoneUid) throw StateError('refused');
    if (phoneId != (p['phoneId'] ?? '')) throw StateError('refused: phoneId');
    for (final old in replaces) {
      final m = members[workspace]![old]!;
      if (!m.active) throw StateError('refused: already revoked');
      members[workspace]![old] = PairedPhone(uid: old, name: m.name, active: false, phoneId: m.phoneId);
    }
    (members[workspace] ??= {})[phoneUid] =
        PairedPhone(uid: phoneUid, name: phoneName, active: true, phoneId: phoneId);
    pairings[code] = {...p, 'status': 'paired'};
  }

  @override
  Future<void> deny(String code) async => pairings[code] = {...pairings[code]!, 'status': 'denied'};

  @override
  Future<void> remove(String code) async => pairings.remove(code);

  @override
  Future<List<PairedPhone>> phones(String workspace) async {
    if (fail != null) throw fail!;
    return (members[workspace] ?? {}).values.toList();
  }

  @override
  Future<void> revoke(String workspace, String uid) async {
    final p = members[workspace]![uid]!;
    members[workspace]![uid] = PairedPhone(uid: uid, name: p.name, active: false, phoneId: p.phoneId);
  }
}

/// Screen 4, Pair a phone (plan §4.6, W3).
void main() {
  late MemoryPairings store;
  late DateTime now;
  late int limit;
  late int paired;

  PairPhoneController make({Random? random}) => PairPhoneController(
        store: store,
        workspace: () async => 'ws-1',
        showroom: () => 'Ali Motors',
        phoneLimit: () async => limit,
        clock: () => now,
        pollEvery: null,
        random: random ?? Random(1),
        onPaired: () => paired++,
      );

  setUp(() {
    store = MemoryPairings();
    now = DateTime(2026, 12, 6, 10);
    limit = 1;
    paired = 0;
  });

  test('start: a new code for 10 minutes, shown as QR and digits', () async {
    final c = make();
    await c.start();
    expect(c.stage.value, PairStage.waiting);
    expect(c.code.value, matches(RegExp(r'^\d{6}$')));
    expect(c.qrText, 'showroompulse://pair?code=${c.code.value}');
    expect(store.pairings[c.code.value]!['ws'], 'ws-1');
    expect(c.secondsLeft.value, 600);
    expect(c.countdown, '10:00');
  });

  test('a code another showroom is using is skipped', () async {
    final first = PairingCode.next(Random(1));
    store.taken.add(first);
    final c = make(random: Random(1));
    await c.start();
    expect(c.code.value, isNot(first));
    expect(c.stage.value, PairStage.waiting);
  });

  test('the countdown runs out: expired, the code is removed, New code makes another', () async {
    final c = make();
    await c.start();
    final old = c.code.value;
    now = now.add(const Duration(minutes: 9, seconds: 59));
    c.tick();
    expect((c.stage.value, c.countdown), (PairStage.waiting, '0:01'));
    now = now.add(const Duration(seconds: 1));
    c.tick();
    await Future<void>.delayed(Duration.zero);
    expect(c.stage.value, PairStage.expired);
    expect(store.pairings.containsKey(old), isFalse);
    await c.newCode();
    expect(c.stage.value, PairStage.waiting);
    expect(c.code.value, isNot(old));
  });

  test('a phone asks: its name is shown; Allow pairs it', () async {
    final c = make();
    await c.start();
    store.request(c.code.value, 'phone-1', 'Pixel 7');
    await c.pollNow();
    expect((c.stage.value, c.phoneName.value), (PairStage.requested, 'Pixel 7'));
    await c.allow();
    expect(c.stage.value, PairStage.paired);
    expect(store.members['ws-1']!['phone-1']!.active, isTrue);
    expect(paired, 1);
  });

  test('a phone that is not the owner\'s: Deny, nothing is added', () async {
    final c = make();
    await c.start();
    store.request(c.code.value, 'stranger', 'Unknown phone');
    await c.pollNow();
    await c.deny();
    expect(c.stage.value, PairStage.denied);
    expect(store.members, isEmpty);
  });

  test('a phone that asked does not expire while the owner decides', () async {
    final c = make();
    await c.start();
    store.request(c.code.value, 'phone-1', 'Pixel 7');
    await c.pollNow();
    now = now.add(const Duration(minutes: 11));
    c.tick();
    expect(c.stage.value, PairStage.requested);
  });

  test('the plan\'s phones are all paired: says so, no code', () async {
    store.members['ws-1'] = {'p0': const PairedPhone(uid: 'p0', name: 'Old', active: true)};
    final c = make();
    await c.start();
    expect(c.stage.value, PairStage.full);
    expect(c.message.value, contains('1 phone'));
    expect(store.pairings, isEmpty);
  });

  test('reinstall replaces a known phone even when its slot fills the plan', () async {
    store.members['ws-1'] = {
      'old-auth': const PairedPhone(uid: 'old-auth', name: 'Owner phone', active: true, phoneId: 'same-phone'),
    };
    final c = make();
    await c.start();
    expect(c.stage.value, PairStage.waiting);
    expect(store.request(c.code.value, 'new-auth', 'Owner phone', phoneId: 'same-phone'), isTrue);
    await c.pollNow();
    await c.allow();
    expect(c.stage.value, PairStage.paired);
    expect(store.members['ws-1']!.values.where((p) => p.active).map((p) => p.uid), ['new-auth']);
  });

  test('a different phone cannot take an occupied slot even if the QR was issued earlier', () async {
    final c = make();
    await c.start();
    store.members['ws-1'] = {
      'old-auth': const PairedPhone(uid: 'old-auth', name: 'Owner phone', active: true, phoneId: 'same-phone'),
    };
    expect(store.request(c.code.value, 'new-auth', 'Owner phone', phoneId: 'different-phone'), isTrue);
    await c.pollNow();
    await c.allow();
    expect(c.stage.value, PairStage.full);
    expect(store.pairings[c.code.value]!['status'], 'denied');
    expect(store.members['ws-1']!.values.where((p) => p.active).map((p) => p.uid), ['old-auth']);
  });

  test('a revoked phone does not count', () async {
    store.members['ws-1'] = {'p0': const PairedPhone(uid: 'p0', name: 'Old', active: false)};
    final c = make();
    await c.start();
    expect(c.stage.value, PairStage.waiting);
  });

  test('closing the screen removes a code that was not used', () async {
    final c = make();
    await c.start();
    final code = c.code.value;
    await c.close();
    expect(store.pairings.containsKey(code), isFalse);
  });

  test('offline: a plain message and Try again', () async {
    store.fail = const SocketException('down');
    final c = make();
    await c.start();
    expect(c.stage.value, PairStage.error);
    expect(c.message.value, contains('internet'));
    store.fail = null;
    await c.start();
    expect(c.stage.value, PairStage.waiting);
  });
}
// Authored by: Moazzam Samoo
