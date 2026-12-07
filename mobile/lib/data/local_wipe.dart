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
      await step(end);
    }
  }
}
// Authored by: Moazzam Samoo
