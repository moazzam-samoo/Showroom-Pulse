import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/utils/app_restarter.dart';

void main() {
  test('the relaunch command has no double quotes for Windows to mangle', () {
    final command =
        AppRestarter.relaunchCommand(r"C:\Program Files\Show's Pulse\app.exe");
    expect(command.executable, 'cmd');
    expect(command.arguments.join(' '), isNot(contains('"')));
    expect(command.arguments.last,
        endsWith(r"-FilePath 'C:\Program Files\Show''s Pulse\app.exe'"));
  });

  test('the relaunch command starts a program whose path has spaces',
      () async {
    final dir = await Directory.systemTemp.createTemp('restart test ');
    addTearDown(() => dir.delete(recursive: true));
    final folder = Directory(
        '${dir.path}${Platform.pathSeparator}Show\'s Pulse (x86) & Co')
      ..createSync();
    final marker = File('${folder.path}${Platform.pathSeparator}started.txt');
    final program = File('${folder.path}${Platform.pathSeparator}app.bat')
      ..writeAsStringSync('@echo started> "%~dp0started.txt"\r\n');

    final command =
        AppRestarter.relaunchCommand(program.path, delaySeconds: 0);
    // Detached, as the app starts it: the app exits right after.
    await Process.start(command.executable, command.arguments,
        mode: ProcessStartMode.detached);

    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (!marker.existsSync() && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    expect(marker.existsSync(), isTrue);
  }, skip: !Platform.isWindows, timeout: const Timeout(Duration(seconds: 40)));
}

// Authored by: Moazzam Samoo
