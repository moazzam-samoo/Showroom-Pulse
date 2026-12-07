import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';

import '../../data/cloud_connection.dart';
import '../../data/firebase_cloud.dart';
import '../../domain/cloud_account.dart';
import '../../domain/cloud_offer.dart';
import '../../domain/cloud_status_service.dart';
import '../../domain/workspace_status.dart';
import '../controllers/pay_controller.dart';

/// Pay / Renew (screen 3) with the real Firebase pieces.
class PayBinding {
  static PayController build([String? planId, BillingPeriod? period]) => PayController(
        loadOffer: () => CloudOffer.load(FirestorePlanSource()),
        store: CloudConnection.paymentProofs(),
        workspace: CloudAccount.savedWorkspace,
        isLifetime: () => SignedLicense.current.value?.data?.plan == LicensePlan.offline,
        pickImage: pickReceipt,
        initialPlanId: planId,
        initialPeriod: period,
        workspaceStatus: WorkspaceStatus(CloudConnection.statusWriter()),
        subscription: () =>
            Get.isRegistered<CloudStatusService>() ? Get.find<CloudStatusService>().subscription.value : null,
        onSent: () {
          if (Get.isRegistered<CloudStatusService>()) Get.find<CloudStatusService>().refresh();
        },
      );

  static Future<List<int>?> pickReceipt() async {
    final picked = await FilePicker.platform.pickFiles(
      dialogTitle: 'Choose a picture of the receipt',
      type: FileType.image,
    );
    final path = picked?.files.single.path;
    return path == null ? null : File(path).readAsBytes();
  }
}
// Authored by: Moazzam Samoo
