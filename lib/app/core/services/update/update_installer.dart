import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Files of one update, in `%LOCALAPPDATA%\ShowroomPulse\update` (plan §12.1):
/// the downloaded setup, the job the wrapper reads, the result it writes,
/// the wrapper script and the installer log.
class UpdatePaths {
  UpdatePaths(this.dir);
  final String dir;

  static UpdatePaths forUser() {
    final local = Platform.environment['LOCALAPPDATA'] ?? p.join(Platform.environment['USERPROFILE'] ?? '.', 'AppData', 'Local');
    return UpdatePaths(p.join(local, 'ShowroomPulse', 'update'));
  }

  String setup(String version) => p.join(dir, 'ShowroomPulse_Setup_v$version.exe');
  String get partial => p.join(dir, 'download.part');
  String get job => p.join(dir, 'update_job.json');
  String get result => p.join(dir, 'update_result.json');
  String get script => p.join(dir, 'run_update.ps1');
  String get log => p.join(dir, 'install.log');
}

/// What the wrapper does once the app has closed.
class UpdateJob {
  const UpdateJob({
    required this.version,
    required this.build,
    required this.setupPath,
    required this.sha256,
    required this.appExe,
    required this.pid,
    required this.logPath,
  });

  final String version;
  final int build;
  final String setupPath;
  final String sha256;
  final String appExe;
  final int pid;
  final String logPath;

  Map<String, Object> toJson() => {
        'version': version,
        'build': build,
        'setup': setupPath,
        'sha256': sha256,
        'app': appExe,
        'pid': pid,
        'log': logPath,
      };
}

/// How the last install ended, read once at the next start.
enum UpdateOutcome { updated, cancelled, failed }

class UpdateResult {
  const UpdateResult({
    required this.version,
    required this.build,
    this.exitCode,
    this.cancelled = false,
    this.error = '',
  });

  /// The version the install was for.
  final String version;
  final int build;
  final int? exitCode;
  final bool cancelled;
  final String error;

  /// PowerShell 5 writes UTF-8 with a BOM.
  static UpdateResult? parse(String text) {
    try {
      final clean = text.startsWith('﻿') ? text.substring(1) : text;
      final j = jsonDecode(clean.trim()) as Map<String, dynamic>;
      int? n(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
      return UpdateResult(
        version: j['version'] as String? ?? '',
        build: n(j['build']) ?? 0,
        exitCode: n(j['exitCode']),
        cancelled: j['cancelled'] == true,
        error: j['error'] as String? ?? '',
      );
    } on Object {
      return null;
    }
  }

  /// Updated only when the setup said 0 **and** the running app is that build.
  UpdateOutcome outcome(int installedBuild) {
    if (cancelled || exitCode == 2 || exitCode == 5) return UpdateOutcome.cancelled;
    if (exitCode == 0 && installedBuild >= build) return UpdateOutcome.updated;
    return UpdateOutcome.failed;
  }

  /// What went wrong, for the Failed state and Settings → Updates.
  String failureText(int installedBuild) {
    if (error.isNotEmpty) return error;
    if (exitCode == 0) return 'The installer finished but this is still build $installedBuild.';
    return switch (exitCode) {
      1 => 'The installer could not start (code 1).',
      3 || 4 => 'The installer stopped with an error (code $exitCode).',
      6 => 'The installer was closed by Windows (code 6).',
      7 || 8 => 'The installer could not prepare the files (code $exitCode). Restart Windows and try again.',
      null => 'The installer did not report a result.',
      _ => 'The installer ended with code $exitCode.',
    };
  }
}

/// The PowerShell wrapper (plan §12.1): waits for the app to exit, checks the
/// setup's SHA-256 again, runs it silently (Windows asks for admin), writes
/// the result and **always** starts the app again as the normal user.
String wrapperScript(UpdatePaths paths) {
  String q(String s) => "'${s.replaceAll("'", "''")}'";
  return '''
\$ErrorActionPreference = 'Stop'
\$job = Get-Content -Raw -LiteralPath ${q(paths.job)} | ConvertFrom-Json
\$result = [ordered]@{ version = \$job.version; build = \$job.build; at = (Get-Date).ToUniversalTime().ToString('o') }
try {
  try { Wait-Process -Id \$job.pid -Timeout 60 -ErrorAction SilentlyContinue } catch {}
  \$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath \$job.setup).Hash.ToLower()
  if (\$hash -ne \$job.sha256) {
    \$result.error = 'The downloaded setup changed after it was checked. Download it again.'
  } else {
    try {
      \$p = Start-Process -FilePath \$job.setup -ArgumentList @('/SILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS', ('/LOG="' + \$job.log + '"')) -Wait -PassThru
      \$result.exitCode = \$p.ExitCode
    } catch {
      \$code = \$_.Exception.NativeErrorCode
      if (\$null -eq \$code -and \$_.Exception.InnerException) { \$code = \$_.Exception.InnerException.NativeErrorCode }
      if (\$code -eq 1223) { \$result.cancelled = \$true } else { \$result.error = \$_.Exception.Message }
    }
  }
} catch {
  \$result.error = \$_.Exception.Message
}
\$result | ConvertTo-Json | Set-Content -LiteralPath ${q(paths.result)} -Encoding UTF8
Start-Process -FilePath \$job.app
''';
}

/// Starts [script] detached and hidden. No double quotes (see
/// `AppRestarter.relaunchCommand`): the path is in PowerShell single quotes
/// and `cmd`'s special characters are escaped with `^`.
({String executable, List<String> arguments}) wrapperCommand(String script) {
  final quoted = "'${script.replaceAll("'", "''")}'".replaceAllMapped(RegExp(r'[\^&|<>]'), (m) => '^${m[0]}');
  return (
    executable: 'cmd',
    arguments: [
      '/c',
      'powershell -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -Command ^& $quoted',
    ],
  );
}

// Authored by: Moazzam Samoo
