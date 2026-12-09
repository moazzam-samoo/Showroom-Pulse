import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../domain/phone_pairing.dart';

enum PairStage { creating, waiting, requested, paired, denied, expired, full, error }

/// Screen 4, Pair a phone (plan §4.6, W3): a one-time code shown as a QR
/// and 6 digits for 10 minutes; a phone asks on it; the owner allows it.
class PairPhoneController extends GetxController {
  PairPhoneController({
    required this.store,
    required this.workspace,
    required this.showroom,
    required this.phoneLimit,
    DateTime Function()? clock,
    this.pollEvery = const Duration(seconds: 3),
    Random? random,
    this.onPaired,
  })  : clock = clock ?? DateTime.now,
        random = random ?? Random.secure();

  final PairingStore store;
  final Future<String?> Function() workspace;
  final String Function() showroom;

  /// Phones the plan allows (1 on the trial).
  final Future<int> Function() phoneLimit;
  final DateTime Function() clock;

  /// Null: no timers (tests call [tick] and [pollNow]).
  final Duration? pollEvery;
  final Random random;
  final void Function()? onPaired;

  final stage = PairStage.creating.obs;
  final code = ''.obs;
  final secondsLeft = 0.obs;
  final phoneName = ''.obs;
  final message = ''.obs;
  final busy = false.obs;

  DateTime? _expiresAt;
  String _phoneUid = '';
  String _phoneId = '';
  String? _ws;
  Timer? _ticker;
  Timer? _poller;

  String get qrText => PairingCode.qrText(code.value);

  String get countdown {
    final s = secondsLeft.value;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  void onClose() {
    close();
    super.onClose();
  }

  /// A full plan can still issue a code to replace a recognized phone.
  Future<void> start() async {
    stage.value = PairStage.creating;
    message.value = '';
    try {
      final ws = _ws = await workspace();
      if (ws == null) return _fail('This PC is not online. Open Settings → Cloud.');
      final limit = await phoneLimit();
      final active = (await store.phones(ws)).where((p) => p.active).toList();
      if (limit <= 0 ||
          (active.length >= limit && !active.any((p) => p.phoneId.isNotEmpty))) {
        return _showFull(limit);
      }
      await newCode();
    } catch (e) {
      _error(e);
    }
  }

  Future<void> newCode() async {
    final ws = _ws;
    if (ws == null) return start();
    _stopTimers();
    await _removeUnused();
    stage.value = PairStage.creating;
    message.value = '';
    phoneName.value = '';
    try {
      for (var attempt = 0; attempt < 5; attempt++) {
        final next = PairingCode.next(random);
        if (await store.create(next, workspace: ws, showroom: showroom())) {
          code.value = next;
          _expiresAt = clock().add(PairingCode.life);
          stage.value = PairStage.waiting;
          tick();
          final every = pollEvery;
          if (every != null) {
            _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
            _poller = Timer.periodic(every, (_) => pollNow());
          }
          return;
        }
      }
      _fail('No code could be made. Try again.');
    } catch (e) {
      _error(e);
    }
  }

  /// The countdown; a code nobody asked on ends after 10 minutes.
  void tick() {
    final end = _expiresAt;
    if (end == null) return;
    final left = end.difference(clock()).inSeconds;
    secondsLeft.value = left.clamp(0, PairingCode.life.inSeconds);
    if (left <= 0 && stage.value == PairStage.waiting) {
      stage.value = PairStage.expired;
      _stopTimers();
      _removeUnused();
    }
  }

  /// Has a phone asked on the code?
  Future<void> pollNow() async {
    if (stage.value != PairStage.waiting || code.value.isEmpty) return;
    try {
      final p = await store.read(code.value);
      if (p == null) {
        stage.value = PairStage.expired;
        _stopTimers();
      } else if (p.status == PairingStatus.requested && stage.value == PairStage.waiting) {
        _phoneUid = p.phoneUid;
        _phoneId = p.phoneId;
        phoneName.value = p.phoneName.isEmpty ? 'A phone' : p.phoneName;
        stage.value = PairStage.requested;
        _ticker?.cancel();
      }
    } catch (e) {
      debugPrint('Pairing not read: $e');
    }
  }

  Future<void> allow() async {
    final ws = _ws;
    if (ws == null || stage.value != PairStage.requested || busy.value) return;
    busy.value = true;
    try {
      final limit = await phoneLimit();
      final active = (await store.phones(ws)).where((p) => p.active).toList();
      final replaces = _phoneId.isEmpty
          ? const <String>[]
          : [
              for (final p in active)
                if (p.phoneId == _phoneId && p.uid != _phoneUid) p.uid
            ];
      final added = active.any((p) => p.uid == _phoneUid) ? 0 : 1;
      if (active.length - replaces.length + added > limit) {
        await store.deny(code.value);
        return _showFull(limit);
      }
      await store.allow(code.value,
          workspace: ws, phoneUid: _phoneUid, phoneName: phoneName.value, phoneId: _phoneId, replaces: replaces);
      stage.value = PairStage.paired;
      _stopTimers();
      onPaired?.call();
    } catch (e) {
      _error(e);
    } finally {
      busy.value = false;
    }
  }

  Future<void> deny() async {
    if (stage.value != PairStage.requested || busy.value) return;
    busy.value = true;
    try {
      await store.deny(code.value);
      stage.value = PairStage.denied;
      _stopTimers();
    } catch (e) {
      _error(e);
    } finally {
      busy.value = false;
    }
  }

  /// The screen closes: a code that was not used is removed.
  Future<void> close() async {
    _stopTimers();
    await _removeUnused();
  }

  Future<void> _removeUnused() async {
    final c = code.value;
    if (c.isEmpty || stage.value == PairStage.paired) return;
    try {
      await store.remove(c);
    } catch (e) {
      debugPrint('Pairing not removed: $e');
    }
  }

  void _stopTimers() {
    _ticker?.cancel();
    _poller?.cancel();
    _ticker = _poller = null;
  }

  void _fail(String words) {
    stage.value = PairStage.error;
    message.value = words;
  }

  void _showFull(int limit) {
    _stopTimers();
    stage.value = PairStage.full;
    message.value = limit <= 0
        ? 'Your current plan does not include phone access.'
        : 'Your plan allows $limit ${limit == 1 ? 'phone and its slot is' : 'phones and all slots are'} in use. '
            'Revoke a phone in Settings → Cloud, or choose a plan with more phones.';
  }

  void _error(Object e) {
    debugPrint('Pair a phone: $e');
    _fail(e is SocketException || e is TimeoutException
        ? 'No internet. Pairing needs this PC to be online; try again.'
        : 'Pairing did not work. Try again.');
  }
}
// Authored by: Moazzam Samoo
