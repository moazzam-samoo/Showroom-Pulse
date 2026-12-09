import 'dart:io';

import 'package:get/get.dart';

import '../services/isar_service.dart';

/// Ends the app cleanly: the database is closed before the process exits.
/// Use this instead of calling `exit(0)` directly.
class AppShutdown {
  AppShutdown._();

  /// Closes the Isar database if it is open.
  static Future<void> closeDatabase() async {
    try {
      if (Get.isRegistered<IsarService>()) {
        final isar = Get.find<IsarService>().isar;
        if (isar.isOpen) await isar.close();
      }
    } catch (_) {}
  }

  /// Closes the database and says whether it is closed (the updater only
  /// starts the installer when it is).
  static Future<bool> closeDatabaseChecked() async {
    try {
      if (!Get.isRegistered<IsarService>()) return true;
      final isar = Get.find<IsarService>().isar;
      if (isar.isOpen) await isar.close();
      return !isar.isOpen;
    } catch (_) {
      return false;
    }
  }

  static Future<void> shutdown() async {
    await closeDatabase();
    exit(0);
  }
}

// Authored by: Moazzam Samoo
