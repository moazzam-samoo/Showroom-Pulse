import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_firestore/showroom_firestore.dart';

import 'cloud_subscription.dart';
import 'cloud_sync_service.dart';
import 'payment_proof.dart';
import 'workspace_status.dart';

/// The online showroom's trial or plan (`subscriptions/<ws>`), for screen 5
/// and the banner. Read at start, every [every] and when Settings → Cloud
/// opens; the last one read is kept, so offline still shows it.
class CloudStatusService extends GetxService {
  CloudStatusService(
      {required this.read,
      this.readProof,
      this.workspaceStatus,
      this.every = const Duration(hours: 6),
      DateTime Function()? clock})
      : clock = clock ?? DateTime.now;

  /// `subscriptions/<ws>`, or null.
  final Future<Map<String, Object?>?> Function(String workspace) read;

  /// `payment_proofs/<ws>` (screen 3), or null; a failure keeps the last one.
  final Future<ProofState?> Function(String workspace)? readProof;

  /// Writes the payment state the phone shows when it changed (plan Task 1b).
  final WorkspaceStatus? workspaceStatus;
  final Duration? every;
  final DateTime Function() clock;

  static const cacheKey = 'cloud_subscription';

  final subscription = Rxn<CloudSubscription>();
  final offline = false.obs;

  /// This PC is signed out of its online account (signed out, or the login
  /// was removed online): the plan shown is the last one read.
  final signedOut = false.obs;
  final lastChecked = Rxn<DateTime>();

  Timer? _timer;

  int _generation = 0;
  String? _workspace;

  /// Today's status, or null when this PC is not online.
  CloudPlanStatus? get status => subscription.value?.statusOn(clock());

  @override
  void onInit() {
    super.onInit();
    final e = every;
    if (e != null) _timer = Timer.periodic(e, (_) => refresh());
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    final prefs = await SharedPreferences.getInstance();
    final ws = await CloudSyncService.connectedWorkspace();
    if (generation != _generation) return;
    if (ws != _workspace) {
      _workspace = ws;
      subscription.value = null;
      lastChecked.value = null;
    }
    // Ignore an older response after another refresh or a workspace change.
    Future<bool> stale() async => await CloudSyncService.connectedWorkspace() != ws || generation != _generation;
    if (ws == null) {
      subscription.value = null;
      offline.value = false;
      signedOut.value = false;
      return;
    }
    try {
      final d = await read(ws);
      final before = subscription.value?.proof;
      ProofState? proof = before;
      var proofRead = false;
      final rp = readProof;
      if (rp != null && d != null) {
        try {
          proof = await rp(ws);
          proofRead = true;
        } catch (e) {
          debugPrint('Payment proof not read: $e');
        }
      }
      if (await stale()) return;
      if (proofRead) await workspaceStatus?.proof(ws, proof);
      final updated = d == null ? null : CloudSubscription.fromDoc(d).withProof(proof);
      subscription.value = updated;
      offline.value = false;
      signedOut.value = false;
      lastChecked.value = clock();
      if (updated == null) {
        await prefs.remove(cacheKey);
      } else {
        await prefs.setString(cacheKey, jsonEncode({...updated.toJson(), 'workspace': ws}));
      }
    } catch (e) {
      debugPrint('Cloud subscription not read: $e');
      if (await stale()) return;
      signedOut.value = e is NotSignedInException;
      offline.value = !signedOut.value;
      final saved = prefs.getString(cacheKey);
      if (saved != null && subscription.value == null) {
        try {
          final cached = jsonDecode(saved);
          if (cached is Map<String, dynamic> && cached['workspace'] == ws) {
            subscription.value = CloudSubscription.fromJson(cached);
          }
        } on FormatException {
          debugPrint('The saved Cloud subscription could not be read.');
        }
      }
    }
  }

  /// Turn off Cloud: forgets the subscription on this PC.
  Future<void> forget() async {
    _generation++;
    _workspace = null;
    subscription.value = null;
    offline.value = false;
    signedOut.value = false;
    lastChecked.value = null;
    await (await SharedPreferences.getInstance()).remove(cacheKey);
  }
}
// Authored by: Moazzam Samoo
