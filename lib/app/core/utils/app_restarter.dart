import 'dart:io';

import 'app_shutdown.dart';

/// Restarts the desktop app.
///
/// The new process is launched through `cmd` with a short delay so that the
/// current process has exited before it starts. Starting it immediately would
/// trip `WindowsSingleInstance` and the new instance would quit itself.
class AppRestarter {
  AppRestarter._();

  static Future<void> restart() async {
    final exe = Platform.resolvedExecutable;
    await Process.start(
      'cmd',
      ['/c', 'ping 127.0.0.1 -n 3 > nul & start "" "$exe"'],
      mode: ProcessStartMode.detached,
      runInShell: false,
    );
    await AppShutdown.shutdown();
  }
}

// Authored by: Moazzam Samoo
