import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'src/app.dart';
import 'src/config.dart';
import 'src/manager_controller.dart';

/// Showroom Pulse Admin: the developer's app for client
/// licenses. It runs only on the developer's PC and is never shipped.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final config = ManagerConfig.load();
  final controller = ManagerController();
  runApp(LicenseManagerApp(controller: controller, config: config));
  if (File(config.keyPath).existsSync() && File(config.serviceAccountPath).existsSync()) {
    unawaited(controller.connect(config));
  }
}
// Authored by: Moazzam Samoo
