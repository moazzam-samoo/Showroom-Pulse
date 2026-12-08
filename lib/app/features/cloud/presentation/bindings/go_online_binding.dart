import 'dart:async';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';
import 'package:tahir_showroom/app/core/services/backup_service.dart';
import 'package:tahir_showroom/app/core/services/file_service.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/settings/presentation/controllers/settings_controller.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import '../../data/cloud_connection.dart';
import '../../data/firebase_cloud.dart';
import '../../domain/cloud_account.dart';
import '../../domain/cloud_offer.dart';
import '../../domain/cloud_status_service.dart';
import '../../domain/cloud_sync_service.dart';
import '../../domain/cloud_upload.dart';
import '../../domain/workspace_status.dart';
import '../controllers/go_online_controller.dart';
import '../controllers/pay_controller.dart';
import 'pay_binding.dart';

/// The Go Online wizard with the real Firebase pieces.
class GoOnlineBinding {
  /// Plan §12: a full backup before the first upload, in
  /// `ShowroomPulse/Backups/` (null when it could not be saved).
  static Future<String?> backupBeforeUpload({String prefix = 'Before_Go_Online'}) {
    final files = Get.find<FileService>();
    final stamp = DateFormat('yyyy-MM-dd_HHmmss').format(DateTime.now());
    return BackupService(Get.find<IsarService>(), files)
        .exportBackupTo(p.join(files.rootPath, 'Backups', '${prefix}_$stamp.showroompulse'));
  }

  static GoOnlineController build() {
    final settings = Get.find<SettingsController>().settings.value;
    final hold = Get.find<FileService>().cloudPublishHoldMarker;
    return GoOnlineController(
      account: CloudAccount(FirebaseCloudAuth(), CloudConnection.trialRequests(),
          pcId: SignedLicense.deviceId, branchId: settings?.mainBranchUid ?? ''),
      upload: (onStage) async {
        final ws = await CloudAccount.savedWorkspace();
        if (ws == null) throw StateError('No workspace yet');
        final investment =
            Get.isRegistered<InvestmentService>() ? Get.find<InvestmentService>() : Get.put(InvestmentService());
        return CloudUpload(Get.find<IsarService>().isar, investment, CloudConnection.store(),
                workspace: ws, holdMarker: hold, backup: backupBeforeUpload)
            .run(onStage: onStage);
      },
      releaseHold: () => Publisher.releaseHold(hold),
      onConnected: () async {
        final ws = await CloudSyncService.connectedWorkspace();
        await WorkspaceStatus.turnOn(WorkspaceStatus(CloudConnection.statusWriter()), ws);
        if (Get.isRegistered<CloudSyncService>()) unawaited(Get.find<CloudSyncService>().syncNow());
        if (Get.isRegistered<CloudStatusService>()) unawaited(Get.find<CloudStatusService>().refresh());
      },
      fallbackDetails: settings == null
          ? null
          : OwnerDetails(
              showroom: settings.showroomName,
              owner: settings.ownerName ?? '',
              phone: settings.showroomPhone ?? '',
              email: ''),
      loadTrialDays: cloudTrialDays,
      loadOffer: () => CloudOffer.load(FirestorePlanSource()),
      isLifetime: () => SignedLicense.current.value?.data?.plan == LicensePlan.offline,
      makePay: (store, planId, period) => PayController(
        loadOffer: () => CloudOffer.load(FirestorePlanSource()),
        store: store,
        workspace: () async => 'request', // no workspace before approval
        isLifetime: () => SignedLicense.current.value?.data?.plan == LicensePlan.offline,
        pickImage: PayBinding.pickReceipt,
        initialPlanId: planId,
        initialPeriod: period,
      ),
    );
  }
}
// Authored by: Moazzam Samoo
