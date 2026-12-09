import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import '../../domain/cloud_account.dart';
import '../../domain/cloud_offer.dart';
import '../widgets/cloud_plan_picker.dart';
import '../../domain/payment_proof.dart';
import 'pay_controller.dart';
import 'upgrade_cloud_controller.dart';
import '../../domain/cloud_upload.dart';

/// Runs the first upload and the totals check (`CloudUpload.run`).
typedef UploadRunner = Future<CloudUploadResult> Function(void Function(UploadStage) onStage);

/// Screen 2, the Go Online wizard (plan §4.6): Account, Verify email,
/// Free trial, Upload & check, Connected. Everything comes from
/// [CloudAccount.status], so the wizard can be closed and opened again at
/// any step; while it waits for the link click or the approval it asks
/// again every [pollEvery].
class GoOnlineController extends GetxController {
  GoOnlineController({
    required this.account,
    required this.upload,
    this.releaseHold,
    this.onConnected,
    this.fallbackDetails,
    this.loadTrialDays,
    this.loadOffer,
    this.isLifetime,
    this.makePay,
    this.pollEvery = const Duration(seconds: 5),
  });

  /// The Pay form for a paid plan, paid first inside the wizard: it sends
  /// through [store] (the request), opening on [planId] and [period].
  final PayController Function(PaymentProofStore store, String? planId, BillingPeriod period)? makePay;

  /// The plans and the trial length for the plan step (`plans/*`,
  /// `billing/config`); without it only the free trial is offered.
  final Future<CloudOffer> Function()? loadOffer;

  /// This PC has a Lifetime license: plans show the discounted price.
  final bool Function()? isLifetime;

  /// [choice] for the free trial; otherwise a plan id.
  static const trialChoice = 'trial';

  /// The plan chosen on the plan step, kept until it is paid.
  static const chosenPlanKey = UpgradeCloudController.chosenPlanKey;

  final CloudAccount account;
  final UploadRunner upload;

  /// Lets restored data go online (`Publisher.releaseHold`).
  final Future<void> Function()? releaseHold;

  /// The showroom just went online (starts the sync indicator).
  final FutureOr<void> Function()? onConnected;

  /// From the showroom settings, for a login that signed in on this PC
  /// without signing up here.
  final OwnerDetails? fallbackDetails;

  /// `billing/config.trialDays` in the cloud.
  final Future<int?> Function()? loadTrialDays;

  /// Null: no timer (tests call [pollNow]).
  final Duration? pollEvery;

  static const defaultTrialDays = 15;

  final step = GoOnlineStep.account.obs;
  final email = ''.obs;
  final reason = ''.obs;
  final offline = false.obs;
  final busy = false.obs;

  /// The last problem, in plain words ('' = none).
  final error = ''.obs;

  /// A short note after an action, such as "A new link was sent".
  final info = ''.obs;
  final trialDays = defaultTrialDays.obs;

  /// The plans read for the plan step (null: not read, e.g. offline).
  final offer = Rxn<CloudOffer>();

  /// The free trial ([trialChoice]) or a plan id.
  final choice = trialChoice.obs;

  /// The period of the Monthly | 6 Months | Yearly switch.
  final period = BillingPeriod.monthly.obs;

  /// Check now is running (the only spinner while waiting).
  final checking = false.obs;

  /// The Pay form is open inside the wizard (a paid plan, paid first).
  final paying = false.obs;

  /// The paid plan sent with the request ('' = a free trial request).
  final paidPlan = ''.obs;

  final uploading = false.obs;
  final uploadStage = Rxn<UploadStage>();
  final uploadResult = Rxn<CloudUploadResult>();
  final uploadError = ''.obs;

  Timer? _timer;
  bool _trialDaysLoaded = false;
  bool _offerLoaded = false;

  /// The paid plan chosen, or null for the free trial.
  OfferPlan? get chosenPlan =>
      choice.value == trialChoice ? null : offer.value?.plans.where((p) => p.id == choice.value).firstOrNull;

  /// Connected with a paid plan chosen on the plan step: Pay for it next.
  OfferPlan? get planToPay => step.value == GoOnlineStep.connected && paidPlan.value.isEmpty ? chosenPlan : null;

  bool get lifetime => isLifetime?.call() ?? false;

  void choose(String id) => choice.value = id;

