import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/features/settings/presentation/controllers/settings_controller.dart';

import '../../domain/cloud_status_service.dart';
import '../controllers/cloud_subscription_controller.dart';
import '../controllers/go_online_controller.dart';
import '../controllers/pair_phone_controller.dart';
import '../controllers/pay_controller.dart';
import '../controllers/upgrade_cloud_controller.dart';
import '../views/go_online_view.dart';
import '../views/pair_phone_view.dart';
import '../views/pay_view.dart';
import '../widgets/cloud_pane.dart';
import 'go_online_binding.dart';
import 'pair_phone_binding.dart';
import 'pay_binding.dart';

/// The Cloud area of Settings with the real Go Online, Pay / Renew and
/// Pair a phone flows (registered once, kept for the session).
CloudPane ensureCloudPane() {
  if (Get.isRegistered<CloudPane>()) return Get.find<CloudPane>();
  return Get.put(
    CloudPane(
      enter: (page, planId, period) {
        switch (page) {
          case CloudPage.goOnline:
            if (!Get.isRegistered<GoOnlineController>()) Get.put(GoOnlineBinding.build());
          case CloudPage.pay:
            if (Get.isRegistered<PayController>()) {
              Get.find<PayController>()
                ..initialPlanId = planId
                ..initialPeriod = period
                ..load();
            } else {
              Get.put(PayBinding.build(planId, period)..load());
            }
          case CloudPage.pair:
            if (!Get.isRegistered<PairPhoneController>()) Get.put(PairPhoneBinding.build()..start());
          case CloudPage.home:
        }
      },
      leave: (page) {
        switch (page) {
          case CloudPage.goOnline:
            if (Get.isRegistered<GoOnlineController>()) Get.delete<GoOnlineController>();
          case CloudPage.pay:
            if (Get.isRegistered<PayController>()) Get.delete<PayController>();
          case CloudPage.pair:
            if (Get.isRegistered<PairPhoneController>()) Get.delete<PairPhoneController>();
          case CloudPage.home:
        }
      },
      ready: (page) {
        switch (page) {
          case CloudPage.goOnline:
            if (!Get.isRegistered<GoOnlineController>()) Get.put(GoOnlineBinding.build());
          case CloudPage.pay:
            if (!Get.isRegistered<PayController>()) Get.put(PayBinding.build()..load());
          case CloudPage.pair:
            if (!Get.isRegistered<PairPhoneController>()) Get.put(PairPhoneBinding.build()..start());
          case CloudPage.home:
        }
      },
      pageFor: (page) => switch (page) {
        CloudPage.goOnline => const GoOnlinePanel(),
        CloudPage.pay => const PayPanel(),
        CloudPage.pair => const PairPhonePanel(),
        CloudPage.home => const SizedBox.shrink(),
      },
      ensureVisible: () {
        if (Get.isRegistered<SettingsController>()) Get.find<SettingsController>().changeCategory('Cloud');
        if (Get.currentRoute != '/settings') Get.offNamed('/settings');
      },
      onHome: () {
        if (Get.isRegistered<UpgradeCloudController>()) Get.find<UpgradeCloudController>().load();
        if (Get.isRegistered<CloudStatusService>()) Get.find<CloudStatusService>().refresh();
        if (Get.isRegistered<CloudSubscriptionController>()) Get.find<CloudSubscriptionController>().loadPhones();
      },
    ),
    permanent: true,
  );
}
// Authored by: Moazzam Samoo
