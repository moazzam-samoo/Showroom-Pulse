import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import 'cloud_account.dart';

/// What the sidebar's sync indicator shows (plan §4.6).
enum SyncIndicatorState {
  /// This PC is not online (Go Online not finished): no indicator.
  hidden,
  syncing,
  synced,

  /// No internet, or the cloud was busy: nothing is lost, it tries again.
  offline,

  /// The owner has to do something (restored data, plan ended, signed out…).
  needsAttention,
}

/// Sends this PC's changes to the cloud (`Publisher`) once the showroom is
/// online, at start, every [every] and when the owner taps the indicator.
class CloudSyncService extends GetxService {
  CloudSyncService({
    required this.publish,
    this.every = const Duration(minutes: 5),
    DateTime Function()? clock,
    this.releaseHold,
    this.changes,
    this.quiet = const Duration(seconds: 3),
    this.maxWait = const Duration(seconds: 30),
    this.retryAfter = const Duration(minutes: 1),
  }) : clock = clock ?? DateTime.now;

  /// One event per local write (`CloudRecords.changes`): published after
  /// [quiet] without writes, or at most [maxWait] after the first one.
  final Stream<void>? changes;
  final Duration quiet;
  final Duration maxWait;

  /// Offline or busy: tried again after this (the internet came back).
  final Duration? retryAfter;

  /// One publish to the workspace.
  final Future<PublishRun> Function(String workspace) publish;

  /// Null: no timer (tests).
  final Duration? every;
  final DateTime Function() clock;

  /// Lets restored data go online (`Publisher.releaseHold`).
  final Future<void> Function()? releaseHold;

  /// Why the publish is held ('backup restore', 'checkpoint restore',
  /// 'factory reset'), or null.
  final held = RxnString();
  bool _heldPrompted = false;

  final state = SyncIndicatorState.hidden.obs;

  /// Plain words for the tooltip ('' when synced).
  final message = ''.obs;
  final lastSynced = Rxn<DateTime>();

  Timer? _timer;
  Future<void>? _running;
  StreamSubscription<void>? _changesSub;
  Timer? _quietTimer;
  Timer? _maxTimer;
  Timer? _retryTimer;

  /// A change came while a publish ran: publish again after it.
  bool _dirty = false;

  String get label => switch (state.value) {
        SyncIndicatorState.hidden => '',
        SyncIndicatorState.syncing => 'Syncing…',
        SyncIndicatorState.synced => 'Synced',
        SyncIndicatorState.offline => 'Offline',
        SyncIndicatorState.needsAttention => 'Needs attention',
      };

  /// Online: approved and the first upload checked by the owner.
  static Future<String?> connectedWorkspace() async {
    final prefs = await SharedPreferences.getInstance();
    final ws = prefs.getString(CloudAccount.workspaceKey);
    if (ws == null || ws.isEmpty || prefs.getBool(CloudAccount.uploadApprovedKey) != true) return null;
    return ws;
  }

  @override
  void onInit() {
    super.onInit();
    final e = every;
    if (e != null) _timer = Timer.periodic(e, (_) => syncNow());
    _changesSub = changes?.listen((_) => _changed());
  }

  @override
  void onClose() {
    _timer?.cancel();
    _changesSub?.cancel();
    _quietTimer?.cancel();
    _maxTimer?.cancel();
    _retryTimer?.cancel();
    super.onClose();
  }

  void _changed() {
    _quietTimer?.cancel();
    _quietTimer = Timer(quiet, _flush);
    _maxTimer ??= Timer(maxWait, _flush);
  }

  void _flush() {
    _quietTimer?.cancel();
    _maxTimer?.cancel();
    _quietTimer = _maxTimer = null;
    if (_running != null) {
      _dirty = true;
      return;
    }
    syncNow();
  }

  /// Sends what changed. A call while one runs waits for that one.
  Future<void> syncNow() => _running ??= _run().whenComplete(() {
        _running = null;
        if (_dirty) {
          _dirty = false;
          syncNow();
        }
      });

  /// The owner allowed the restored data online: release, then send it.
  Future<void> sendRestored() async {
    await _running;
    await releaseHold?.call();
    held.value = null;
    await syncNow();
  }

  /// True once per session while held: the release dialog opens by itself
  /// only that time (the indicator opens it again).
  bool takeHeldPrompt() {
    if (held.value == null || _heldPrompted) return false;
    _heldPrompted = true;
    return true;
  }

  static const _offlineWords = 'No internet. Your data on this PC is safe; changes go online when the internet is back.';

  Future<void> _run() async {
    final ws = await connectedWorkspace();
    if (ws == null) {
      state.value = SyncIndicatorState.hidden;
      message.value = '';
      return;
    }
    _retryTimer?.cancel();
    state.value = SyncIndicatorState.syncing;
    try {
      final r = await publish(ws);
      held.value = r.status == PublishStatus.heldAfterRestore ? (r.holdReason ?? 'restore') : null;
      switch (r.status) {
        case PublishStatus.synced:
          _set(SyncIndicatorState.synced, '');
          lastSynced.value = clock();
        case PublishStatus.offline:
          _set(SyncIndicatorState.offline, _offlineWords);
        case PublishStatus.retryLater:
          _set(SyncIndicatorState.offline, 'The online copy was busy. Your data on this PC is safe; it tries again soon.');
        case PublishStatus.heldAfterRestore:
          _set(SyncIndicatorState.needsAttention,
              'This PC has restored data (a backup, a checkpoint or a reset). It is not sent online until you allow it.');
        case PublishStatus.duplicateIds:
          _set(SyncIndicatorState.needsAttention, 'Some records share an id. Restart the app (it repairs them).');
      }
    } on SyncNetworkException {
      _set(SyncIndicatorState.offline, _offlineWords);
    } on NotSignedInException {
      _set(SyncIndicatorState.needsAttention, 'Sign in to your online account again in Settings → Cloud.');
    } on FirestoreException catch (e) {
      debugPrint('Cloud sync: $e');
      _set(
          SyncIndicatorState.needsAttention,
          e.status == 403 || e.status == 401
              ? 'The online service stopped the sync. Your trial or plan may have ended: see Settings → Cloud.'
              : 'The sync did not finish. It tries again soon.');
    } catch (e) {
      debugPrint('Cloud sync: $e');
      _set(SyncIndicatorState.needsAttention, 'The sync did not finish. It tries again soon.');
    }
  }

  void _set(SyncIndicatorState s, String words) {
    state.value = s;
    message.value = words;
    final r = retryAfter;
    if (s == SyncIndicatorState.offline && r != null) _retryTimer = Timer(r, syncNow);
  }
}
// Authored by: Moazzam Samoo
