import 'package:showroom_license/showroom_license.dart';

import 'firestore_rest.dart';
import 'license_admin.dart';
import 'showroom_repository.dart';

/// What a customer asked for on the website (`license_requests/<id>.kind`).
enum LicenseRequestKind { trial, extend, lifetime }

/// One request from the website's contact flow with a PC ID (plan §12.3, §12.7).
class LicenseRequest {
  const LicenseRequest({
    required this.id,
    required this.kind,
    required this.pcId,
    required this.fromApp,
    required this.name,
    required this.showroom,
    required this.phoneE164,
    required this.city,
    required this.pricePkr,
    required this.status,
    required this.createdAt,
    this.reason = '',
    this.approvalId,
    this.showroomId,
  });

  final String id;
  final LicenseRequestKind kind;

  /// Motherboard UUID of the PC (upper case).
  final String pcId;

  /// The PC ID came in the app's link (`?pc=`), not typed by hand.
  final bool fromApp;
  final String name;
  final String showroom;

  /// `92XXXXXXXXXX` as the website stores it.
  final String phoneE164;
  final String city;

  /// The price the website showed when the request was sent (0 if none).
  final int pricePkr;

  /// pending, open, approving, approved, rejected, closed.
  final String status;
  final DateTime createdAt;
  final String reason;

  /// Set while an approval runs: a retry with the same id finishes it.
  final String? approvalId;
  final String? showroomId;

  /// `0321-1234567`.
  String get whatsApp {
    final local = phoneE164.startsWith('92') ? '0${phoneE164.substring(2)}' : phoneE164;
    return local.length == 11 ? '${local.substring(0, 4)}-${local.substring(4)}' : local;
  }

  bool get isOpen => status == 'pending' || status == 'open' || status == 'approving';
}

