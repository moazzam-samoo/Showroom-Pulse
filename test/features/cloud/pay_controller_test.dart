import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_offer.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';
import 'package:tahir_showroom/app/features/cloud/domain/payment_proof.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/pay_controller.dart';

/// A `payment_proofs/<ws>` store in memory, like the rules see it.
class MemoryProofs implements PaymentProofStore {
  final docs = <String, Map<String, Object?>>{};
  Object? fail;

  @override
  Future<ProofState?> read(String ws) async {
    if (fail != null) throw fail!;
    return ProofState.fromDoc(docs[ws]);
  }

  @override
  Future<void> send(String ws, PaymentProof proof) async {
    if (fail != null) throw fail!;
    final before = docs[ws]?['status'];
    if (before == 'sent') throw const FirestoreException(403, 'denied', 'send payment proof');
    docs[ws] = proof.toFields();
  }
}

CloudOffer testOffer({bool accounts = true}) => CloudOffer.from({
      'm': {
        'name': 'Monthly',
        'prices': {'monthly': 3000},
        'active': true,
        'order': 0
      },
      'y': {
        'name': 'Yearly',
        'prices': {'monthly': 30000},
        'active': true,
        'order': 1
      },
    }, {
      'lifetimeDiscountPercent': 20,
      if (accounts) ...{
        'jazzCash': '0300-1234567',
        'easyPaisa': '0345-7654321',
        'accountNumber': 'PK00MEZN0000',
        'bankName': 'Meezan Bank'
      },
    });

