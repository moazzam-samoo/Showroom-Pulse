import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The release build uses only `src/main`; the INTERNET permission in the
/// debug and profile manifests does not reach it.
void main() {
  final main = File('android/app/src/main/AndroidManifest.xml');

  test('main manifest asks for INTERNET', () {
    expect(
      main.readAsStringSync(),
      contains('<uses-permission android:name="android.permission.INTERNET"'),
    );
  });

  test('main manifest declares https VIEW query for external browser links', () {
    final manifest = main.readAsStringSync();
    expect(manifest, contains('<queries>'));
    expect(manifest, contains('<action android:name="android.intent.action.VIEW"'));
    expect(manifest, contains('<data android:scheme="https"'));
  });

  test('allowBackup is false and dataExtractionRules exclude everything', () {
    final manifest = main.readAsStringSync();
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
    expect(manifest, contains('android:fullBackupContent="@xml/backup_rules"'));

    final extraction =
        File('android/app/src/main/res/xml/data_extraction_rules.xml')
            .readAsStringSync();
    for (final section in ['<cloud-backup', '<device-transfer']) {
      expect(extraction, contains(section));
    }
    for (final domain in [
      'root',
      'file',
      'database',
      'sharedpref',
      'external',
    ]) {
      expect(
        RegExp('<exclude domain="$domain" path="\\."\\s*/>')
            .allMatches(extraction)
            .length,
        2,
        reason: '$domain must be excluded from cloud backup and device transfer',
      );
    }

    final backup =
        File('android/app/src/main/res/xml/backup_rules.xml').readAsStringSync();
    for (final domain in [
      'root',
      'file',
      'database',
      'sharedpref',
      'external',
    ]) {
      expect(backup, contains('<exclude domain="$domain" path="."'));
    }
  });
}
// Authored by: Moazzam Samoo
