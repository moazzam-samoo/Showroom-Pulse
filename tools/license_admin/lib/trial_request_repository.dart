import 'package:showroom_license/showroom_license.dart';

import 'auth_admin.dart';
import 'firestore_rest.dart';
import 'payment_proof_repository.dart';
import 'plan_repository.dart';
import 'subscription_repository.dart';

/// A trial asked for by a showroom's Windows app, in `trial_requests/<Auth uid>`.
class TrialRequest {
  const TrialRequest({
    required this.id,
    required this.showroom,
    required this.owner,
    required this.phone,
    required this.email,
    required this.pcId,
    required this.branchId,
    required this.status,
    required this.createdAt,
    this.workspace = '',
    this.reason = '',
    this.planId = '',
    this.planName = '',
    this.amountPkr = 0,
    this.method = '',
    this.tid = '',
    this.image = '',
    this.period,
  });

  /// The period of the paid plan (null: its first one).
  final BillingPeriod? period;

  /// The owner's Firebase Auth uid (the app can write only its own request).
  final String id;
  final String showroom;
  final String owner;
  final String phone;
  final String email;
  final String pcId;
  final String branchId;

  /// pending, approved or rejected.
  final String status;
  final DateTime createdAt;
  final String workspace;
  final String reason;

  /// A paid plan chosen and paid with the request (empty for a free trial).
  final String planId;
  final String planName;
  final int amountPkr;
  final String method;
  final String tid;

  /// The receipt picture, base64 JPEG, if the owner attached one.
  final String image;

  bool get paid => planId.isNotEmpty;
  bool get hasReceipt => image.isNotEmpty;

  /// The payment sent with the request, shown like a payment to check.
  PaymentProof get payment => PaymentProof.fromDoc('', {
        'planId': planId,
        'planName': planName,
        if (period != null) 'period': period!.name,
        'amountPkr': amountPkr,
        'method': method,
        'tid': tid,
        'image': image,
        'status': 'sent',
      }, showroom: showroom);

  static TrialRequest fromDoc(String id, Map<String, Object?> d) => TrialRequest(
        id: id,
        showroom: (d['showroom'] as String? ?? '').trim(),
        owner: d['owner'] as String? ?? '',
        phone: d['phone'] as String? ?? '',
        email: (d['email'] as String? ?? '').trim().toLowerCase(),
        pcId: d['pcId'] as String? ?? '',
        branchId: d['branchId'] as String? ?? '',
        status: d['status'] as String? ?? 'pending',
        createdAt: d['createdAt'] as DateTime? ?? DateTime.utc(2000),
        workspace: d['workspace'] as String? ?? '',
        reason: d['reason'] as String? ?? '',
        planId: d['planId'] as String? ?? '',
        planName: d['planName'] as String? ?? '',
        amountPkr: (d['amountPkr'] as num?)?.toInt() ?? 0,
        method: d['method'] as String? ?? '',
        tid: d['tid'] as String? ?? '',
        image: d['image'] as String? ?? '',
        period: BillingPeriod.parse(d['period']),
      );
}

/// Option A: the developer approves each trial in the License Manager.
/// Approve = start the trial + give the owner's login its workspace claims
/// + mark the request; all or nothing.
class TrialRequestRepository {
  TrialRequestRepository(this._store, this._subs, this._auth, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DocStore _store;
  final SubscriptionRepository _subs;
  final AuthUsers _auth;
  final DateTime Function() _clock;

  /// Requests waiting for a decision, oldest first.
  Future<List<TrialRequest>> pending() async {
    final all = [
      for (final d in await _store.list('trial_requests')) TrialRequest.fromDoc(d.id, d.data),
    ].where((r) => r.status == 'pending').toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return all;
  }

  Future<TrialRequest> _pending(String id) async {
    final d = await _store.get('trial_requests/$id');
    if (d == null) throw ArgumentError('Request not found.');
    final r = TrialRequest.fromDoc(id, d);
    if (r.status != 'pending') throw ArgumentError('This request was already ${r.status}.');
    return r;
  }

  /// A PC with an offline (Lifetime) license that is not disabled.
  Future<bool> _hasLifetime(String pcId) async {
    final pc = LicenseData.normalizeDevice(pcId);
    for (final d in await _store.list('showrooms')) {
      final devices = (d.data['devices'] as List? ?? const []).map((e) => LicenseData.normalizeDevice('$e'));
      if (d.data['plan'] == 'offline' && d.data['disabled'] != true && devices.contains(pc)) return true;
    }
    return false;
  }

  Future<Subscription> approve(String id) async {
    final r = await _pending(id);
    final user = await _auth.user(id);
    if (user == null) throw ArgumentError('This login no longer exists.');
    if (!user.emailVerified) throw ArgumentError('The owner has not verified the email yet.');
    if (user.email.trim().toLowerCase() != r.email) {
      throw ArgumentError('The email in the request does not match the login.');
    }
    // An Approve cut off after the trial started (network) is finished on
    // the same workspace, not refused as a second trial.
    final started = (await _subs.list()).where((x) => x.ownerUid == id && x.deletedAt == null).firstOrNull;
    Subscription s;
    if (started != null) {
      // A paid plan is credited once, also when Approve is pressed again.
      s = r.paid && started.paidUntil == null
          ? await _subs.markPaid(started.id, r.planId, period: r.period,
              amountPkr: r.amountPkr, paidAt: r.createdAt, method: r.method, tid: r.tid,
              paymentId: 'request_${id}_${r.createdAt.millisecondsSinceEpoch}')
          : started;
    } else if (r.paid) {
      s = await _subs.startPaid(
        showroom: r.showroom,
        email: r.email,
        pcId: r.pcId,
        planId: r.planId,
        period: r.period,
        amountPkr: r.amountPkr,
        lifetime: await _hasLifetime(r.pcId),
        ownerUid: id,
        branchId: r.branchId,
        requestKey: '${id}_${r.createdAt.millisecondsSinceEpoch}',
        paidAt: r.createdAt,
        method: r.method,
        tid: r.tid,
      );
    } else {
      s = await _subs.startTrial(
        showroom: r.showroom,
        email: r.email,
        pcId: r.pcId,
        lifetime: await _hasLifetime(r.pcId),
        ownerUid: id,
        branchId: r.branchId,
      );
    }
    try {
      await _subs.giveClaims(s);
    } catch (_) {
      // Paid approval can resume on this workspace once Auth is available.
      if (started == null && !r.paid) await _subs.removeEntry(s.id, claims: false);
      rethrow;
    }
    await _decide(id, {'status': 'approved', 'workspace': s.id, 'decidedAt': _clock().toUtc()});
    return s;
  }

  /// Writes only the decision fields (the request's receipt picture is not
  /// sent back). The same fields again change nothing, so a write that
  /// failed (a lost connection, or Google's 400 on a broken one) is tried
  /// once more before the error is shown.
  Future<void> _decide(String id, Map<String, Object?> fields) async {
    try {
      await _store.update('trial_requests/$id', fields);
    } catch (_) {
      await _store.update('trial_requests/$id', fields);
    }
  }

  Future<void> reject(String id, String reason) async {
    if (reason.trim().isEmpty) throw ArgumentError('Write a reason; the owner sees it.');
    await _pending(id);
    await _decide(id, {'status': 'rejected', 'reason': reason.trim(), 'decidedAt': _clock().toUtc()});
  }
}
// Authored by: Moazzam Samoo
