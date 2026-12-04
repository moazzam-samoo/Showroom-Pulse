import 'dart:io';

import 'package:flutter/material.dart';

import 'src/app.dart';
import 'src/config.dart';
import 'src/manager_controller.dart';

/// Showroom Pulse License Manager: the developer's admin app for client
/// licenses. It runs only on the developer's PC and is never shipped.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = ManagerConfig.load();
  final controller = ManagerController();
  if (File(config.keyPath).existsSync() && File(config.serviceAccountPath).existsSync()) {
    await controller.connect(config);
  }
  runApp(LicenseManagerApp(controller: controller, config: config));
}
// Authored by: Moazzam Samoo
