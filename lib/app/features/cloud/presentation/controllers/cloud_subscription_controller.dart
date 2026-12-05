import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../domain/cloud_status_service.dart';

/// Screen 5, Cloud & Subscription (plan §4.6, W4): the actions next to the
/// plan that [status] explains.
class CloudSubscriptionController extends GetxController {
  CloudSubscriptionController({
    required this.status,
    required this.exportData,
    required this.turnOff,
    this.onPay,
    this.onTurnedOff,
  });

  final CloudStatusService status;

  /// Writes the online copy to a file and returns its path.
  final Future<String> Function() exportData;

  /// Stops Cloud on this PC (signs out; the PC data is not touched).
  final Future<void> Function() turnOff;

  /// Opens Pay / Renew (screen 3); null until it exists.
  final void Function()? onPay;
  final void Function()? onTurnedOff;

  final busy = false.obs;

  /// The result of the last action, in plain words.
  final message = ''.obs;
  final error = ''.obs;

  Future<void> export() async {
    if (busy.value) return;
    busy.value = true;
    message.value = '';
    error.value = '';
    try {
      message.value = 'The online copy was saved to ${await exportData()}';
    } catch (e) {
      debugPrint('Cloud export: $e');
      error.value = 'The online copy could not be read. Check the internet and try again.';
    } finally {
      busy.value = false;
    }
  }

  Future<void> confirmTurnOff() async {
    if (busy.value) return;
    busy.value = true;
    try {
      await turnOff();
      onTurnedOff?.call();
    } catch (e) {
      debugPrint('Cloud turn off: $e');
      error.value = 'Cloud could not be turned off. Try again.';
    } finally {
      busy.value = false;
    }
  }
}
// Authored by: Moazzam Samoo
