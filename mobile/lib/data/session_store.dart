import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A pairing request saved before it is sent, so an app kill while the PC
/// decides can be recovered (Task 2).
class PendingPairing {
  const PendingPairing({required this.code, required this.phoneName, required this.askedAt});
  final String code;
  final String phoneName;
  final DateTime askedAt;

  Map<String, Object?> toJson() => {'code': code, 'phoneName': phoneName, 'askedAt': askedAt.toIso8601String()};

  static PendingPairing fromJson(Map<String, Object?> j) => PendingPairing(
      code: j['code'] as String, phoneName: j['phoneName'] as String, askedAt: DateTime.parse(j['askedAt'] as String));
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

  static Future<SessionStore> open() async => SessionStore._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;
  static const _pairing = 'session.pendingPairing';
  static const _release = 'session.pendingRelease';
  static const _saved = 'session.saved';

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

  /// The wipe's part: everything but [pendingRelease].
  Future<void> clearForWipe() async {
    await _prefs.remove(_pairing);
    await _prefs.remove(_saved);
  }
}
// Authored by: Moazzam Samoo