/// LM01: lists the website's license requests and approves or rejects them.
///
/// Approving issues (or renews) the signed license through [ShowroomRepository],
/// in three steps that a retry with the same `approvalId` can finish:
///  1. one commit marks the request `approving` (version-checked) and, for a
///     payment, reserves `payment_tids/<method>_<tid>` (must not exist), so a
///     TID pays once (plan §12.4);
///  2. the license is issued; its history note names the request, so a retry
///     after a cut never issues it twice;
///  3. one commit marks the request `approved`, frees the PC's lock and writes
///     the payment's `billing_log` line.
class LicenseRequestRepository {
  LicenseRequestRepository(this._store, this._showrooms, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DocStore _store;
  final ShowroomRepository _showrooms;
  final DateTime Function() _clock;

  /// Free trial length for an offline license (plan §9: 15 days).
  static const trialPeriod = '+15d';

  /// Test seam: stop after issuing the license, before the last commit.
  bool failBeforeFinish = false;

  static LicenseRequest fromDoc(String id, Map<String, Object?> d) => LicenseRequest(
        id: id,
        kind: LicenseRequestKind.values.firstWhere((k) => k.name == d['kind'], orElse: () => LicenseRequestKind.trial),
        pcId: LicenseData.normalizeDevice(d['pcId'] as String? ?? ''),
        fromApp: d['pcSource'] == 'app',
        name: d['name'] as String? ?? '',
        showroom: d['showroom'] as String? ?? '',
        phoneE164: d['phone'] as String? ?? '',
        city: d['city'] as String? ?? '',
        pricePkr: (d['pricePkr'] as num?)?.toInt() ?? 0,
        status: d['status'] as String? ?? 'pending',
        createdAt: d['createdAt'] as DateTime? ?? DateTime.utc(2000),
        reason: d['reason'] as String? ?? '',
        approvalId: d['approvalId'] as String?,
        showroomId: d['showroomId'] as String?,
      );

  /// Newest first.
  Future<List<LicenseRequest>> list() async {
    final all = [for (final d in await _store.list('license_requests')) fromDoc(d.id, d.data)];
    return all..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// The showroom that already holds [pcId], if any.
  Future<Showroom?> showroomFor(String pcId) async {
    final pc = LicenseData.normalizeDevice(pcId);
    for (final s in await _showrooms.list()) {
      if (s.devices.contains(pc)) return s;
    }
    return null;
  }

  String _marker(String requestId) => 'request $requestId';

  Future<bool> _alreadyIssued(Showroom s, String requestId) async =>
      (await _showrooms.history(s.id)).any((h) => h.note.contains(_marker(requestId)));

  /// Approves [r]. A trial needs nothing else; extend and Lifetime need
  /// [period] (`+1m`, `+6m`, `+12m`, `lifetime`), [amountPkr], [method] and [tid].
  /// [approvalId] is one per Approve dialog: the same id again only finishes
  /// what was started.
  Future<Showroom> approve(
    LicenseRequest r, {
    required String approvalId,
    String? period,
    int amountPkr = 0,
    String method = '',
    String tid = '',
    String note = '',
  }) async {
    final paid = r.kind != LicenseRequestKind.trial;
    if (paid) {
      if (period == null || period.trim().isEmpty) throw ArgumentError('Choose the period paid for.');
      if (amountPkr <= 0) throw ArgumentError('Enter the amount received.');
      if (method.trim().isEmpty) throw ArgumentError('Choose how it was paid.');
      if (tid.trim().isEmpty) throw ArgumentError('Enter the TID (transaction ID) of the payment.');
    }
    final path = 'license_requests/${r.id}';
    var current = await _store.read(path);
    if (current == null) throw ArgumentError('This request no longer exists.');
    var now = fromDoc(r.id, current.data);

    if (now.status == 'approved') {
      if (now.approvalId == approvalId && now.showroomId != null) return (await _showrooms.get(now.showroomId!))!;
      throw ArgumentError('This request was already approved.');
    }
    if (!now.isOpen) throw ArgumentError('This request was ${now.status}. Ask the customer to send a new one.');
    if (now.status == 'approving' && now.approvalId != approvalId) {
      throw ArgumentError('Another approval of this request is running. Close this dialog and open the request again.');
    }

    final existing = await showroomFor(now.pcId);
    if (!paid && existing != null && !await _alreadyIssued(existing, r.id)) {
      throw ArgumentError('This PC already has a license (${existing.name}). A PC gets one free trial; '
          'ask the customer to pay for an extension or Lifetime.');
    }

    final tidKey = paid ? 'payment_tids/${_key(method)}_${_key(tid)}' : null;
    // 1. reserve: the request (and the TID) belong to this approval
    if (now.status != 'approving') {
      final ok = await _store.commit([
        DocWrite.set(path, {...current.data, 'status': 'approving', 'approvalId': approvalId}, ifVersion: current.version),
        if (tidKey != null)
          DocWrite.set(tidKey, {'requestId': r.id, 'approvalId': approvalId, 'at': _clock().toUtc()}, mustNotExist: true),
      ]);
      if (!ok) {
        if (tidKey != null && await _store.get(tidKey) != null) {
          throw ArgumentError('This TID was already used for another payment. Check the receipt.');
        }
        throw ArgumentError('The request changed meanwhile. Open it again.');
      }
      current = (await _store.read(path))!;
      now = fromDoc(r.id, current.data);
    }

    // 2. issue the license once
    final marker = [_marker(r.id), if (note.trim().isNotEmpty) note.trim()].join(' · ');
    late Showroom s;
    if (existing != null && await _alreadyIssued(existing, r.id)) {
      s = existing;
    } else if (existing != null) {
      s = await _showrooms.renew(existing.id, period: period!, amount: amountPkr, note: marker, logPayment: false);
    } else {
      s = await _showrooms.create(
        ShowroomInput(
          name: now.showroom.trim().isEmpty ? now.name : now.showroom,
          owner: now.name,
          phone: now.whatsApp,
          city: now.city,
          devices: [now.pcId],
          plan: LicensePlan.offline,
          branches: 1,
          features: const [],
        ),
        period: paid ? period! : trialPeriod,
        amount: amountPkr,
        note: marker,
        trial: !paid,
        logPayment: false,
      );
    }
    if (failBeforeFinish) throw StateError('stopped before the last step (test)');

    // 3. finish: request approved, PC free for a later request, the ledger line
    final lockPath = 'license_request_locks/${now.pcId}';
    final lock = await _store.read(lockPath);
    final logPath = 'billing_log/lic_${_key(approvalId)}';
    final ok = await _store.commit([
      DocWrite.set(
          path,
          {
            ...current.data,
            'status': 'approved',
            'approvalId': approvalId,
            'showroomId': s.id,
            'licenseId': s.licenseId,
            'validUntil': formatIsoDate(s.validUntil),
            'decidedAt': _clock().toUtc(),
          },
          ifVersion: current.version),
      if (lock != null && lock.data['requestId'] == r.id) DocWrite.delete(lockPath, ifVersion: lock.version),
      if (paid && await _store.get(logPath) == null)
        DocWrite.set(
            logPath,
            {
              'at': _clock().toUtc(),
              'action': 'license_paid',
              'target': s.id,
              'detail': '${s.name}: ${r.kind.name} ${period!}, Rs $amountPkr by $method (TID ${tid.trim()}), '
                  'until ${formatIsoDate(s.validUntil)}',
              'kind': r.kind.name,
              'showroom': s.name,
              'pcId': now.pcId,
              'amountPkr': amountPkr,
              'method': method.trim(),
              'tid': tid.trim(),
              'period': period,
              'requestId': r.id,
            },
            mustNotExist: true),
    ]);
    if (!ok) throw ArgumentError('The request changed while it was approved. Open it again: approving finishes it.');
    return s;
  }

  /// Rejects [r] with [reason] (the customer hears it on WhatsApp) and frees
  /// the PC for a new request. Nothing is issued.
  Future<void> reject(LicenseRequest r, String reason) async {
    if (reason.trim().isEmpty) throw ArgumentError('Write the reason.');
    final path = 'license_requests/${r.id}';
    final current = await _store.read(path);
    if (current == null) throw ArgumentError('This request no longer exists.');
    final now = fromDoc(r.id, current.data);
    if (now.status != 'pending' && now.status != 'open') {
      throw ArgumentError('This request is ${now.status}; it cannot be rejected now.');
    }
    final lockPath = 'license_request_locks/${now.pcId}';
    final lock = await _store.read(lockPath);
    final ok = await _store.commit([
      DocWrite.set(path, {...current.data, 'status': 'rejected', 'reason': reason.trim(), 'decidedAt': _clock().toUtc()},
          ifVersion: current.version),
      if (lock != null && lock.data['requestId'] == r.id) DocWrite.delete(lockPath, ifVersion: lock.version),
    ]);
    if (!ok) throw ArgumentError('The request changed meanwhile. Open it again.');
  }

  static String _key(String v) => v.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
}

// Authored by: Moazzam Samoo
