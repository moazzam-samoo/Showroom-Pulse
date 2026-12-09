@TestOn('windows')
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tahir_showroom/app/core/services/update/update_installer.dart';

/// The real PowerShell wrapper (plan §12.1) with a fake setup and a fake app:
/// it runs the setup silently, writes the result and always starts the app.
void main() {
  late Directory dir;
  late UpdatePaths paths;

  setUp(() {
    // A space and an apostrophe, like "C:\Users\Moazzam Samoo\..." or "O'Brien".
    dir = Directory.systemTemp.createTempSync("sp wrapper o'k ");
    paths = UpdatePaths(p.join(dir.path, 'update'));
    Directory(paths.dir).createSync(recursive: true);
  });
  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  /// A setup that records its arguments and exits with [code]; an app that
  /// leaves a marker when started.
  ({String setup, String sha, String marker, String args}) fakes(int code) {
    final args = p.join(dir.path, 'setup_args.txt');
    final marker = p.join(dir.path, 'app_started.txt');
    final setup = p.join(paths.dir, 'ShowroomPulse_Setup_v1.0.7.bat');
    File(setup).writeAsStringSync('@echo off\r\necho %* > "$args"\r\nexit /b $code\r\n');
    final app = p.join(dir.path, 'app.bat');
    File(app).writeAsStringSync('@echo off\r\necho started > "$marker"\r\n');
    final sha = sha256.convert(File(setup).readAsBytesSync()).toString();
    File(paths.job).writeAsStringSync(jsonEncode(UpdateJob(
      version: '1.0.7',
      build: 7,
      setupPath: setup,
      sha256: sha,
      appExe: app,
      pid: 999999, // not running: no wait
      logPath: paths.log,
    ).toJson()));
    File(paths.script).writeAsStringSync(wrapperScript(paths));
    return (setup: setup, sha: sha, marker: marker, args: args);
  }

  Future<UpdateResult> runScript() async {
    final r = await Process.run('powershell', ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', paths.script]);
    expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
    return UpdateResult.parse(File(paths.result).readAsStringSync())!;
  }

  Future<void> waitFor(String path) async {
    for (var i = 0; i < 100 && !File(path).existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  test('setup exits 0: silent arguments, result written, app started again', () async {
    final f = fakes(0);
    final r = await runScript();
    expect(r.exitCode, 0);
    expect(r.version, '1.0.7');
    expect(r.build, 7);
    expect(r.outcome(7), UpdateOutcome.updated);
    final args = File(f.args).readAsStringSync();
    for (final a in ['/SILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS', '/LOG=']) {
      expect(args, contains(a));
    }
    await waitFor(f.marker);
    expect(File(f.marker).existsSync(), isTrue, reason: 'the app is always started again');
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('setup exits 5 (cancelled): code in the result, old app started again', () async {
    final f = fakes(5);
    final r = await runScript();
    expect(r.exitCode, 5);
    expect(r.outcome(6), UpdateOutcome.cancelled);
    await waitFor(f.marker);
    expect(File(f.marker).existsSync(), isTrue);
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('a setup changed after the check is not run; the app still starts', () async {
    final f = fakes(0);
    File(f.setup).writeAsStringSync('@echo off\r\necho tampered > "${f.args}"\r\nexit /b 0\r\n');
    final r = await runScript();
    expect(r.exitCode, isNull);
    expect(r.error, contains('changed after it was checked'));
    expect(File(f.args).existsSync(), isFalse, reason: 'the changed setup never ran');
    await waitFor(f.marker);
    expect(File(f.marker).existsSync(), isTrue);
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('the detached cmd → powershell command runs the script from a path with a space and an apostrophe', () async {
    final f = fakes(0);
    final cmd = wrapperCommand(paths.script);
    await Process.start(cmd.executable, cmd.arguments, mode: ProcessStartMode.detached);
    await waitFor(paths.result);
    expect(File(paths.result).existsSync(), isTrue, reason: 'the wrapper ran');
    expect(UpdateResult.parse(File(paths.result).readAsStringSync())!.exitCode, 0);
    await waitFor(f.marker);
    expect(File(f.marker).existsSync(), isTrue);
  }, timeout: const Timeout(Duration(minutes: 1)));
}
// Authored by: Moazzam Samoo