  /// [p]'s price for the period shown, for this PC (Lifetime discount included).
  int priceOf(OfferPlan p) {
    final o = offer.value;
    final per = p.periods.contains(shownPeriod) ? shownPeriod : p.periods.first;
    return o == null ? p.priceOf(per) : o.priceFor(p, per, lifetime: lifetime);
  }

  /// The period shown: the one chosen, if some category sells it.
  BillingPeriod get shownPeriod {
    final o = offer.value;
    return o == null ? period.value : CloudPlanPicker.shown(o, period.value);
  }

  Future<void> choosePeriod(BillingPeriod p) async {
    period.value = p;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(UpgradeCloudController.chosenPeriodKey, p.name);
  }

  /// The online copy was deleted on this day (yyyy-MM-dd): no free trial
  /// again, a paid plan makes a new online showroom. Empty otherwise.
  final copyDeletedOn = ''.obs;

  bool get trialAllowed => copyDeletedOn.value.isEmpty;

  /// Without the free trial, the first plan is chosen for the owner.
  void _pickPlanIfNoTrial() {
    final plans = offer.value?.plans ?? const [];
    if (!trialAllowed && choice.value == trialChoice && plans.isNotEmpty) choice.value = plans.first.id;
  }

  /// Stepper item (0-4) for the current step.
  int get stepperIndex => switch (step.value) {
        GoOnlineStep.account || GoOnlineStep.wrongPc => 0,
        GoOnlineStep.verifyEmail => 1,
        GoOnlineStep.requestTrial || GoOnlineStep.waitingApproval || GoOnlineStep.rejected => 2,
        GoOnlineStep.upload => 3,
        GoOnlineStep.connected => 4,
      };

  bool get canApprove => !uploading.value && (uploadResult.value?.allMatch ?? false);

  bool get heldAfterRestore => uploadResult.value?.run.status == PublishStatus.heldAfterRestore;

  /// Words for an upload that did not finish.
  static String uploadMessage(PublishStatus s) => switch (s) {
        PublishStatus.synced => '',
        PublishStatus.offline =>
          'No internet connection. Your data on this PC is unchanged. Connect to the internet and press Retry.',
        PublishStatus.retryLater =>
          'The online copy changed while uploading. Your data on this PC is unchanged. Press Retry.',
        PublishStatus.duplicateIds =>
          'Some records on this PC share an id. Nothing was sent. Restart the app (it repairs them), then press Retry.',
        PublishStatus.heldAfterRestore =>
          'This PC has restored data (from a backup, a checkpoint or a reset). Nothing was sent. '
              'Press "Send this data" to put it online.',
      };

  static const _uploadFailed =
      'The upload did not finish. Your data on this PC is unchanged. Press Retry, and contact your provider if it keeps failing.';

  static const _backupFailed =
      'A backup of this PC could not be saved. Nothing was sent. Check that the disk has free space, then press Retry.';

  static const _mismatch =
      'Some totals do not match. Your data on this PC is unchanged. Press Retry; contact your provider if they still differ.';

  @override
  void onInit() {
    super.onInit();
    restoreSaved().then((_) => refreshStatus());
    final every = pollEvery;
    if (every != null) _timer = Timer.periodic(every, (_) => pollNow());
  }

  @override
  void onClose() {
    _timer?.cancel();
    if (paying.value && Get.isRegistered<PayController>()) Get.delete<PayController>();
    super.onClose();
  }

  bool get _waiting => step.value == GoOnlineStep.verifyEmail || step.value == GoOnlineStep.waitingApproval;

  /// One poll: asks again only while waiting for the link click or the
  /// approval, and never while an action runs.
  Future<void> pollNow() async {
    if (busy.value || !_waiting) return;
    await refreshStatus(quiet: true);
  }

  /// Reads where the owner is from Firebase.
  Future<void> refreshStatus({bool quiet = false}) async {
    if (!_restored) await restoreSaved();
    try {
      await _apply(await account.status());
      if (!quiet) error.value = '';
    } on CloudAccountException catch (e) {
      if (!quiet) error.value = e.message;
    }
    if (step.value == GoOnlineStep.requestTrial || step.value == GoOnlineStep.rejected) await _loadTrialDays();
    if (step.value != GoOnlineStep.account && step.value != GoOnlineStep.verifyEmail) await _loadOffer();
  }

