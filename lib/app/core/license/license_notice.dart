import 'package:flutter/foundation.dart';

import '../widgets/app_notification_dialog.dart';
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
// Authored by: Moazzam Samoo
