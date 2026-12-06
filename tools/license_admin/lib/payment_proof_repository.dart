import 'dart:convert';

import 'firestore_rest.dart';
import 'subscription_repository.dart';

/// A payment proof the owner sent from the Windows app (Pay / Renew),
/// `payment_proofs/<workspace id>`.
class PaymentProof {
  const PaymentProof({
    required this.workspace,
    required this.showroom,
    required this.planId,
    required this.planName,
    required this.amountPkr,
    required this.method,
    required this.tid,
    required this.status,
    this.image = '',
    this.sentAt,
    this.reason = '',
  });

  final String workspace;
  final String showroom;
  final String planId;
  final String planName;
  final int amountPkr;

  /// `jazzCash`, `easyPaisa` or `bank`.
  final String method;

  /// Transaction id typed by the owner.
  final String tid;

  /// `sent`, `paid` or `rejected`.
  final String status;

  /// The receipt picture, JPEG in base64 ('' = none).
  final String image;
  final DateTime? sentAt;
  final String reason;

  String get methodLabel => switch (method) {
        'jazzCash' => 'JazzCash',
        'easyPaisa' => 'EasyPaisa',
        'bank' => 'Bank transfer',
        _ => method,
      };

  List<int>? get imageBytes => image.isEmpty ? null : base64Decode(image);

  static PaymentProof fromDoc(String ws, Map<String, Object?> d, {String showroom = ''}) => PaymentProof(
        workspace: ws,
        showroom: showroom,
        planId: d['planId'] as String? ?? '',
        planName: d['planName'] as String? ?? '',
        amountPkr: d['amountPkr'] as int? ?? 0,
        method: d['method'] as String? ?? '',
        tid: d['tid'] as String? ?? '',
        status: d['status'] as String? ?? '',
        image: d['image'] as String? ?? '',
        sentAt: d['sentAt'] as DateTime?,
        reason: d['reason'] as String? ?? '',
      );
}

/// Checks payment proofs (the License Manager's View receipt, Mark paid,
/// Reject) and keeps them safe for the nightly delete (plan §4.6).
class PaymentProofRepository {
  PaymentProofRepository(this._store, this._subs, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DocStore _store;
  final SubscriptionRepository _subs;
  final DateTime Function() _clock;

  /// Pictures are deleted this long after the decision; the TID stays.
  static const keepPicture = Duration(days: 30);

  DateTime get _now => _clock().toUtc();

  /// Proofs waiting for a decision, oldest first.
  Future<List<PaymentProof>> waiting() async {
    final names = {for (final s in await _subs.list()) s.id: s.showroom};
    final list = [
      for (final d in await _store.list('payment_proofs'))
        if (d.data['status'] == 'sent') PaymentProof.fromDoc(d.id, d.data, showroom: names[d.id] ?? ''),
    ];
    list.sort((a, b) => (a.sentAt ?? DateTime(2000)).compareTo(b.sentAt ?? DateTime(2000)));
    return list;
  }

  Future<PaymentProof> _waiting(String ws) async {
    final d = await _store.get('payment_proofs/$ws');
    if (d == null || d['status'] != 'sent') throw ArgumentError('No payment is waiting for this showroom.');
    return PaymentProof.fromDoc(ws, d);
  }

  /// Accepts the payment: the plan the owner chose, for the amount sent.
  Future<Subscription> markPaid(String ws) async {
    final p = await _waiting(ws);
    final s = await _subs.markPaid(ws, p.planId, amountPkr: p.amountPkr);
    await _decide(ws, 'paid');
    await _log('payment accepted', ws, '${p.methodLabel} ${p.tid}, Rs ${p.amountPkr}, ${p.planName}');
    return s;
  }

  /// Refuses the payment; the app shows [reason] and offers Send again.
  Future<void> reject(String ws, String reason) async {
    final why = reason.trim();
    if (why.isEmpty) throw ArgumentError('Write why the payment is rejected (the owner sees it).');
    final p = await _waiting(ws);
    await _decide(ws, 'rejected', reason: why);
    if ((await _subs.list()).any((s) => s.id == ws && s.paymentPending)) {
      await _subs.setPaymentPending(ws, false);
    }
    await _log('payment rejected', ws, '${p.methodLabel} ${p.tid}: $why');
  }

  Future<void> _decide(String ws, String status, {String reason = ''}) async {
    final d = (await _store.get('payment_proofs/$ws'))!;
    await _store.set('payment_proofs/$ws', {
      ...d,
      'status': status,
      if (reason.isNotEmpty) 'reason': reason,
      'decidedAt': _now,
    });
  }

  /// Run before the nightly delete: a waiting proof marks its payment
  /// pending (that showroom is never deleted), and pictures of proofs
  /// decided 30 or more days ago are removed.
  Future<void> beforeCleanup() async {
    final pending = {for (final s in await _subs.list()) s.id: s.paymentPending};
    for (final d in await _store.list('payment_proofs')) {
      if (d.data['status'] == 'sent' && pending[d.id] == false) {
        await _subs.setPaymentPending(d.id, true);
      }
      final decided = d.data['decidedAt'];
      if (decided is DateTime && d.data.containsKey('image') && !_now.isBefore(decided.add(keepPicture))) {
        await _store.set('payment_proofs/${d.id}', {...d.data}..remove('image'));
      }
    }
  }

  Future<void> _log(String action, String target, String detail) =>
      _store.add('billing_log', {'at': _now, 'action': action, 'target': target, 'detail': detail});
}
// Authored by: Moazzam Samoo
