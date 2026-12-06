import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_firestore/showroom_firestore.dart';

import 'cloud_subscription.dart';
import 'cloud_sync_service.dart';
import 'payment_proof.dart';

/// The online showroom's trial or plan (`subscriptions/<ws>`), for screen 5
/// and the banner. Read at start, every [every] and when Settings → Cloud
/// opens; the last one read is kept, so offline still shows it.
class CloudStatusService extends GetxService {
  CloudStatusService(
      {required this.read, this.readProof, this.every = const Duration(hours: 6), DateTime Function()? clock})
      : clock = clock ?? DateTime.now;

  /// `subscriptions/<ws>`, or null.
  final Future<Map<String, Object?>?> Function(String workspace) read;

  /// `payment_proofs/<ws>` (screen 3), or null; a failure keeps the last one.
  final Future<ProofState?> Function(String workspace)? readProof;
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

  /// Moves on at each forget(): a refresh started before it is dropped, so
  /// Turn off Cloud is never undone by a slow read that ends after it.
  int _generation = 0;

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
    final generation = _generation;
    final prefs = await SharedPreferences.getInstance();
    final ws = await CloudSyncService.connectedWorkspace();
    // Still the same online workspace, and not turned off meanwhile.
    Future<bool> stale() async => generation != _generation || await CloudSyncService.connectedWorkspace() != ws;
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
      final rp = readProof;
      if (rp != null && d != null) {
        try {
          proof = await rp(ws);
        } catch (e) {
          debugPrint('Payment proof not read: $e');
        }
      }
      if (await stale()) return;
      subscription.value = d == null ? null : CloudSubscription.fromDoc(d).withProof(proof);
      if (d == null) {
        await prefs.remove(cacheKey);
      } else {
        await prefs.setString(cacheKey, jsonEncode(subscription.value!.toJson()));
      }
      offline.value = false;
      signedOut.value = false;
      lastChecked.value = clock();
    } catch (e) {
      debugPrint('Cloud subscription not read: $e');
      if (await stale()) return;
      signedOut.value = e is NotSignedInException;
      offline.value = !signedOut.value;
      final saved = prefs.getString(cacheKey);
      if (saved != null && subscription.value == null) {
        subscription.value = CloudSubscription.fromJson((jsonDecode(saved) as Map).cast<String, Object?>());
      }
    }
  }

  /// Turn off Cloud: forgets the subscription on this PC.
  Future<void> forget() async {
    _generation++;
    subscription.value = null;
    offline.value = false;
    signedOut.value = false;
    await (await SharedPreferences.getInstance()).remove(cacheKey);
  }
}
// Authored by: Moazzam Samoo