/// Screen 3, Pay / Renew (plan §4.6, W2b).
void main() {
  late MemoryProofs proofs;
  late int sentCalls;
  late List<int>? picked;
  late bool lifetime;
  late CloudOffer offer;
  late Object? offerFail;

  PayController make() => PayController(
        loadOffer: () async {
          if (offerFail != null) throw offerFail!;
          return offer;
        },
        store: proofs,
        workspace: () async => 'ws-1',
        isLifetime: () => lifetime,
        pickImage: () async => picked,
        shrink: (b) async => b.length > 3 ? Uint8List.fromList(b.sublist(0, 3)) : null,
        onSent: () => sentCalls++,
      );

  setUp(() {
    proofs = MemoryProofs();
    sentCalls = 0;
    picked = null;
    lifetime = false;
    offer = testOffer();
    offerFail = null;
  });

  test('loads the plans and the ways to pay; the first of each is chosen', () async {
    final c = make();
    await c.load();
    expect(c.plan.value!.name, 'Monthly');
    expect(c.method.value, PayMethod.jazzCash);
    expect(c.amount, 3000);
    expect(c.details.map((d) => '${d.label}: ${d.value}'), ['JazzCash number: 0300-1234567']);
  });

  test('a Lifetime PC pays the discounted price', () async {
    lifetime = true;
    final c = make();
    await c.load();
    c.choosePlan(c.offer.value!.plans[1]);
    expect(c.amount, 24000);
  });

  test('the TID is required; nothing is sent without it', () async {
    final c = make();
    await c.load();
    c.tid.value = '  ';
    await c.submit();
    expect(c.error.value, contains('transaction ID'));
    expect(proofs.docs, isEmpty);
  });

  test('send: the plan, amount, way and TID; then the payment is being checked', () async {
    final c = make();
    await c.load();
    c.choosePlan(c.offer.value!.plans[1]);
    c.chooseMethod(PayMethod.bank);
    c.tid.value = 'TX-998877';
    await c.submit();
    expect(proofs.docs['ws-1'], {
      'planId': 'y',
      'planName': 'Yearly',
      'period': 'monthly',
      'kind': 'firstPlan',
      'amountPkr': 30000,
      'method': 'bank',
      'tid': 'TX-998877',
      'status': 'sent',
    });
    expect(c.proof.value!.status, ProofStatus.sent);
    expect(c.error.value, '');
    expect(sentCalls, 1);
  });

  test('the picture is optional; when picked it is made small and sent', () async {
    final c = make();
    await c.load();
    picked = [9, 8, 7, 6, 5];
    await c.pickReceipt();
    expect(c.image.value, [9, 8, 7]);
    c.tid.value = 'T1';
    await c.submit();
    expect(proofs.docs['ws-1']!['image'], 'CQgH');
    c.removeReceipt();
    expect(c.image.value, isNull);
  });

  test('a file that is not a picture is refused with a message', () async {
    final c = make();
    await c.load();
    picked = [1];
    await c.pickReceipt();
    expect(c.image.value, isNull);
    expect(c.imageError.value, contains('picture'));
  });

  test('a proof already waiting: the screen says so and does not offer a second one', () async {
    proofs.docs['ws-1'] = {'status': 'sent', 'tid': 'T0', 'amountPkr': 3000};
    final c = make();
    await c.load();
    expect(c.waiting, isTrue);
  });

  test('a rejected proof shows the reason; sending again is allowed', () async {
    proofs.docs['ws-1'] = {'status': 'rejected', 'reason': 'TID not found', 'tid': 'T0'};
    final c = make();
    await c.load();
    expect((c.waiting, c.rejectedReason), (false, 'TID not found'));
    c.tid.value = 'T1';
    await c.submit();
    expect(proofs.docs['ws-1']!['tid'], 'T1');
  });

  test('offline: nothing sent, a plain message, the form is kept', () async {
    final c = make();
    await c.load();
    c.tid.value = 'T1';
    proofs.fail = const SocketException('down');
    await c.submit();
    expect(c.error.value, contains('No internet'));
    expect(c.tid.value, 'T1');
    expect(c.proof.value, isNull);
  });

  test('signed out of the online account: says to sign in, not "try again"', () async {
    proofs.fail = const NotSignedInException();
    final c = make();
    await c.load();
    expect(c.loadError.value, contains('Sign in'));
    expect(c.signedOut.value, isTrue);
  });

  test('plans not loaded: a message and Try again', () async {
    offerFail = const SocketException('down');
    final c = make();
    await c.load();
    expect(c.loadError.value, contains('internet'));
    offerFail = null;
    await c.load();
    expect((c.loadError.value, c.plan.value!.name), ('', 'Monthly'));
  });

  test('no way to pay set yet: says so, nothing can be sent', () async {
    offer = testOffer(accounts: false);
    final c = make();
    await c.load();
    expect(c.method.value, isNull);
    c.tid.value = 'T1';
    await c.submit();
    expect(c.error.value, contains('how you paid'));
    expect(proofs.docs, isEmpty);
  });

  group('categories and periods', () {
    final cats = CloudOffer.from({
      'basic': {
        'name': 'Basic',
        'order': 1,
        'prices': {'monthly': 1500, 'yearly': 14000},
        'active': true
      },
      'pro': {
        'name': 'Pro',
        'order': 2,
        'prices': {'monthly': 3000, 'yearly': 28000},
        'active': true
      },
      'max': {
        'name': 'Max',
        'order': 3,
        'prices': {'monthly': 5000, 'yearly': 48000},
        'active': true
      },
    }, {
      'jazzCash': '0300-1234567'
    });
    CloudSubscription? sub;

    PayController makeCats({String? planId, BillingPeriod? period}) => PayController(
          loadOffer: () async => cats,
          store: proofs,
          workspace: () async => 'ws-1',
          isLifetime: () => false,
          pickImage: () async => null,
          subscription: () => sub,
          clock: () => DateTime(2026, 12, 20),
          initialPlanId: planId,
          initialPeriod: period,
        );

    setUp(() => sub = null);

    test('the period switch: the price of the chosen period, sent with the proof', () async {
      final c = makeCats(planId: 'pro');
      await c.load();
      expect(c.amount, 3000);
      c.choosePeriod(BillingPeriod.yearly);
      expect(c.amount, 28000);
      c
        ..chooseMethod(PayMethod.jazzCash)
        ..tid.value = 'T1';
      await c.submit();
      expect((proofs.docs['ws-1']!['period'], proofs.docs['ws-1']!['kind'], proofs.docs['ws-1']!['amountPkr']),
          ('yearly', 'firstPlan', 28000));
    });

    test('opened on a plan and period (Upgrade on Your plan): both are chosen', () async {
      final c = makeCats(planId: 'max', period: BillingPeriod.yearly);
      await c.load();
      expect((c.plan.value!.id, c.period.value, c.amount), ('max', BillingPeriod.yearly, 48000));
    });

    test('mid-plan: the own category renews, higher ones upgrade with the credit, lower ones are not offered',
        () async {
      sub = CloudSubscription.fromDoc({
        'trialEndsAt': '2026-11-20',
        'deleteAt': '2026-11-25',
        'paidFrom': '2026-12-05',
        'paidUntil': '2027-01-04',
        'planId': 'pro',
        'planName': 'Pro',
        'period': 'monthly',
        'pricePaidPkr': 3000,
      });
      final c = makeCats();
      await c.load();
      expect(c.plans.map((p) => p.id), ['pro', 'max']);
      expect(c.plan.value!.id, 'pro', reason: 'Renew is the first choice');
      expect((c.quote!.kind, c.amount), (PaymentKind.renew, 3000));
      c.choosePlan(c.plans.last);
      expect((c.quote!.kind, c.quote!.creditPkr, c.amount), (PaymentKind.upgrade, 1500, 3500));
      c
        ..chooseMethod(PayMethod.jazzCash)
        ..tid.value = 'T2';
      await c.submit();
      expect((proofs.docs['ws-1']!['kind'], proofs.docs['ws-1']!['creditPkr'], proofs.docs['ws-1']!['amountPkr']),
          ('upgrade', 1500, 3500));
    });
  });
}
// Authored by: Moazzam Samoo
