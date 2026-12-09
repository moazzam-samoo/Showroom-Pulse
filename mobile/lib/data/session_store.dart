import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'cloud/pairing_client.dart';
import 'local_wipe.dart';

/// A pairing request saved before it is sent, so an app kill while the PC
/// decides can be recovered (Task 2).
class PendingPairing {
  const PendingPairing(
      {required this.code, required this.phoneName, required this.askedAt, this.ws, this.showroom});
  final String code;
  final String phoneName;
  final DateTime askedAt;

  /// Read from the code right after the PC got the request; null before.
  final String? ws;
  final String? showroom;

  PendingPairing withShowroom(String ws, String showroom) =>
      PendingPairing(code: code, phoneName: phoneName, askedAt: askedAt, ws: ws, showroom: showroom);

  Map<String, Object?> toJson() => {
        'code': code,
        'phoneName': phoneName,
        'askedAt': askedAt.toIso8601String(),
        if (ws != null) 'ws': ws,
        if (showroom != null) 'showroom': showroom,
      };

  static PendingPairing fromJson(Map<String, Object?> j) => PendingPairing(
      code: j['code'] as String,
      phoneName: j['phoneName'] as String,
      askedAt: DateTime.parse(j['askedAt'] as String),
      ws: j['ws'] as String?,
      showroom: j['showroom'] as String?);
}

/// The paired showroom this phone opens.
class SavedSession {
  const SavedSession({required this.ws, required this.showroom, required this.phoneName});
  final String ws;
  final String showroom;
  final String phoneName;

  Map<String, Object?> toJson() => {'ws': ws, 'showroom': showroom, 'phoneName': phoneName};

  static SavedSession fromJson(Map<String, Object?> j) =>
      SavedSession(ws: j['ws'] as String, showroom: j['showroom'] as String, phoneName: j['phoneName'] as String);
}

/// What must survive an app kill (plan Interfaces). Cleared by the wipe,
/// except [pendingRelease]: the slot still to release on the PC.
class SessionStore {
  SessionStore._(this._prefs);

  static Future<SessionStore> open() async => SessionStore._(_SharedPrefs(await SharedPreferences.getInstance()));

  /// Kept in memory only: tests and the sample app.
  factory SessionStore.memory() => SessionStore._(_MemoryPrefs());

  final _Prefs _prefs;
  static const _pairing = 'session.pendingPairing';
  static const _release = 'session.pendingRelease';
  static const _saved = 'session.saved';
  static const _autoLock = 'lock.autoLock';
  static const _pinSkipped = 'lock.pinSkipped';
  static const _homeKpis = 'home.kpiOrder';
  static const _readAlerts = 'alerts.read';
  static const _emiAlerts = 'alerts.reminders';

  T? _read<T>(String key, T Function(Map<String, Object?>) from) {
    final text = _prefs.getString(key);
    if (text == null) return null;
    try {
      return from((jsonDecode(text) as Map).cast<String, Object?>());
    } catch (_) {
      return null;
    }
  }

  Future<void> _write(String key, Map<String, Object?>? json) =>
      json == null ? _prefs.remove(key) : _prefs.setString(key, jsonEncode(json));

  PendingPairing? get pendingPairing => _read(_pairing, PendingPairing.fromJson);
  Future<void> setPendingPairing(PendingPairing? value) => _write(_pairing, value?.toJson());

  String? get pendingRelease => _prefs.getString(_release);
  Future<void> setPendingRelease(String? ws) => ws == null ? _prefs.remove(_release) : _prefs.setString(_release, ws);

  SavedSession? get session => _read(_saved, SavedSession.fromJson);
  Future<void> setSession(SavedSession? value) => _write(_saved, value?.toJson());

  List<String> get homeKpiOrder =>
      _read(_homeKpis, (json) => (json['order'] as List).cast<String>().toList()) ?? const [];

  Future<void> setHomeKpiOrder(List<String> order) => _write(_homeKpis, {'order': order});

