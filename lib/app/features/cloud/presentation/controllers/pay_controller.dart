import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:showroom_firestore/showroom_firestore.dart';

import '../../domain/cloud_offer.dart';
import '../../domain/payment_proof.dart';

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
  }) : shrink = shrink ?? ((b) => compute(ReceiptImage.shrink, b));

  final Future<CloudOffer> Function() loadOffer;
  final PaymentProofStore store;
  final Future<String?> Function() workspace;
  final bool Function() isLifetime;

  /// The bytes of a picture the owner picks, or null when cancelled.
  final Future<List<int>?> Function() pickImage;
  final Future<Uint8List?> Function(List<int> bytes) shrink;

  /// The plan chosen in Go Online, chosen here first when it is offered.
  String? initialPlanId;

  /// After a proof is sent (refreshes the banner).
  final void Function()? onSent;

  final offer = Rxn<CloudOffer>();
  final loading = false.obs;
  final loadError = ''.obs;
  final plan = Rxn<OfferPlan>();
  final method = Rxn<PayMethod>();
  final tid = ''.obs;
  final image = Rxn<Uint8List>();
  final imageError = ''.obs;
  final picking = false.obs;
  final sending = false.obs;
  final error = ''.obs;

  /// The proof in the cloud, if any.
  final proof = Rxn<ProofState>();

  int? get amount {
    final o = offer.value, p = plan.value;
    return o == null || p == null ? null : o.priceFor(p, lifetime: isLifetime());
  }

  List<String> get details {
    final o = offer.value, m = method.value;
    return o == null || m == null ? const [] : o.accounts.detailsFor(m);
  }

  /// A proof is waiting for the check: no second one.
  bool get waiting => proof.value?.status == ProofStatus.sent;

  String? get rejectedReason => proof.value?.status == ProofStatus.rejected ? proof.value!.reason : null;

  Future<void> load() async {
    loading.value = true;
    loadError.value = '';
    try {
      final ws = await workspace();
      final o = await loadOffer();
      final p = ws == null ? null : await store.read(ws);
      offer.value = o;
      proof.value = p;
      final wanted = o.plans.where((x) => x.id == initialPlanId).firstOrNull;
      initialPlanId = null;
      if (wanted != null) {
        plan.value = wanted;
      } else if (plan.value == null || !o.plans.any((x) => x.id == plan.value!.id)) {
        plan.value = o.plans.firstOrNull;
      }
      final ways = o.accounts.methods;
      if (!ways.contains(method.value)) method.value = ways.firstOrNull;
    } catch (e) {
      debugPrint('Pay / Renew not loaded: $e');
      loadError.value = _offline(e)
          ? 'No internet. The plans could not be loaded; try again when this PC is online.'
          : 'The plans could not be loaded. Try again.';
    } finally {
      loading.value = false;
    }
  }

  void choosePlan(OfferPlan p) => plan.value = p;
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
    final p = plan.value, m = method.value, price = amount;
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
              planId: p.id, planName: p.name, amountPkr: price, method: m, tid: tid.value, image: image.value));
      proof.value = ProofState(status: ProofStatus.sent, tid: tid.value.trim(), amountPkr: price);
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
