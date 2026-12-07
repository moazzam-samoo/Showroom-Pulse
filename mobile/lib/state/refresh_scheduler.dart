import 'dart:async';

import 'package:flutter/foundation.dart';

/// Keeps the phone up to date while the app is open (no background work in
/// R1): every [every] a cheap [hasNews] check (one read), and a full
/// [refresh] only when the PC sent something. One at a time: a check while
/// one runs is dropped, not queued.
class RefreshScheduler {
  RefreshScheduler({
    required this.hasNews,
    required this.refresh,
    required this.active,
    this.every = const Duration(seconds: 30),
    Timer Function(Duration, void Function(Timer))? periodic,
  }) : _periodic = periodic ?? Timer.periodic;

  final Future<bool> Function() hasNews;
  final Future<void> Function() refresh;

  /// Unlocked owner session with a showroom: else nothing is read.
  final bool Function() active;
  final Duration every;
  final Timer Function(Duration, void Function(Timer)) _periodic;

  Timer? timer;
  bool _busy = false;

  /// The app is in the foreground.
  void start() {
    timer ??= _periodic(every, (_) => check());
  }

  /// The app went to the background (or the session ended).
  void stop() {
    timer?.cancel();
    timer = null;
  }

  /// One check now (timer, resume, unlock).
  Future<void> check() async {
    if (_busy || !active()) return;
    _busy = true;
    try {
      if (await hasNews()) await refresh();
    } catch (e) {
      debugPrint('Auto refresh: $e');
    } finally {
      _busy = false;
    }
  }
}
// Authored by: Moazzam Samoo
