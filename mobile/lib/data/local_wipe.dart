import 'dart:io';

import 'cloud/record_cache.dart';
import 'pin_store.dart';
import 'session_store.dart';

/// Why an owner session ended.
enum WipeEnd { removed, deleted, signedOut }

/// Wipes everything local when access ends (plan §E), at once and the same
/// way everywhere: sign-out, Forgot PIN, Remove this phone, revoke, online
/// copy deleted.
///
/// Order: (1) raise the session [generation], so a refresh already running
/// throws its result away instead of saving it back; (2) close the open
/// routes; (3) delete the local data; (4) show the end screen. Steps 2–4 are
/// registered by the app (Task 3) through [steps].
abstract final class LocalWipe {
  static int _generation = 0;

  /// Raised by [all]. A refresh notes it at the start and saves nothing if
  /// it changed.
  static int get generation => _generation;

  /// What the app does after the generation is raised, in order.
  static final List<Future<void> Function(WipeEnd end)> steps = [];

  static Future<void> all({required WipeEnd end}) async {
    _generation++;
    for (final step in List.of(steps)) {
      try {
        await step(end);
      } catch (_) {
        // A route already closed or a file already gone: wipe the rest.
      }
    }
  }
}

/// Step 3 of the wipe: everything the phone keeps for the owner. The slot
/// still to release on the PC ([SessionStore.pendingRelease]) stays.
class LocalData {
  LocalData({
    this.cache,
    required this.pin,
    required this.sessions,
    this.pdfDir,
    this.extras = const [],
  });

  /// The encrypted records copy and its key.
  final RecordCache? cache;
  final PinStore pin;
  final SessionStore sessions;

  /// Saved PDFs.
  final Directory? pdfDir;

  /// Read marks, scheduled reminders and other later additions.
  final List<Future<void> Function()> extras;

  Future<void> wipe() async {
    Future<void> safe(Future<void> Function() f) async {
      try {
        await f();
      } catch (_) {}
    }

    await safe(() async => cache?.clear());
    await safe(pin.clear);
    await safe(sessions.clearForWipe);
    final dir = pdfDir;
    if (dir != null) {
      await safe(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
    }
    for (final f in extras) {
      await safe(f);
    }
  }
}
// Authored by: Moazzam Samoo