  /// The owner pressed Check now: looks at once and says what is still
  /// missing (the page also looks by itself every few seconds, quietly).
  Future<void> checkNow() async {
    if (checking.value || busy.value) return;
    checking.value = true;
    final before = step.value;
    try {
      await refreshStatus();
      if (step.value == before && error.value.isEmpty) {
        info.value = switch (before) {
          GoOnlineStep.verifyEmail =>
            'Your email is not verified yet. Click the link in the email, then press Check again.',
          GoOnlineStep.waitingApproval => 'Your request is not approved yet. We usually answer within a day.',
          _ => '',
        };
      }
    } finally {
      checking.value = false;
    }
  }

  Future<void> _loadOffer() async {
    final load = loadOffer;
    if (_offerLoaded || load == null) return;
    try {
      final o = await load();
      offer.value = o;
      _pickPlanIfNoTrial();
      if (o.trialDays > 0) trialDays.value = o.trialDays;
      _offerLoaded = true;
      if (choice.value != trialChoice && !o.plans.any((p) => p.id == choice.value)) choice.value = trialChoice;
    } catch (e) {
      debugPrint('Go Online: plans not read: $e');
    }
  }

  bool _restored = false;

  /// Cloud was turned off on a paid plan: the account step is Sign in
  /// ("Welcome back"), with the login's email filled in.
  final returning = Rxn<RememberedPlan>();

  /// The step and the plan from the last time, shown at once when the
  /// wizard opens again; Firebase is asked right after.
  Future<void> restoreSaved() async {
    _restored = true;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(chosenPlanKey);
    if (saved != null && saved.isNotEmpty) choice.value = saved;
    period.value = BillingPeriod.parse(prefs.getString(UpgradeCloudController.chosenPeriodKey)) ?? period.value;
    paidPlan.value = prefs.getString(CloudAccount.paidPlanKey) ?? '';
    returning.value = UpgradeCloudController.readRemembered(prefs);
    final last = GoOnlineStep.values.asNameMap()[prefs.getString(CloudAccount.lastStepKey)];
    if (last != null && step.value == GoOnlineStep.account) step.value = last;
  }

  Future<void> _apply(GoOnlineStatus s) async {
    final was = step.value;
    if (s.step != step.value) info.value = '';
    step.value = s.step;
    email.value = s.email;
    reason.value = s.reason;
    offline.value = s.offline;
    if (!s.offline) {
      paidPlan.value = s.paidPlan;
      copyDeletedOn.value = s.copyDeletedOn;
      _pickPlanIfNoTrial();
      if (was != GoOnlineStep.connected && s.step == GoOnlineStep.connected) {
        await onConnected?.call();
      }
    }
  }

  Future<void> _loadTrialDays() async {
    final load = loadTrialDays;
    if (_trialDaysLoaded || load == null) return;
    try {
      final d = await load();
      if (d != null && d > 0) trialDays.value = d;
      _trialDaysLoaded = true;
    } catch (e) {
      debugPrint('Go Online: trial days not read: $e');
    }
  }

  /// Runs [action]; a [CloudAccountException] becomes [error]. True when it worked.
  Future<bool> _act(Future<void> Function() action) async {
    if (busy.value) return false;
    busy.value = true;
    error.value = '';
    info.value = '';
    try {
      await action();
      return true;
    } on CloudAccountException catch (e) {
      error.value = e.message;
      return false;
    } catch (e) {
      debugPrint('Go Online: $e');
      error.value = 'Something went wrong. Try again.';
      return false;
    } finally {
      busy.value = false;
    }
  }

  Future<bool> signUp(OwnerDetails details, String password) => _act(() async {
        await account.signUp(details, password);
        await _apply(await account.status());
      });

  Future<bool> signIn(String email, String password) => _act(() async {
        await account.signIn(email, password);
        await _apply(await account.status());
        if (step.value == GoOnlineStep.requestTrial || step.value == GoOnlineStep.rejected) {
          _trialDaysLoaded = false;
          await _loadTrialDays();
        }
        // Signed in straight past Verify email: the plan step needs the paid
        // plans too, not only the trial.
        if (step.value != GoOnlineStep.account && step.value != GoOnlineStep.verifyEmail) await _loadOffer();
      });

