import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:local_notifier/local_notifier.dart';

import 'src/app.dart';
import 'src/config.dart';
import 'src/manager_controller.dart';
import 'src/requests_panel.dart' show kindLabel;

/// Showroom Pulse Admin: the developer's app for client
/// licenses. It runs only on the developer's PC and is never shipped.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = ManagerConfig.load();
  final controller = ManagerController();
  try {
    await localNotifier.setup(appName: 'Showroom Pulse Admin');
    controller.onNewRequests = (fresh) {
      final first = fresh.first;
      final who = first.showroom.trim().isEmpty ? first.name : first.showroom;
      LocalNotification(
        title: fresh.length == 1 ? 'New request: ${kindLabel(first.kind)}' : '${fresh.length} new requests',
        body: fresh.length == 1
            ? '$who${first.city.isEmpty ? '' : ', ${first.city}'}. Open the Requests tab to decide.'
            : 'Open the Requests tab to decide.',
      ).show();
    };
  } catch (_) {
    // No notifications on this PC: the Requests tab still shows the count.
  }
  runApp(LicenseManagerApp(controller: controller, config: config));
  if (File(config.keyPath).existsSync() && File(config.serviceAccountPath).existsSync()) {
    unawaited(controller.connect(config));
  }
}
// Authored by: Moazzam Samoo
