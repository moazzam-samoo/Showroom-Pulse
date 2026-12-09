import 'dart:convert';

import 'firestore_rest.dart';
import 'plan_repository.dart';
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
    this.period,
    this.creditPkr = 0,
    this.kind = '',
  });

  /// What the app said the payment is: `renew`, `upgrade` or `firstPlan`.
  final String kind;

  /// The period paid for (null: a proof sent before categories).
  final BillingPeriod? period;

  /// The credit the app took off for an upgrade (shown; Accept works it out again).
  final int creditPkr;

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

  /// "Yearly · Upgrade, credit Rs 750" (empty for a proof from before categories).
  String get termsText {
    final parts = [
      if (period != null) period!.label,
      if (kind == 'upgrade') 'Upgrade, credit Rs ${_rs(creditPkr)}' else if (kind == 'renew') 'Renew',
    ];
    return parts.join(' · ');
  }

  static String _rs(int v) => v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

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
        period: BillingPeriod.parse(d['period']),
        creditPkr: (d['creditPkr'] as num?)?.toInt() ?? 0,
        kind: d['kind'] as String? ?? '',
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
  Future<List<PaymentProof>> waiting({List<Subscription>? subscriptions}) async {
    final names = {for (final s in subscriptions ?? await _subs.list()) s.id: s.showroom};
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
  /// The paid period and the closed proof are saved together, so a retry
  /// (a lost reply, a double click) never credits the same receipt twice.
  Future<Subscription> markPaid(String ws) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      final d = await _store.read('payment_proofs/$ws');
      if (d != null && d.data['status'] == 'paid') {
        // Accepted already (the reply of an earlier Accept was lost).
        final s = await _subs.get(ws);
        await _subs.giveClaims(s);
        return s;
      }
      if (d == null || d.data['status'] != 'sent') throw ArgumentError('No payment is waiting for this showroom.');
      final p = PaymentProof.fromDoc(ws, d.data);
      try {
        final s = await _subs.markPaid(ws, p.planId, period: p.period, amountPkr: p.amountPkr, attempts: 1, paidAt: p.sentAt, method: p.method, tid: p.tid, alsoWrite: [
          DocWrite.set('payment_proofs/$ws', {...d.data, 'status': 'paid', 'decidedAt': _now}, ifVersion: d.version),
        ]);
        await _logQuietly('payment accepted', ws, '${p.methodLabel} ${p.tid}, Rs ${p.amountPkr}, ${p.planName}');
        return s;
      } on ConcurrentChangeException {
        continue; // the proof or the showroom changed: read both again
      }
    }
    throw const ConcurrentChangeException();
  }

  /// Refuses the payment; the app shows [reason] and offers Send again.
  Future<void> reject(String ws, String reason) async {
    final why = reason.trim();
    if (why.isEmpty) throw ArgumentError('Write why the payment is rejected (the owner sees it).');
    final p = await _waiting(ws);
    await _decide(ws, 'rejected', reason: why);
    // (the decision above is refused if the payment was accepted meanwhile)
    if ((await _subs.list()).any((s) => s.id == ws && s.paymentPending)) {
      await _subs.setPaymentPending(ws, false);
    }
    await _log('payment rejected', ws, '${p.methodLabel} ${p.tid}: $why');
  }

  /// Decides a proof that is still waiting; refused if it was decided
  /// meanwhile (a late Reject never undoes an Accept).
  Future<void> _decide(String ws, String status, {String reason = ''}) async {
    final d = await _store.read('payment_proofs/$ws');
    if (d == null || d.data['status'] != 'sent') {
      throw ArgumentError('This payment was already ${d?.data['status'] ?? 'removed'}. Refresh.');
    }
    final ok = await _store.commit([
      DocWrite.set(
          'payment_proofs/$ws',
          {
            ...d.data,
            'status': status,
            if (reason.isNotEmpty) 'reason': reason,
            'decidedAt': _now,
          },
          ifVersion: d.version),
    ]);
    if (!ok) throw ArgumentError('This payment was decided meanwhile. Refresh.');
  }

  /// Run before the nightly delete: a waiting proof marks its payment
  /// pending (that showroom is never deleted), and pictures of proofs
  /// decided 30 or more days ago are removed.
  Future<void> beforeCleanup() async {
    final (subscriptions, proofs, requests) = await (
      _subs.list(),
      _store.list('payment_proofs'),
      _store.list('trial_requests'),
    ).wait;
    final pending = {for (final s in subscriptions) s.id: s.paymentPending};
    for (final d in proofs) {
      if (d.data['status'] == 'sent' && pending[d.id] == false) {
        await _subs.setPaymentPending(d.id, true);
      }
      if (_canPrunePicture(d.data, 'sent')) await _prunePicture('payment_proofs/${d.id}', 'sent');
    }
    // The receipt sent with a paid-first request (Go Online) is kept as long.
    for (final d in requests) {
      if (_canPrunePicture(d.data, 'pending')) await _prunePicture('trial_requests/${d.id}', 'pending');
    }
  }

  bool _canPrunePicture(Map<String, Object?> proof, String waitingStatus) {
    final decided = proof['decidedAt'];
    return proof['status'] != waitingStatus &&
        decided is DateTime &&
        proof.containsKey('image') &&
        !_now.isBefore(decided.add(keepPicture));
  }

  Future<void> _prunePicture(String path, String waitingStatus) async {
    final current = await _store.read(path);
    if (current == null || !_canPrunePicture(current.data, waitingStatus)) return;
    await _store.commit([
      DocWrite.set(path, {...current.data}..remove('image'), ifVersion: current.version),
    ]);
  }

  /// After the payment is saved: a failed log line is not an error to show.
  Future<void> _logQuietly(String action, String target, String detail) async {
    try {
      await _log(action, target, detail);
    } catch (_) {}
  }

  Future<void> _log(String action, String target, String detail) =>
      _store.add('billing_log', {'at': _now, 'action': action, 'target': target, 'detail': detail});
}
// Authored by: Moazzam Samoo