  Future<void> sendLinkAgain() async {
    if (await _act(account.sendLinkAgain)) info.value = 'A new link was sent to ${email.value}.';
  }

  /// The free trial is asked at once; a paid plan opens the payment first.
  Future<void> requestTrial() async {
    if (choice.value != trialChoice && makePay != null) {
      await _saveChoice();
      startPayment();
      return;
    }
    await _act(() async {
      await _saveChoice();
      await account.requestTrial(details: await _detailsIfNoneSaved());
      await _apply(await account.status());
    });
  }

  Future<void> _saveChoice() async {
    final prefs = await SharedPreferences.getInstance();
    if (choice.value == trialChoice) {
      await prefs.remove(chosenPlanKey);
    } else {
      await prefs.setString(chosenPlanKey, choice.value);
    }
  }

  /// Opens the Pay form for the chosen plan inside the wizard.
  void startPayment() {
    final make = makePay;
    if (make == null) return;
    if (Get.isRegistered<PayController>()) Get.delete<PayController>();
    Get.put<PayController>(make(_RequestPayment(this), choice.value == trialChoice ? null : choice.value, shownPeriod))
        .load();
    error.value = '';
    paying.value = true;
  }

  /// Back from the Pay form to the plans; nothing is sent.
  void cancelPayment() {
    paying.value = false;
    _closePay();
  }

  void _closePay() {
    // The form fades out first; it is removed after.
    Timer(const Duration(milliseconds: 400), () {
      if (!paying.value && Get.isRegistered<PayController>()) Get.delete<PayController>();
    });
  }

  /// The Pay form's Send: the request goes with the payment.
  Future<void> _sendPayment(PaymentProof proof) async {
    choice.value = proof.planId;
    if (proof.period != null) await choosePeriod(proof.period!);
    await _saveChoice();
    await account.requestTrial(details: await _detailsIfNoneSaved(), payment: proof);
    await _apply(await account.status());
    paying.value = false;
    _closePay();
  }

  /// The settings' details when sign up did not happen on this PC.
  Future<OwnerDetails?> _detailsIfNoneSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(CloudAccount.detailsKey);
    if (saved != null) {
      final d = OwnerDetails.fromJson(jsonDecode(saved) as Map<String, dynamic>);
      if (d.showroom.isNotEmpty) return null;
    }
    return fallbackDetails;
  }

  /// Uploads everything and reads the cloud back for the totals check. The
  /// PC data is only read, so Retry is always safe.
  Future<void> startUpload() async {
    if (uploading.value) return;
    uploading.value = true;
    busy.value = true;
    uploadError.value = '';
    uploadResult.value = null;
    try {
      final r = await upload((s) => uploadStage.value = s);
      uploadResult.value = r;
      if (!r.run.synced) {
        uploadError.value = uploadMessage(r.run.status);
      } else if (!r.allMatch) {
        uploadError.value = _mismatch;
      }
    } on CloudBackupException {
      uploadError.value = _backupFailed;
    } catch (e) {
      debugPrint('Go Online upload: $e');
      uploadError.value = _uploadFailed;
    } finally {
      uploading.value = false;
      busy.value = false;
      uploadStage.value = null;
    }
  }

  /// "Send this data": the owner lets restored data go online.
  Future<void> sendRestoredData() async {
    await releaseHold?.call();
    await startUpload();
  }

  /// The owner checked the totals: the showroom is online.
  Future<void> approveTotals() async {
    if (!canApprove) return;
    await account.markUploadApproved();
    step.value = GoOnlineStep.connected;
    await onConnected?.call();
  }

  /// Signs out of the online account (the PC data stays as it is).
  Future<void> useAnotherAccount() => _act(() async {
        await account.signOut();
        uploadResult.value = null;
        uploadError.value = '';
        await _apply(await account.status());
      });
}

/// The Pay form inside the wizard sends the payment with the request
/// (`trial_requests/<uid>`), not to `payment_proofs/` (no workspace yet).
class _RequestPayment implements PaymentProofStore {
  _RequestPayment(this.c);
  final GoOnlineController c;

  @override
  Future<ProofState?> read(String workspace) async => null;

  @override
  Future<void> send(String workspace, PaymentProof proof) => c._sendPayment(proof);
}
// Authored by: Moazzam Samoo
