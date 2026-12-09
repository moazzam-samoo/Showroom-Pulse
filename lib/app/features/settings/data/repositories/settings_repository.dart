import 'package:isar_community/isar.dart';
import '../../../../core/services/isar_service.dart';
import '../../../../data/models/app_settings.dart';

class SettingsRepository {
  final IsarService _isarService;

  SettingsRepository(this._isarService);

  static Future<AppSettings>? _creating;

  /// Returns the single settings row, creating it with defaults if needed.
  /// Creation is shared between concurrent callers and re-checked inside the
  /// write transaction, so only one row is ever created.
  Future<AppSettings> getSettings() async {
    final isar = _isarService.isar;
    final settings = await isar.appSettings.where().findFirst();
    if (settings != null) return settings;

    final pending = _creating ??= isar.writeTxn(() async {
      final existing = await isar.appSettings.where().findFirst();
      if (existing != null) return existing;
      final defaults = AppSettings();
      await isar.appSettings.put(defaults);
      return defaults;
    });
    try {
      return await pending;
    } finally {
      _creating = null;
    }
  }

  Future<void> updateSettings(AppSettings settings) async {
    final isar = _isarService.isar;
    await isar.writeTxn(() async {
      await isar.appSettings.put(settings);
    });
  }
}
