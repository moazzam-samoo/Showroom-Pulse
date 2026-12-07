import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mobile app copy has no internal release labels', () {
    final releaseLabel = RegExp(r'\bR[0-5]\b');
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.startsWith('//') || line.startsWith('import ')) continue;
        expect(
          releaseLabel.hasMatch(line),
          isFalse,
          reason: 'Internal release label in ${entity.path}:${i + 1}: $line',
        );
      }
    }
  });

  test('every Dart file in lib/ and test/ ends with the required author footer', () {
    final roots = [Directory('lib'), Directory('test')];
    for (final root in roots) {
      if (!root.existsSync()) continue;
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final trimmed = entity.readAsStringSync().trimRight();
        expect(
          trimmed.endsWith('// Authored by: Moazzam Samoo'),
          isTrue,
          reason: '${entity.path} must end with // Authored by: Moazzam Samoo',
        );
      }
    }
  });

  test('lib/ contains no banned loan/credit/finance store copy', () {
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue);

    final stringPattern = RegExp(r'''(['"])((?:\\.|(?!\1).)*)\1''');
    final banned = RegExp(r'\b(loan|credit|finance)\b', caseSensitive: false);

    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.startsWith('import ') ||
            line.startsWith('export ') ||
            line.startsWith('//') ||
            line.startsWith('///')) {
          continue;
        }
        for (final match in stringPattern.allMatches(line)) {
          final literal = match.group(2) ?? '';
          expect(
            banned.hasMatch(literal),
            isFalse,
            reason:
                'Banned word in ${entity.path}:${i + 1}: "$literal"',
          );
        }
      }
    }
  });
}
// Authored by: Moazzam Samoo
