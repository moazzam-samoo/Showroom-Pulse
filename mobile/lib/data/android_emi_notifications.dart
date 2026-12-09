import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'emi_reminders.dart';

class AndroidEmiNotifications implements EmiNotificationPort {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> _initialize() async {
    await _plugin.initialize(
        settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_emi_notification'),
    ));
    tz_data.initializeTimeZones();
  }

  Future<void> _init() => _ready ??= _initialize();

  @override
  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> cancelAll() async {
    await _init();
    await _plugin.cancelAll();
  }

  @override
  Future<void> schedule(int id, EmiReminder reminder) async {
    await _init();
    final zoneId = await const MethodChannel('showroompulse/device')
        .invokeMethod<String>('timeZone');
    final zone = tz.getLocation(zoneId ?? 'Asia/Karachi');
    final when = reminder.when;
    final local = tz.TZDateTime(
        zone, when.year, when.month, when.day, when.hour, when.minute);
    if (!local.isAfter(tz.TZDateTime.now(zone))) return;
    await _plugin.zonedSchedule(
      id: id,
      title: 'Payment Reminders',
      body: reminder.message,
      scheduledDate: local,
      notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
        'due_emi',
        'Payment Reminders',
        channelDescription: 'Daily summary of installments due',
      )),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}
// Authored by: Moazzam Samoo
