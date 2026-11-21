import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/settings/presentation/controllers/settings_controller.dart';

void main() {
  group('SettingsController.backupDateLabel', () {
    test('shows the date part of an ISO timestamp', () {
      expect(SettingsController.backupDateLabel('2026-05-01T10:20:30.000'), '2026-05-01');
    });

    test('does not crash on short or missing values', () {
      expect(SettingsController.backupDateLabel('Unknown'), 'Unknown');
      expect(SettingsController.backupDateLabel(null), 'Unknown');
    });
  });

  group('SettingsController.totalRecords', () {
    test('sums integer counts and ignores bad values', () {
      expect(SettingsController.totalRecords({'a': 2, 'b': 3, 'c': 'x', 'd': null}), 5);
    });
  });
}