  Set<String> readAlerts(String workspace) => _read(_readAlerts, (json) =>
      json['workspace'] == workspace ? (json['ids'] as List).whereType<String>().toSet() : <String>{}) ?? <String>{};

  Future<void> setReadAlerts(String workspace, Set<String> ids) =>
      _write(_readAlerts, {'workspace': workspace, 'ids': ids.toList()});

  bool dueEmiAlerts(String workspace) => _prefs.getString(_emiAlerts) == workspace;
  Future<void> setDueEmiAlerts(String workspace, bool enabled) =>
      enabled ? _prefs.setString(_emiAlerts, workspace) : _prefs.remove(_emiAlerts);

  /// App Lock's "Auto-lock after 1 minute" (on unless turned off).
  bool get autoLock => _prefs.getString(_autoLock) != 'off';
  Future<void> setAutoLock(bool on) => on ? _prefs.remove(_autoLock) : _prefs.setString(_autoLock, 'off');

  /// The owner chose no PIN (Skip on App Lock setup): the app opens on Home.
  bool get pinSkipped => _prefs.getString(_pinSkipped) == 'yes';
  Future<void> setPinSkipped(bool skipped) =>
      skipped ? _prefs.setString(_pinSkipped, 'yes') : _prefs.remove(_pinSkipped);

  /// The wipe's part: everything but [pendingRelease].
  Future<void> clearForWipe() async {
    await _prefs.remove(_pairing);
    await _prefs.remove(_saved);
    await _prefs.remove(_pinSkipped);
    await _prefs.remove(_homeKpis);
    await _prefs.remove(_readAlerts);
    await _prefs.remove(_emiAlerts);
  }
}
/// M8: Sign Out, Forgot PIN and Remove this phone give the phone's slot
/// back to the PC, in an order that is safe at any app kill.
class ReleaseSlot {
  ReleaseSlot({
    required this.sessions,
    required this.pairing,
    required this.deleteLogin,
    required this.signOut,
    Future<void> Function(WipeEnd end)? wipe,
  }) : _wipe = wipe ?? ((end) => LocalWipe.all(end: end));

  final SessionStore sessions;
  final PairingClient pairing;
  final Future<void> Function() deleteLogin;
  final Future<void> Function() signOut;
  final Future<void> Function(WipeEnd end) _wipe;

  /// (1) note the slot to release, (2) wipe at once, (3) release if online.
  Future<void> run(String ws) async {
    await sessions.setPendingRelease(ws);
    await _wipe(WipeEnd.signedOut);
    await resume();
  }

  /// Finishes a release that is still pending. True when nothing is left.
  /// Offline it keeps the login (only for this) and tries again later.
  Future<bool> resume() async {
    final ws = sessions.pendingRelease;
    if (ws == null) return true;
    bool done;
    try {
      done = await pairing.removeSelf(ws);
    } catch (_) {
      done = false;
    }
    if (!done) return false;
    try {
      await deleteLogin();
    } catch (_) {
      // requires-recent-login or similar: its member is revoked, so an
      // orphan anonymous login is harmless.
      try {
        await signOut();
      } catch (_) {}
    }
    await sessions.setPendingRelease(null);
    return true;
  }
}

abstract interface class _Prefs {
  String? getString(String key);
  Future<bool> setString(String key, String value);
  Future<bool> remove(String key);
}

class _SharedPrefs implements _Prefs {
  _SharedPrefs(this._p);
  final SharedPreferences _p;
  @override
  String? getString(String key) => _p.getString(key);
  @override
  Future<bool> setString(String key, String value) => _p.setString(key, value);
  @override
  Future<bool> remove(String key) => _p.remove(key);
}

class _MemoryPrefs implements _Prefs {
  final _map = <String, String>{};
  @override
  String? getString(String key) => _map[key];
  @override
  Future<bool> setString(String key, String value) async {
    _map[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    _map.remove(key);
    return true;
  }
}
// Authored by: Moazzam Samoo
