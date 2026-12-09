import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_account.dart';

/// While a Go Online request waits for approval, asks Firebase now and
/// then in the background ([check] = `CloudAccount.status`), so the
/// approval or rejection is noticed and notified with the wizard closed
/// (`CloudAccount.onDecision`). Does nothing otherwise.
class CloudApprovalWatcher extends GetxService {
  CloudApprovalWatcher({required this.check, this.every = const Duration(minutes: 2)});

  final Future<void> Function() check;

  /// Null: no timer (tests call [tick]).
  final Duration? every;
  Timer? _timer;
  bool _running = false;

  @override
  void onInit() {
    super.onInit();
    final e = every;
    if (e != null) _timer = Timer.periodic(e, (_) => tick());
  }

  Future<void> tick() async {
    if (_running) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(CloudAccount.lastStepKey) != GoOnlineStep.waitingApproval.name) return;
    _running = true;
    try {
      await check();
    } catch (e) {
      debugPrint('Approval check failed (tried again later): $e');
    } finally {
      _running = false;
    }
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }
}
// Authored by: Moazzam Samoo
