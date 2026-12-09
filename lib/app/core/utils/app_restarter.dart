import 'dart:io';

import 'app_shutdown.dart';

/// Restarts the desktop app.
///
/// The new process is launched by PowerShell after a short delay so that the
/// current process has exited before it starts. Starting it immediately would
/// trip `WindowsSingleInstance` and the new instance would quit itself.
class AppRestarter {
  AppRestarter._();

  static Future<void> restart() async {
    final command = relaunchCommand(Platform.resolvedExecutable);
    await Process.start(
      command.executable,
      command.arguments,
      mode: ProcessStartMode.detached,
      runInShell: false,
    );
    await AppShutdown.shutdown();
  }

  /// The command that starts [exe] again after [delaySeconds].
  ///
  /// It has no double quotes. Dart escapes them with a backslash when it
  /// builds the Windows command line and `cmd` does not understand that, so
  /// the old `cmd /c start "" "<exe>"` received `\\` in place of the path
  /// ("Windows cannot find '\\'"). The path is put in PowerShell single
  /// quotes instead, and `cmd`'s own special characters are escaped with `^`.
  /// PowerShell goes through `cmd` because, started detached by itself, it
  /// does nothing.
  static ({String executable, List<String> arguments}) relaunchCommand(
      String exe,
      {int delaySeconds = 2}) {
    final quoted = "'${exe.replaceAll("'", "''")}'"
        .replaceAllMapped(RegExp(r'[\^&|<>]'), (m) => '^${m[0]}');
    return (
      executable: 'cmd',
      arguments: [
        '/c',
        'powershell -NoProfile -NonInteractive -Command '
            'Start-Sleep -Seconds $delaySeconds; Start-Process -FilePath $quoted',
      ],
    );
  }
}

// Authored by: Moazzam Samoo
