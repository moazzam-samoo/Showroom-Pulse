import 'package:flutter/foundation.dart';

/// Starts Firebase before the app runs. A failure (no network on the very
/// first start, a broken config) never stops the app: Welcome and Demo still
/// open, and the owner flows read [ready] and say access cannot be checked.
abstract final class FirebaseBootstrap {
  static Future<bool> run(Future<void> Function() init) async {
    try {
      await init();
      return true;
    } catch (e, st) {
      debugPrint('Firebase did not start: $e\n$st');
      return false;
    }
  }
}
// Authored by: Moazzam Samoo
