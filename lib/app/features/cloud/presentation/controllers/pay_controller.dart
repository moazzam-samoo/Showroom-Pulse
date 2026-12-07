import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:tahir_showroom/app/core/utils/price_formatter.dart';

import '../../domain/cloud_offer.dart';
import '../../domain/cloud_subscription.dart';
import '../../domain/payment_proof.dart';
import '../../domain/workspace_status.dart';

/// Screen 3, Pay / Renew (plan §4.6, W2b): choose a plan, pay by JazzCash,
/// EasyPaisa or bank outside the app, then send the TID (and a picture of
/// the receipt if wanted). The developer checks it in the License Manager.
class PayController extends GetxController {
  PayController({
    required this.loadOffer,
    required this.store,
    required this.workspace,
    required this.isLifetime,
    required this.pickImage,
    Future<Uint8List?> Function(List<int> bytes)? shrink,
    this.onSent,
    this.initialPlanId,
    this.initialPeriod,
    this.subscription,
    this.workspaceStatus,
    DateTime Function()? clock,
  })  : clock = clock ?? DateTime.now,
        shrink = shrink ?? ((b) => compute(ReceiptImage.shrink, b));

  final Future<CloudOffer> Function() loadOffer;
  final PaymentProofStore store;
  final Future<String?> Function() workspace;
  final bool Function() isLifetime;

  /// The bytes of a picture the owner picks, or null when cancelled.
  final Future<List<int>?> Function() pickImage;
  final Future<Uint8List?> Function(List<int> bytes) shrink;

  /// The plan chosen in Go Online, chosen here first when it is offered.
  String? initialPlanId;

  /// The period chosen in Go Online or on Your plan.
  BillingPeriod? initialPeriod;

  /// The running subscription (null before Go Online): the own category
  /// renews, a higher one is an upgrade with the credit, a lower one waits.
  final CloudSubscription? Function()? subscription;
  final DateTime Function() clock;

  /// Tells the phone "payment being checked" (plan Task 1b).
  final WorkspaceStatus? workspaceStatus;

  /// After a proof is sent (refreshes the banner).
  final void Function()? onSent;

  final offer = Rxn<CloudOffer>();
  final loading = false.obs;
  final loadError = ''.obs;

  /// The online account is signed out (or its login was removed): paying
  /// needs it, so the screen asks to sign in first.
  final signedOut = false.obs;
  final plan = Rxn<OfferPlan>();
  final period = BillingPeriod.monthly.obs;
  final method = Rxn<PayMethod>();
  final tid = ''.obs;
  final image = Rxn<Uint8List>();
  final imageError = ''.obs;
  final picking = false.obs;
  final sending = false.obs;
  final error = ''.obs;

  /// The proof in the cloud, if any.
  final proof = Rxn<ProofState>();

  /// The categories offered here: none lower than a plan still running.
  List<OfferPlan> get plans {
    final o = offer.value;
    if (o == null) return const [];
    final sub = subscription?.call();
    return [
      for (final p in o.plans)
        if (sub == null ||
            o.quote(sub, p, _periodFor(p), today: clock(), lifetime: false).kind != PaymentKind.lowerTooEarly)
          p,
    ];
  }

  BillingPeriod _periodFor(OfferPlan p) => p.periods.contains(period.value) ? period.value : p.periods.first;

  /// Renew, upgrade (with the credit) or a first plan, for the choice.
  PaymentQuote? get quote {
    final o = offer.value, p = plan.value;
    if (o == null || p == null || p.priceOf(period.value) <= 0) return null;
    return o.quote(subscription?.call(), p, period.value, today: clock(), lifetime: isLifetime());
  }

  /// What to send: the price, less an upgrade's credit.
  int? get amount => quote?.duePkr;

  /// The note on a category's card: "Renew", or what an upgrade costs today.
  String? noteFor(OfferPlan p, BillingPeriod per) {
    final o = offer.value, sub = subscription?.call();
    if (o == null || sub?.paidUntil == null) return null;
    final q = o.quote(sub, p, per, today: clock(), lifetime: isLifetime());
    return switch (q.kind) {
      PaymentKind.renew when p.id == sub!.planId => 'Renew',
      PaymentKind.upgrade => '${_rs(q.duePkr)} today, ${_rs(q.creditPkr)} credit',
      _ => null,
    };
  }

  static String _rs(int v) => PriceFormatter.formatPKR(v.toDouble());

  void choosePeriod(BillingPeriod p) {
    period.value = p;
    final cur = plan.value;
    if (cur != null && cur.priceOf(p) <= 0) {
      plan.value = plans.where((x) => x.priceOf(p) > 0).firstOrNull ?? cur;
    }
  }

