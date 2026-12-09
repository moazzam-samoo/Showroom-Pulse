import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../widgets/app_notification_dialog.dart';
import 'license_code_dialog.dart';
import 'signed_license.dart';

/// Returns a [PlatformDispatcher.onError] handler that shows [show] for a
/// [LicenseReadOnlyException] nobody caught, and leaves other errors alone.
bool Function(Object, StackTrace) readOnlyErrorHandler(
        void Function(LicenseReadOnlyException) show) =>
    (error, _) {
      if (error is LicenseReadOnlyException) {
        show(error);
        return true;
      }
      return false;
    };

void showReadOnlyNotice(LicenseReadOnlyException e) =>
    AppNotificationDialog.showWarning(
      title: 'Read-only: license expired',
      message: e.toString(),
    );

/// Any write refused by the license guard shows one clear message, even
/// where a controller only catches its own errors.
void installReadOnlyErrorHandler() {
  final handler = readOnlyErrorHandler(showReadOnlyNotice);
  final previous = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) =>
      handler(error, stack) || (previous?.call(error, stack) ?? false);
  final flutterPrevious = FlutterError.onError;
  FlutterError.onError = (details) {
    if (handler(details.exception, details.stack ?? StackTrace.empty)) return;
    (flutterPrevious ?? FlutterError.presentError)(details);
  };
}

/// Call at the start of every button that adds, edits or deletes records.
/// In read-only mode it shows the "license expired" notice, with a button
/// to enter the renewal code, and returns false so no form opens.
bool licenseAllowsWrite() {
  final check = SignedLicense.current.value;
  if (check == null || check.data == null || check.allowsWrites) return true;
  final until = DateFormat('dd MMM yyyy').format(check.data!.validUntil);
  final suspended = check.data!.suspended;
  AppNotificationDialog.showConfirmation(
    title: suspended ? 'License suspended' : 'License expired',
    message: suspended
        ? 'Your license has been suspended by your provider. The app is now '
            'read-only: you can view your data and export a backup, but not add '
            'or change records.\n\nPlease contact your provider to restore it, '
            'then press "Check online" in Settings → License or enter the code '
            'they send you.'
        : 'Your license expired on $until. The app is now read-only: '
            'you can view your data and export a backup, but not add or change '
            'records.\n\nPlease pay your provider to renew the license, then '
            'enter the renewal code or press "Check online" in Settings → License.',
    confirmText: 'Enter renewal code',
    cancelText: 'Close',
    icon: LucideIcons.shieldAlert,
    confirmColor: const Color(0xFFEF4444),
    onConfirm: () {
      final context = Get.context;
      if (context != null) showLicenseCodeDialog(context);
    },
  );
  return false;
}
// Authored by: Moazzam Samoo
