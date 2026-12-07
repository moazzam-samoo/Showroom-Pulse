import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';
import 'package:tahir_showroom/app/features/settings/presentation/controllers/settings_controller.dart';

import '../bindings/go_online_binding.dart';
import '../bindings/pair_phone_binding.dart';
import '../../data/cloud_connection.dart';
import '../../data/firebase_cloud.dart';
import '../../domain/cloud_offer.dart';
import '../../domain/cloud_account.dart';
import '../../domain/cloud_status_service.dart';
import '../../domain/cloud_sync_service.dart';
import '../../domain/workspace_status.dart';
import '../controllers/cloud_subscription_controller.dart';
import '../controllers/upgrade_cloud_controller.dart';
import '../widgets/cloud_subscription_panel.dart';
import '../widgets/upgrade_cloud_card.dart';
import '../../domain/phone_pairing.dart';
import '../bindings/cloud_pane_binding.dart';
import '../widgets/cloud_pane.dart';

/// Settings → Cloud: screen 1 (Upgrade to Cloud) until the showroom is
/// online, then screen 5 (Cloud & Subscription), plan §4.6.
class CloudSettingsView extends StatelessWidget {
  const CloudSettingsView({super.key});

  static UpgradeCloudController _upgrade() {
    if (Get.isRegistered<UpgradeCloudController>()) return Get.find<UpgradeCloudController>()..load(open: true);
    return Get.put(UpgradeCloudController(
      source: FirestorePlanSource(),
      isLifetime: () => SignedLicense.current.value?.data?.plan == LicensePlan.offline,
      onGoOnline: CloudPane.goOnline,
      checkStatus: () async => (await _account().status()).step,
    ));
  }

  static CloudAccount _account() => CloudAccount(FirebaseCloudAuth(), CloudConnection.trialRequests(),
      pcId: SignedLicense.deviceId, branchId: Get.find<SettingsController>().settings.value?.mainBranchUid ?? '');

  static CloudStatusService _status() => Get.isRegistered<CloudStatusService>()
      ? Get.find<CloudStatusService>()
      : Get.put(
          CloudStatusService(
              read: CloudConnection.subscriptionReader(),
              readProof: CloudConnection.paymentProofs().read,
              workspaceStatus: WorkspaceStatus(CloudConnection.statusWriter())),
          permanent: true);

  static void _subscription(CloudStatusService status, UpgradeCloudController upgrade) {
    if (Get.isRegistered<CloudSubscriptionController>()) return;
    Get.put(CloudSubscriptionController(
      status: status,
      backUp: () async => await GoOnlineBinding.backupBeforeUpload(prefix: 'Backup') ?? (throw StateError('not saved')),
      onGoOnlineAgain: () async {
        // The online copy was deleted: forget it here (the login stays),
        // then Go Online makes a new online showroom with a paid plan.
        await CloudAccount.forgetWorkspace();
        await status.forget();
        if (Get.isRegistered<CloudSyncService>()) await Get.find<CloudSyncService>().syncNow();
        await upgrade.load();
        CloudPane.goOnline();
      },
      turnOff: () async {
        // A plan read while signed out may belong to an online showroom
        // that was removed: only a confirmed one is remembered.
        final account = _account();
        if (!status.signedOut.value) {
          await UpgradeCloudController.rememberPlan(status.subscription.value,
              email: account.auth.currentUser?.email ?? '');
        }
        // The upload of this workspace stays checked: signing in again
        // later goes straight to Connected, no setup again. The phone is
        // told "Cloud off" first, while the login can still write.
        await WorkspaceStatus.turnOff(WorkspaceStatus(CloudConnection.statusWriter()),
            await CloudSyncService.connectedWorkspace(), () => account.signOut(keepUploadApproval: true));
        await status.forget();
        if (Get.isRegistered<CloudSyncService>()) await Get.find<CloudSyncService>().syncNow();
      },
      onTurnedOff: upgrade.load,
      onSignIn: CloudPane.goOnline,
      onPay: CloudPane.pay,
      listPhones: () async {
        final ws = await CloudSyncService.connectedWorkspace();
        return ws == null ? const <PairedPhone>[] : await CloudConnection.pairings().phones(ws);
      },
      revokePhone: (uid) async {
        final ws = await CloudSyncService.connectedWorkspace();
        if (ws != null) await CloudConnection.pairings().revoke(ws, uid);
      },
      onPairPhone: CloudPane.pair,
      phonesTimer: Timer.periodic,
      phoneLimit: PairPhoneBinding.phoneLimit,
      loadOffer: () => CloudOffer.load(FirestorePlanSource()),
      isLifetime: () => SignedLicense.current.value?.data?.plan == LicensePlan.offline,
      onUpgrade: CloudPane.pay,
    ));
  }

  @override
  Widget build(BuildContext context) {
    ensureCloudPane();
    final upgrade = _upgrade();
    final status = _status()..refresh();
    _subscription(status, upgrade);
    Get.find<CloudSubscriptionController>()
      ..loadPhones()
      ..loadPlans();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: CloudPaneHost(
        home: Obx(() => !upgrade.known.value
            ? const SizedBox.shrink()
            : upgrade.stage.value == CloudStage.connected
                ? const CloudSubscriptionPanel()
                : const UpgradeCloudCard()),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
