import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/cloud_account.dart';
import '../../domain/cloud_offer.dart';
import '../../domain/cloud_sync_service.dart';

/// Where this PC is with Go Online.
enum CloudStage { notStarted, inProgress, connected }

/// Screen 1, the Upgrade to Cloud card in Settings (plan §4.6, W1).
class UpgradeCloudController extends GetxController {
  UpgradeCloudController({required this.source, required this.isLifetime, required this.onGoOnline});

  final PlanSource source;

  /// This PC holds a Lifetime (offline) license: plans get the discount.
  final bool Function() isLifetime;
  final void Function() onGoOnline;

  final loading = false.obs;
  final offline = false.obs;
  final offer = Rxn<CloudOffer>();
  final stage = CloudStage.notStarted.obs;

  /// Where Go Online stopped on this PC (while [stage] is in progress).
  final lastStep = Rxn<GoOnlineStep>();

  /// What is next, in plain words, for the half-way card.
  static String nextText(GoOnlineStep? s) => switch (s) {
        GoOnlineStep.verifyEmail => 'Verify your email: click the link we sent, then open Go Online.',
        GoOnlineStep.requestTrial => 'Choose your plan to continue.',
        GoOnlineStep.waitingApproval => 'Waiting for approval. We usually answer within a day.',
        GoOnlineStep.rejected => 'Your request was not approved. Open Go Online to see why.',
        GoOnlineStep.upload => 'Approved. Upload your data and check the totals.',
        GoOnlineStep.wrongPc => 'This online account belongs to another PC.',
        _ => 'Sign in to your online account to continue.',
      };

  bool get lifetime => isLifetime();

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    loading.value = true;
    final prefs = await SharedPreferences.getInstance();
    lastStep.value = GoOnlineStep.values.asNameMap()[prefs.getString(CloudAccount.lastStepKey)];
    stage.value = await CloudSyncService.connectedWorkspace() != null
        ? CloudStage.connected
        : (prefs.getString(CloudAccount.lastStepKey) != null || prefs.getString(CloudAccount.workspaceKey) != null)
            ? CloudStage.inProgress
            : CloudStage.notStarted;
    try {
      offer.value = await CloudOffer.load(source).timeout(const Duration(seconds: 15));
      offline.value = false;
    } catch (e) {
      debugPrint('Cloud plans not read: $e');
      offline.value = true;
    } finally {
      loading.value = false;
    }
  }
}
// Authored by: Moazzam Samoo
