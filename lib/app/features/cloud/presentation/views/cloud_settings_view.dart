import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';

import '../../data/firebase_cloud.dart';
import '../controllers/upgrade_cloud_controller.dart';
import '../widgets/upgrade_cloud_card.dart';

/// Settings → Cloud: screen 1, the Upgrade to Cloud card (plan §4.6).
class CloudSettingsView extends StatelessWidget {
  const CloudSettingsView({super.key});

  static UpgradeCloudController _controller() {
    if (Get.isRegistered<UpgradeCloudController>()) {
      final c = Get.find<UpgradeCloudController>()..load();
      return c;
    }
    return Get.put(UpgradeCloudController(
      source: FirestorePlanSource(),
      isLifetime: () => SignedLicense.current.value?.data?.plan == LicensePlan.offline,
      onGoOnline: () => Get.offNamed('/go-online'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    _controller();
    return const SingleChildScrollView(
      padding: EdgeInsets.all(AppSpacing.lg),
      child: UpgradeCloudCard(),
    );
  }
}
// Authored by: Moazzam Samoo
