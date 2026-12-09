import 'package:get/get.dart';
import 'package:tahir_showroom/app/features/settings/presentation/controllers/settings_controller.dart';

import '../../data/cloud_connection.dart';
import '../../data/firebase_cloud.dart';
import '../../domain/cloud_offer.dart';
import '../../domain/cloud_status_service.dart';
import '../../domain/cloud_sync_service.dart';
import '../controllers/cloud_subscription_controller.dart';
import '../controllers/pair_phone_controller.dart';

/// Pair a phone (screen 4) with the real Firebase pieces.
class PairPhoneBinding {
  static PairPhoneController build() => PairPhoneController(
        store: CloudConnection.pairings(),
        workspace: CloudSyncService.connectedWorkspace,
        showroom: () => Get.find<SettingsController>().settings.value?.showroomName ?? '',
        phoneLimit: phoneLimit,
        onPaired: () {
          if (Get.isRegistered<CloudSubscriptionController>()) Get.find<CloudSubscriptionController>().loadPhones();
        },
      );

  /// The phones the subscription paid for (copied at payment, so a renamed
  /// or hidden plan changes nothing); older subscriptions: the plan of
  /// that name, 1 on the trial.
  static Future<int> phoneLimit() async {
    final sub = Get.isRegistered<CloudStatusService>() ? Get.find<CloudStatusService>().subscription.value : null;
    if (sub?.phones != null) return sub!.phones!;
    final name = sub?.paidUntil == null ? '' : sub!.planName;
    if (name.isEmpty) return 1;
    final offer = await CloudOffer.load(FirestorePlanSource());
    return offer.plans.where((p) => p.name == name).firstOrNull?.phones ?? 1;
  }
}
// Authored by: Moazzam Samoo
