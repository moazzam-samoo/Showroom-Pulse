import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/payment_ledger.dart';
import 'package:license_admin/payment_proof_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:test/test.dart';

class _ProofScanStore extends MemoryDocStore {
  Future<void> Function()? afterProofsListed;

  @override
  Future<List<StoredDoc>> list(String collectionPath) async {
    final result = await super.list(collectionPath);
    if (collectionPath == 'payment_proofs') await afterProofsListed?.call();
    return result;
  }
}

/// Screen 3's other side (plan §4.6): the owner's payment proof in
/// `payment_proofs/<ws>`, checked in the License Manager.
void main() {
  late _ProofScanStore store;
  late PlanRepository plans;
  late SubscriptionRepository subs;
  late PaymentProofRepository proofs;
  var today = DateTime.utc(2026, 12, 25);
  late String ws;
  late String monthly;

  setUp(() async {
    today = DateTime.utc(2026, 12, 25);
    store = _ProofScanStore();
    plans = PlanRepository(store, clock: () => today);
    subs = SubscriptionRepository(store, plans, clock: () => today);
    proofs = PaymentProofRepository(store, subs, clock: () => today);
    monthly = (await plans.add(const PlanInput(name: 'Monthly', prices: {BillingPeriod.monthly: 3000}))).id;
    ws = (await subs.startTrial(
            showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1', startedOn: DateTime.utc(2026, 12, 5)))
        .id;
  });

  /// What the Windows app writes.
  void send({String tid = 'TX123', int amount = 3000, String? image, String status = 'sent'}) =>
      store.docs['payment_proofs/$ws'] = {
        'planId': monthly,
        'planName': 'Monthly',
        'amountPkr': amount,
        'method': 'jazzCash',
        'tid': tid,
        if (image != null) 'image': image,
        'status': status,
        'sentAt': DateTime.utc(2026, 12, 24, 9),
      };

  test('waiting proofs, with what the owner typed and the showroom', () async {
    send(image: 'aGVsbG8=');
    final list = await proofs.waiting();
    final p = list.single;
    expect((p.workspace, p.showroom, p.planName, p.amountPkr, p.method, p.tid),
        (ws, 'Ali Motors', 'Monthly', 3000, 'jazzCash', 'TX123'));
    expect(p.methodLabel, 'JazzCash');
    expect(p.imageBytes, [104, 101, 108, 108, 111]);
  });

  test('Mark paid: the plan the owner chose, for the amount sent; the proof is closed', () async {
    send(amount: 2400);
    final s = await proofs.markPaid(ws);
    expect((s.planName, s.pricePaidPkr, s.paidUntil), ('Monthly', 2400, DateTime.utc(2027, 1, 24)));
    expect(store.docs['payment_proofs/$ws']!['status'], 'paid');
    expect(store.docs['payment_proofs/$ws']!['decidedAt'], today);
    expect(await proofs.waiting(), isEmpty);
    expect(store.docs.entries.where((e) => e.key.startsWith('billing_log/')).map((e) => e.value['action']),
        contains('payment accepted'));
    final paid = (await PaymentLedger(store).list()).single;
    expect((paid.showroom, paid.amountPkr, paid.methodLabel, paid.tid, paid.target),
        ('Ali Motors', 2400, 'JazzCash', 'TX123', ws));
  });

  test('Reject needs a reason; the app shows it; the pending flag is cleared', () async {
    send();
    await subs.setPaymentPending(ws, true);
    await expectLater(proofs.reject(ws, '  '), throwsA(isA<ArgumentError>()));
    await proofs.reject(ws, 'TID not found, please check');
    final d = store.docs['payment_proofs/$ws']!;
    expect((d['status'], d['reason']), ('rejected', 'TID not found, please check'));
    expect((await subs.list()).single.paymentPending, isFalse);
  });

  test('only a waiting proof can be decided', () async {
    await expectLater(proofs.markPaid(ws), throwsA(isA<ArgumentError>()));
    send(status: 'paid');
    await expectLater(proofs.reject(ws, 'x'), throwsA(isA<ArgumentError>()));
  });

  test('before the nightly delete: a waiting proof marks the payment pending, so it is kept', () async {
    today = DateTime.utc(2027, 1, 5); // past the delete date
    send();
    await proofs.beforeCleanup();
    expect((await subs.list()).single.paymentPending, isTrue);
    expect(await subs.dueForDelete(), isEmpty);
  });

  test('pictures are removed 30 days after the decision; the TID stays', () async {
    send(image: 'aGVsbG8=');
    await proofs.markPaid(ws);
    today = DateTime.utc(2027, 1, 23);
    await proofs.beforeCleanup();
    expect(store.docs['payment_proofs/$ws']!.containsKey('image'), isTrue, reason: '29 days');
    today = DateTime.utc(2027, 1, 24);
    await proofs.beforeCleanup();
    expect(store.docs['payment_proofs/$ws']!.containsKey('image'), isFalse);
    expect(store.docs['payment_proofs/$ws']!['tid'], 'TX123');
  });

  test('pruning an old rejection leaves the newly resubmitted receipt intact', () async {
    final path = 'payment_proofs/$ws';
    send(image: 'b2xk', status: 'rejected');
    store.docs[path]!['decidedAt'] = today.subtract(const Duration(days: 31));
    store.afterProofsListed = () async {
      await store.set(path, {
        ...store.docs[path]!,
        'tid': 'NEW-RECEIPT',
        'status': 'sent',
        'sentAt': today,
        'image': 'bmV3',
      }..remove('decidedAt'));
    };

    await proofs.beforeCleanup();

    final result = await store.get(path);
    expect((result!['status'], result['tid'], result['image']), ('sent', 'NEW-RECEIPT', 'bmV3'));
  });
}
// Authored by: Moazzam Samoo
