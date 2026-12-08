import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A stable id for this phone, sent with a pairing request so the PC can
/// replace this phone's old entry after an uninstall and pair again (owner,
/// 2026-12-08). Android keeps ANDROID_ID across reinstalls of the same app;
/// only a hash of it leaves the phone.
abstract final class PhoneId {
  static const _channel = MethodChannel('showroompulse/device');

  /// The hashed id, or null when Android does not give one.
  static Future<String?> read() async {
    try {
      final raw = await _channel.invokeMethod<String>('androidId');
      if (raw == null || raw.isEmpty) return null;
      return hashOf(raw);
    } catch (e) {
      debugPrint('Phone id not read: $e');
      return null;
    }
  }

  /// SHA-256 of the raw id with an app prefix, first 32 hex characters.
  static Future<String> hashOf(String raw) async {
    final hash = await Sha256().hash(utf8.encode('showroompulse:$raw'));
    final hex = hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return hex.substring(0, 32);
  }
}
// Authored by: Moazzam Samoo
