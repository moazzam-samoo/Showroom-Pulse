import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/cloud_account.dart';
import '../../domain/cloud_offer.dart';
import '../../domain/cloud_subscription.dart';
import '../../domain/cloud_sync_service.dart';

/// Where this PC is with Go Online.
enum CloudStage { notStarted, inProgress, connected }

/// Screen 1, the Upgrade to Cloud card in Settings (plan §4.6, W1).
class UpgradeCloudController extends GetxController {
  UpgradeCloudController({required this.source, required this.isLifetime, required this.onGoOnline, this.checkStatus});

  /// Asks Firebase where Go Online really is (a login deleted online starts
  /// over); null in tests that only read the saved step.
  final Future<GoOnlineStep?> Function()? checkStatus;

  final PlanSource source;

  /// This PC holds a Lifetime (offline) license: plans get the discount.
  final bool Function() isLifetime;
  final void Function() onGoOnline;

  final loading = false.obs;
  final offline = false.obs;
  final offer = Rxn<CloudOffer>();
  final stage = CloudStage.notStarted.obs;

  /// The plan chosen on the card: the free trial ([trialChoice]) or a plan
  /// id. Kept in prefs so Go Online opens with it chosen.
  final choice = trialChoice.obs;
  static const trialChoice = 'trial';
  static const chosenPlanKey = 'cloud_chosen_plan';

  /// The period of the Monthly | 6 Months | Yearly switch, kept for Go Online.
  final period = BillingPeriod.monthly.obs;
  static const chosenPeriodKey = 'cloud_chosen_period';

  /// The paid plan kept when Cloud was turned off ("Pro · Yearly" and its
  /// last paid day): no free trial is offered then, only signing in again.
  static const rememberedPlanKey = 'cloud_remembered_plan';
  final remembered = Rxn<RememberedPlan>();

  OfferPlan? get chosenPlan =>
      choice.value == trialChoice ? null : offer.value?.plans.where((p) => p.id == choice.value).firstOrNull;

  /// The period shown (the one chosen, if some category sells it).
  BillingPeriod get shownPeriod {
    final o = offer.value;
    if (o == null) return period.value;
    final ps = o.periods;
    return ps.contains(period.value) || ps.isEmpty ? period.value : ps.first;
  }

  Future<void> choosePeriod(BillingPeriod p) async {
    period.value = p;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(chosenPeriodKey, p.name);
  }

  /// Before Cloud is turned off: keeps a paid plan ([sub]) for the card.
  static Future<void> rememberPlan(CloudSubscription? sub, {String email = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final until = sub?.paidUntil;
    if (sub == null || until == null || sub.planName.isEmpty) return;
    await prefs.setString(
        rememberedPlanKey,
        jsonEncode({
          'plan': sub.planLabel,
          'paidUntil': until.toIso8601String().substring(0, 10),
          'name': sub.planName,
          if (sub.phones != null) 'phones': sub.phones,
          if (sub.branches != null) 'branches': sub.branches,
          if (sub.staff != null) 'staff': sub.staff,
          'priority': sub.prioritySupport,
          if (email.isNotEmpty) 'email': email,
        }));
  }

  static RememberedPlan? readRemembered(SharedPreferences prefs) =>
      RememberedPlan.fromJson(prefs.getString(rememberedPlanKey));

  Future<void> choose(String id) async {
    choice.value = id;
    final prefs = await SharedPreferences.getInstance();
    if (id == trialChoice) {
      await prefs.remove(chosenPlanKey);
    } else {
      await prefs.setString(chosenPlanKey, id);
    }
  }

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
    load(open: true);
  }

  /// Before approval the plan can still be changed on the card.
  bool get canChoosePlan => switch (lastStep.value) {
        null ||
        GoOnlineStep.account ||
        GoOnlineStep.verifyEmail ||
        GoOnlineStep.requestTrial ||
        GoOnlineStep.rejected ||
        GoOnlineStep.waitingApproval =>
          true,
        _ => false,
      };

  /// False until [stage] has been worked out once (the view shows nothing
  /// rather than the wrong card).
  final known = false.obs;

  void _stageFrom(SharedPreferences prefs, bool online) {
    lastStep.value = GoOnlineStep.values.asNameMap()[prefs.getString(CloudAccount.lastStepKey)];
    choice.value = prefs.getString(chosenPlanKey) ?? trialChoice;
    period.value = BillingPeriod.parse(prefs.getString(chosenPeriodKey)) ?? BillingPeriod.monthly;
    if (online) unawaited(prefs.remove(rememberedPlanKey));
    final r = online ? null : readRemembered(prefs);
    remembered.value = r != null && !r.paidUntil.isBefore(DateTime.now().subtract(const Duration(days: 1))) ? r : null;
    stage.value = online
        ? CloudStage.connected
        : (prefs.getString(CloudAccount.lastStepKey) != null || prefs.getString(CloudAccount.workspaceKey) != null)
            ? CloudStage.inProgress
            : CloudStage.notStarted;
  }

  /// [open]: Settings → Cloud was just opened. Go Online left half way
  /// opens again at once, where it stopped (the wizard checks Firebase).
  Future<void> load({bool open = false}) async {
    loading.value = true;
    final prefs = await SharedPreferences.getInstance();
    // The stage is worked out from this PC first, so the right card shows
    // at once; the online check below only corrects it.
    final online = await CloudSyncService.connectedWorkspace() != null;
    _stageFrom(prefs, online);
    known.value = true;
    if (open && prefs.getString(CloudAccount.lastStepKey) != null && !online) {
      stage.value = CloudStage.inProgress;
      onGoOnline();
    }
    final check = checkStatus;
    if (!online && check != null && prefs.getString(CloudAccount.lastStepKey) != null) {
      try {
        await check().timeout(const Duration(seconds: 15));
      } catch (e) {
        debugPrint('Go Online status not read: $e');
      }
      _stageFrom(prefs, await CloudSyncService.connectedWorkspace() != null);
    }
    try {
      offer.value = await CloudOffer.load(source).timeout(const Duration(seconds: 15));
      offline.value = false;
      if (chosenPlan == null) choice.value = trialChoice;
    } catch (e) {
      debugPrint('Cloud plans not read: $e');
      offline.value = true;
    } finally {
      loading.value = false;
    }
  }
}
/// A paid plan remembered on this PC after Turn off Cloud: shown on the
/// "Cloud is off" card, and its login email fills in Sign in.
class RememberedPlan {
  const RememberedPlan({
    required this.plan,
    required this.paidUntil,
    this.name = '',
    this.phones,
    this.branches,
    this.staff,
    this.prioritySupport = false,
    this.email = '',
  });

  /// "Max · 6 Months".
  final String plan;
  final DateTime paidUntil;

  /// The category name ("Max"), for the badge.
  final String name;
  final int? phones;
  final int? branches;
  final int? staff;
  final bool prioritySupport;
  final String email;

  static RememberedPlan? fromJson(String? json) {
    try {
      final m = jsonDecode(json ?? '') as Map<String, dynamic>;
      int? i(String k) => m[k] is int ? m[k] as int : null;
      final plan = m['plan'] as String;
      return RememberedPlan(
        plan: plan,
        paidUntil: DateTime.parse('${m['paidUntil']}T00:00:00'),
        name: m['name'] as String? ?? plan.split(' · ').first,
        phones: i('phones'),
        branches: i('branches'),
        staff: i('staff'),
        prioritySupport: m['priority'] == true,
        email: m['email'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}
// Authored by: Moazzam Samoo
