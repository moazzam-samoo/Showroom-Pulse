import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';
import 'package:tahir_showroom/app/core/utils/installment_schedule.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:tahir_showroom/app/data/models/notification_alert.dart';
import 'package:tahir_showroom/app/features/installments/data/repositories/installment_repository.dart';
import 'package:tahir_showroom/app/core/widgets/app_toast.dart';
import 'package:intl/intl.dart';

class NotificationService extends GetxService {
  final pendingAlerts = <NotificationAlert>[].obs;
  int get alertCount => pendingAlerts.length;

  Timer? _periodicTimer;
  final _currencyFormat = NumberFormat.currency(locale: 'en_PK', symbol: 'Rs ', decimalDigits: 0);

  bool _isInitialized = false;

  Future<void> init() async {
    // localNotifier.setup() already ran in main(); calling it twice is not needed.
    _isInitialized = true;
  }

  void startPeriodicCheck() {
    // Check every 6 hours
    _periodicTimer?.cancel();
    _periodicTimer = Timer.periodic(const Duration(hours: 6), (_) {
      checkAndNotify();
    });
  }

  void stopPeriodicCheck() {
    _periodicTimer?.cancel();
  }

  /// Alerts for open contracts that are overdue, due today, or due within
  /// 3 days, critical first. No UI side effects (testable).
  Future<List<NotificationAlert>> computeAlerts({DateTime? now}) async {
    final repository = InstallmentRepository();
    final contracts = await repository.getActiveContracts();
    now ??= DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final alerts = <NotificationAlert>[];

    for (final contract in contracts) {
      final next = contract.nextDueDate;
      if (next == null) continue;

      final dueDate = DateTime(next.year, next.month, next.day);
      final daysUntilDue = dueDate.difference(today).inDays;

      AlertSeverity? severity;
      if (daysUntilDue <= 0) {
        severity = AlertSeverity.critical; // overdue or due today
      } else if (daysUntilDue <= 3) {
        severity = AlertSeverity.warning; // due in 1-3 days
      }
      if (severity == null) continue;

      final customer = await repository.getCustomerForContract(contract);
      final bike = await repository.getBikeForContract(contract);
      if (customer == null || bike == null) continue;

      alerts.add(NotificationAlert(
        contractId: contract.id,
        customerName: customer.fullName,
        bikeModel: '${bike.model} ${bike.brand}',
        // all missed installments, not just one EMI
        amountDue: InstallmentSchedule.amountDueBy(contract, now),
        dueDate: dueDate,
        daysUntilDue: daysUntilDue,
        severity: severity,
      ));
    }

    alerts.sort((a, b) {
      if (a.severity == AlertSeverity.critical && b.severity != AlertSeverity.critical) return -1;
      if (a.severity != AlertSeverity.critical && b.severity == AlertSeverity.critical) return 1;
      return a.daysUntilDue.compareTo(b.daysUntilDue);
    });
    return alerts;
  }

  Future<void> checkAndNotify() async {
    final newAlerts = await computeAlerts();

    // Only show up to 3 desktop toasts at a time to avoid spamming the user
    for (final alert in newAlerts.take(3)) {
      _showDesktopToast(alert);
    }

    pendingAlerts.assignAll(newAlerts);
    
    // In-app snackbar notification if we found alerts
    if (newAlerts.isNotEmpty) {
      int criticalCount = newAlerts.where((a) => a.severity == AlertSeverity.critical).length;
      String msg = 'You have ${newAlerts.length} installment alerts.';
      if (criticalCount > 0) {
        msg = '$criticalCount payments are overdue or due today.';
      }

      AppToast.showInfo(title: 'Installment Alerts', message: msg);
    }
  }

  /// A Windows notification with a plain message (Cloud approval, ...).
  /// [onClick] runs after the window is brought back.
  void showMessage(String title, String body, {Future<void> Function()? onClick}) {
    if (!_isInitialized) return;
    try {
      final n = LocalNotification(title: title, body: body);
      n.onClick = () async {
        await windowManager.show();
        await windowManager.focus();
        await onClick?.call();
      };
      n.show();
    } catch (e) {
      debugPrint('Error showing local notification: $e');
    }
  }

  void _showDesktopToast(NotificationAlert alert) {
    if (!_isInitialized) return;

    try {
      final title = alert.severity == AlertSeverity.critical && alert.daysUntilDue < 0
          ? '🔴 Installment Overdue'
          : '📅 Installment Due Soon';
      
      final formattedAmount = _currencyFormat.format(alert.amountDue);
      final body = '${alert.customerName} — $formattedAmount ${alert.timeText}';
      final subtitle = alert.bikeModel;

      final notification = LocalNotification(
        title: title,
        body: body,
        subtitle: subtitle,
      );

      notification.onShow = () {
        debugPrint('Notification onShow');
      };
      
      notification.onClick = () async {
        // We could route to /installments when notification is clicked, 
        // but ensuring the app comes to foreground might require windowManager
        // The window may be hidden in the tray: bring it back first.
        await windowManager.show();
        await windowManager.focus();
        Get.toNamed('/installments');
      };

      notification.show();
    } catch (e) {
      debugPrint('Error showing local notification: $e');
    }
  }

  @override
  void onClose() {
    stopPeriodicCheck();
    super.onClose();
  }
}
