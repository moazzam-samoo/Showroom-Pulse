import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../domain/cloud_status_service.dart';
import '../../domain/phone_pairing.dart';

/// Screen 5, Cloud & Subscription (plan §4.6, W4): the actions next to the
/// plan that [status] explains.
class CloudSubscriptionController extends GetxController {
  CloudSubscriptionController({
    required this.status,
    required this.backUp,
    required this.turnOff,
    this.onGoOnlineAgain,
    this.onPay,
    this.onTurnedOff,
    this.listPhones,
    this.revokePhone,
    this.onPairPhone,
    this.phoneLimit,
  });

  final CloudStatusService status;

  /// Saves a full backup of this PC (the same file Settings → Database
  /// restores) and returns its path.
  final Future<String> Function() backUp;

  /// The online copy was deleted: Go Online again from the PC (a new
  /// online showroom; the data is uploaded again).
  final void Function()? onGoOnlineAgain;

  /// Stops Cloud on this PC (signs out; the PC data is not touched).
  final Future<void> Function() turnOff;

  /// Opens Pay / Renew (screen 3); null until it exists.
  final void Function()? onPay;
  final void Function()? onTurnedOff;

  /// The phones of the workspace (screen 4), Revoke, and Pair a phone.
  final Future<List<PairedPhone>> Function()? listPhones;
  final Future<void> Function(String uid)? revokePhone;
  final void Function()? onPairPhone;

  /// How many phones the plan includes (`plans/<id>.phones`; 1 on the trial).
  final Future<int> Function()? phoneLimit;
  final limit = RxnInt();

  /// The plan's phones are all in use: Pair a phone is off.
  bool get phonesFull => limit.value != null && phones.length >= limit.value!;

  /// Paired phones that still have access.
  final phones = <PairedPhone>[].obs;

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
      message.value = 'Backup saved: ${await backUp()}\nTo bring it back: Settings → Database → Import.';
    } catch (e) {
      debugPrint('Back up this PC: $e');
      error.value = 'The backup could not be saved. Check the disk space and try again.';
    } finally {
      busy.value = false;
    }
  }

  Future<void> loadPhones() async {
    final list = listPhones;
    if (list == null) return;
    final l = phoneLimit;
    if (l != null) {
      try {
        limit.value = await l();
      } catch (e) {
        debugPrint('Phone limit not read: $e');
      }
    }
    try {
      phones.assignAll((await list()).where((p) => p.active));
    } catch (e) {
      debugPrint('Phones not read: $e');
    }
  }

  Future<void> revoke(String uid) async {
    final r = revokePhone;
    if (r == null || busy.value) return;
    busy.value = true;
    error.value = '';
    try {
      await r(uid);
      await loadPhones();
    } catch (e) {
      debugPrint('Phone not revoked: $e');
      error.value = 'The phone could not be removed. Check the internet and try again.';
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
