import 'package:flutter/material.dart';

import 'brand.dart';
import 'config.dart';
import 'main_screen.dart';
import 'manager_controller.dart';
import 'setup_screen.dart';

/// Root of Showroom Pulse Admin.
class LicenseManagerApp extends StatelessWidget {
  const LicenseManagerApp({super.key, required this.controller, this.config});

  final ManagerController controller;

  /// Paths for the setup screen; defaults are used when null.
  final ManagerConfig? config;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: adminAppName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0078D4),
        useMaterial3: true,
        visualDensity: VisualDensity.compact,
      ),
      home: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => controller.connected
            ? MainScreen(controller: controller, config: config ?? ManagerConfig.defaults)
            : SetupScreen(controller: controller, config: config ?? ManagerConfig.load()),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
