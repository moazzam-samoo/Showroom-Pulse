import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/app_version.dart';

/// One version source (plan §11): the app, pubspec.yaml and the installer
/// must say the same version, or the updater would offer the wrong build.
void main() {
  test('app_version.dart matches pubspec.yaml and installer/setup.iss', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$', multiLine: true).firstMatch(pubspec)!;
    expect(AppVersionInfo.version, m.group(1), reason: 'pubspec version');
    expect(AppVersionInfo.build, int.parse(m.group(2)!), reason: 'pubspec build');
    final iss = File('installer/setup.iss').readAsStringSync();
    final i = RegExp(r'^#define\s+AppVersion\s+"([^"]+)"', multiLine: true).firstMatch(iss)!;
    expect(i.group(1), AppVersionInfo.version, reason: 'setup.iss AppVersion');
  });

  test('the installer waits for the running app (AppMutex of the single-instance guard)', () {
    final iss = File('installer/setup.iss').readAsStringSync();
    final main = File('lib/main.dart').readAsStringSync();
    final name = RegExp(r'ensureSingleInstance\([^"]*"([^"]+)"').firstMatch(main)!.group(1)!;
    expect(iss, contains('AppMutex=$name.win.mutex'));
    expect(iss, contains('postinstall skipifsilent'), reason: 'the wrapper relaunches; the app must not start twice');
  });
}
// Authored by: Moazzam Samoo