  List<PayDetail> get details {
    final o = offer.value, m = method.value;
    return o == null || m == null ? const [] : o.accounts.detailsFor(m);
  }

  /// A proof is waiting for the check: no second one.
  bool get waiting => proof.value?.status == ProofStatus.sent;

  String? get rejectedReason => proof.value?.status == ProofStatus.rejected ? proof.value!.reason : null;

  Future<void> load() async {
    loading.value = true;
    loadError.value = '';
    signedOut.value = false;
    try {
      final ws = await workspace();
      final o = await loadOffer();
      final p = ws == null ? null : await store.read(ws);
      offer.value = o;
      proof.value = p;
      final sub = subscription?.call();
      final wantedPeriod = initialPeriod ?? sub?.period;
      if (wantedPeriod != null && o.periods.contains(wantedPeriod)) {
        period.value = wantedPeriod;
      } else if (!o.periods.contains(period.value) && o.periods.isNotEmpty) {
        period.value = o.periods.first;
      }
      final shown = plans;
      final wanted = shown.where((x) => x.id == (initialPlanId ?? sub?.planId)).firstOrNull;
      initialPlanId = null;
      initialPeriod = null;
      if (wanted != null) {
        plan.value = wanted;
      } else if (plan.value == null || !shown.any((x) => x.id == plan.value!.id)) {
        plan.value = shown.where((x) => x.priceOf(period.value) > 0).firstOrNull ?? shown.firstOrNull;
      }
      final chosen = plan.value;
      if (chosen != null && chosen.priceOf(period.value) <= 0 && chosen.periods.isNotEmpty) {
        period.value = chosen.periods.first;
      }
      final ways = o.accounts.methods;
      if (!ways.contains(method.value)) method.value = ways.firstOrNull;
    } catch (e) {
      debugPrint('Pay / Renew not loaded: $e');
      signedOut.value = e is NotSignedInException;
      loadError.value = signedOut.value
          ? 'This PC is signed out of its online account. Sign in again in Settings → Cloud, then pay.'
          : _offline(e)
          ? 'No internet. The plans could not be loaded; try again when this PC is online.'
          : 'The plans could not be loaded. Try again.';
    } finally {
      loading.value = false;
    }
  }

  void choosePlan(OfferPlan p) {
    plan.value = p;
    if (p.priceOf(period.value) <= 0 && p.periods.isNotEmpty) period.value = p.periods.first;
  }

  void chooseMethod(PayMethod m) => method.value = m;

  Future<void> pickReceipt() async {
    if (picking.value) return;
    picking.value = true;
    imageError.value = '';
    try {
      final bytes = await pickImage();
      if (bytes == null) return;
      final small = await shrink(bytes);
      if (small == null) {
        imageError.value = 'This file is not a picture we can use. Choose a JPG or PNG photo of the receipt.';
        return;
      }
      image.value = small;
    } finally {
      picking.value = false;
    }
  }

  void removeReceipt() {
    image.value = null;
    imageError.value = '';
  }

  Future<void> submit() async {
    if (sending.value) return;
    error.value = '';
    final p = plan.value, m = method.value, q = quote, price = amount;
    if (p == null || price == null) {
      error.value = 'Choose a plan.';
      return;
    }
    if (m == null) {
      error.value = 'Choose how you paid.';
      return;
    }
    if (tid.value.trim().isEmpty) {
      error.value = 'Enter the transaction ID (TID) from the payment message.';
      return;
    }
    sending.value = true;
    try {
      final ws = await workspace();
      if (ws == null) {
        error.value = 'This PC is not online. Open Settings → Cloud.';
        return;
      }
      await store.send(
          ws,
          PaymentProof(
            planId: p.id,
            planName: p.name,
            period: period.value,
            kind: q?.kind,
            creditPkr: q?.creditPkr ?? 0,
            amountPkr: price,
            method: m,
            tid: tid.value,
            image: image.value,
          ));
      proof.value = ProofState(status: ProofStatus.sent, tid: tid.value.trim(), amountPkr: price);
      await workspaceStatus?.proof(ws, const ProofState(status: ProofStatus.sent));
      onSent?.call();
    } catch (e) {
      debugPrint('Payment proof not sent: $e');
      error.value = e is FirestoreException && (e.status == 403 || e.status == 401)
          ? 'The cloud did not take it. A payment may already be waiting for the check; '
              'open this screen again to see.'
          : _offline(e)
              ? 'No internet. Nothing was sent; try again when this PC is online.'
              : 'The payment details were not sent. Try again.';
    } finally {
      sending.value = false;
    }
  }

  static bool _offline(Object e) => e is SocketException || e is TimeoutException;
}
// Authored by: Moazzam Samoo
