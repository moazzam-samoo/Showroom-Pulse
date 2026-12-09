import 'package:tahir_showroom/app/data/models/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/settings/data/repositories/settings_repository.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  test('creates defaults on first use', () async {
    final s = await SettingsRepository(env.isarService).getSettings();
    expect(s.defaultMarkupPercentage, 40);
    expect(s.showroomName, 'Showroom Pulse');
    expect(s.currencySymbol, 'Rs');
  });

  test('concurrent first calls create a single settings row', () async {
    final repo = SettingsRepository(env.isarService);
    await Future.wait(List.generate(5, (_) => repo.getSettings()));
    expect(await env.isar.appSettings.count(), 1);
  });

  test('updateSettings persists changes', () async {
    final repo = SettingsRepository(env.isarService);
    final s = await repo.getSettings();
    s.showroomName = 'Tahir Motors';
    await repo.updateSettings(s);
    expect((await repo.getSettings()).showroomName, 'Tahir Motors');
  });
}
