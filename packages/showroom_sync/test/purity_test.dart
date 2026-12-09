import 'dart:io';

import 'package:test/test.dart';

/// The sync package is shared by the Windows app and the mobile app, and
/// runs against Firestore or memory. It must stay plain Dart: no Flutter, GetX, Isar or dart:io/ui.
void main() {
  test('lib/ imports only dart:core libraries and its own files', () {
    final forbidden = RegExp(
        r'''^\s*(import|export)\s+['"](package:(?!showroom_sync/)|dart:(io|ui|isolate|ffi|html))''');
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (forbidden.hasMatch(lines[i])) {
          offenders.add('${file.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(offenders, isEmpty);
  });

  test('pubspec has no runtime dependencies', () {
    final pubspec = File('pubspec.yaml').readAsLinesSync();
    expect(pubspec.where((l) => l.trimRight() == 'dependencies:'), isEmpty);
  });
}
// Authored by: Moazzam Samoo
