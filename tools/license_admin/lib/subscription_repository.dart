import 'dart:math';

import 'package:showroom_domain/showroom_domain.dart' show CloudBilling, PaymentKind, PaymentQuote;
import 'package:showroom_license/showroom_license.dart';

import 'auth_admin.dart';
import 'firestore_rest.dart';
import 'plan_repository.dart';

export 'package:showroom_domain/showroom_domain.dart' show PaymentKind, PaymentQuote;
import 'showroom_repository.dart' show formatDisplayDate, formatIsoDate;

/// Where an online showroom stands (plan §4.6).
enum SubscriptionState { deleteDue, unpaid, trialEnding, grace, trial, expired, active, deleted }

/// The online showroom changed while this action saved (another process
/// paid, deleted or edited it). Nothing of this action was written.
class ConcurrentChangeException implements Exception {
  const ConcurrentChangeException();
  @override
  String toString() => 'The online showroom changed while saving. Refresh and try again.';
}

/// Business dates are Pakistan dates (UTC+5, no daylight saving), also on
/// GitHub, whose runners use UTC: 02:00 in Pakistan is still the day before there.
DateTime pakistanDate(DateTime t) {
  final p = t.toUtc().add(const Duration(hours: 5));
  return DateTime.utc(p.year, p.month, p.day);
}

/// The moment day [d] (a Pakistan date) begins: 00:00 in Pakistan.
DateTime pakistanMidnight(DateTime d) => DateTime.utc(d.year, d.month, d.day).subtract(const Duration(hours: 5));

/// The billing of one Cloud workspace, in `subscriptions/<workspace id>`.
/// Kept apart from `workspaces/<id>` (written by the sync), so the two
/// never overwrite each other and clients get no write to it.
class Subscription {
  const Subscription({
    required this.id,
    required this.showroom,
    required this.email,
    required this.pcId,
    required this.lifetime,
    required this.trialStartedOn,
    required this.trialEndsAt,
    required this.deleteAt,
    this.paidUntil,
    this.planId = '',
    this.planName = '',
    this.pricePaidPkr = 0,
    this.paymentPending = false,
    this.deletedAt,
    this.deletedDocs = 0,
    this.ownerUid = '',
    this.branchId = '',
    this.deleting = false,
    this.phones = 1,
    this.period = '',
    this.paidFrom,
    this.branches = 1,
    this.staff = 0,
    this.prioritySupport = false,
    this.requestedDeletionRef,
  });

  /// The period paid for (`BillingPeriod.name`; '' before categories).
  final String period;

  /// The day the current paid period (and its [pricePaidPkr]) started.
  final DateTime? paidFrom;

  /// Branches, staff logins and support of the category paid for, copied
  /// at payment like [phones].
  final int branches;
  final int staff;
  final bool prioritySupport;

  /// Owner phones the paid plan includes (1 on the trial), copied at
  /// payment: renaming or hiding the plan later changes nothing.
  final int phones;

  /// Days a paid plan keeps syncing after its last paid day, with a renew
  /// notice (plan §4.3).
  static const graceDays = 14;

  /// The delete of the cloud copy has started and not finished: a payment
  /// waits for it, and the next cleanup finishes it.
  final bool deleting;
  final String? requestedDeletionRef;
  bool get requestedDeletionPending => deleting && requestedDeletionRef != null;

  /// The owner's Firebase Auth login (empty for a trial typed in by hand).
  final String ownerUid;

  /// The showroom's main branch (`AppSettings.mainBranchUid` on its PC).
  final String branchId;

  /// Until when the security rules allow sync: the trial end, or the end of
  /// the grace after the last paid day; long past once the online copy is
  /// deleted (or being deleted).
  DateTime get syncUntil => deletedAt != null || deleting
      ? DateTime.utc(2000)
      : paidUntil != null
          ? graceEndsAt!
          : trialEndsAt;

  /// First day without sync after a paid plan: the grace is over.
  DateTime? get graceEndsAt =>
      paidUntil == null ? null : DateTime.utc(paidUntil!.year, paidUntil!.month, paidUntil!.day + 1 + graceDays);

  /// The workspace id (`ws-…`).
  final String id;
  final String showroom;
  final String email;
  final String pcId;

  /// The showroom owns a Lifetime (offline) license: Cloud plans get the discount.
  final bool lifetime;
  final DateTime trialStartedOn;

  /// First day without the trial: sync stops on this date if unpaid.
  final DateTime trialEndsAt;

  /// The cloud copy of an unpaid trial is deleted on this date.
  final DateTime deleteAt;

  /// Last paid day; null while never paid.
  final DateTime? paidUntil;
  final String planId;
  final String planName;

  /// What was paid, copied at payment: a later price change never alters it.
  final int pricePaidPkr;

  /// A payment receipt waits for checking: the workspace is never deleted.
  final bool paymentPending;
  final DateTime? deletedAt;
  final int deletedDocs;

  static DateTime? _date(Object? v) => v is String && v.isNotEmpty ? DateTime.parse('${v}T00:00:00Z') : null;

  Map<String, Object?> toDoc() => {
        'showroom': showroom,
        'email': email,
        'pcId': pcId,
        'lifetime': lifetime,
        'trialStartedOn': formatIsoDate(trialStartedOn),
        'trialEndsAt': formatIsoDate(trialEndsAt),
        'deleteAt': formatIsoDate(deleteAt),
        'paidUntil': paidUntil == null ? '' : formatIsoDate(paidUntil!),
        'planId': planId,
        'planName': planName,
        'pricePaidPkr': pricePaidPkr,
        'paymentPending': paymentPending,
        'deletedAt': deletedAt == null ? '' : formatIsoDate(deletedAt!),
        'deletedDocs': deletedDocs,
        'ownerUid': ownerUid,
        'branchId': branchId,
        'deleting': deleting,
        'phones': phones,
        'period': period,
        'paidFrom': paidFrom == null ? '' : formatIsoDate(paidFrom!),
        'branches': branches,
        'staff': staff,
        'support': prioritySupport ? 'priority' : 'normal',
        // Midnight in Pakistan, like the business dates: the rules compare
        // it with the server time.
        'syncUntil': pakistanMidnight(syncUntil),
      };

  static Subscription fromDoc(String id, Map<String, Object?> d) => Subscription(
        id: id,
        requestedDeletionRef: (d['deleteRequest'] as Map?)?['ref'] as String?,
        showroom: d['showroom'] as String? ?? '',
        email: d['email'] as String? ?? '',
        pcId: d['pcId'] as String? ?? '',
        lifetime: d['lifetime'] as bool? ?? false,
        trialStartedOn: _date(d['trialStartedOn']) ?? DateTime.utc(2000),
        trialEndsAt: _date(d['trialEndsAt']) ?? DateTime.utc(2000),
        deleteAt: _date(d['deleteAt']) ?? DateTime.utc(2000),
        paidUntil: _date(d['paidUntil']),
        planId: d['planId'] as String? ?? '',
        planName: d['planName'] as String? ?? '',
        pricePaidPkr: d['pricePaidPkr'] as int? ?? 0,
        paymentPending: d['paymentPending'] as bool? ?? false,
        deletedAt: _date(d['deletedAt']),
        deletedDocs: d['deletedDocs'] as int? ?? 0,
        ownerUid: d['ownerUid'] as String? ?? '',
        branchId: d['branchId'] as String? ?? '',
        deleting: d['deleting'] as bool? ?? false,
        phones: d['phones'] as int? ?? 1,
        period: d['period'] as String? ?? '',
        paidFrom: _date(d['paidFrom']),
        branches: d['branches'] as int? ?? 1,
        staff: d['staff'] as int? ?? 0,
        prioritySupport: d['support'] == 'priority',
      );

  Subscription copyWith({
    DateTime? paidUntil,
    String? planId,
    String? planName,
    int? pricePaidPkr,
    bool? paymentPending,
    DateTime? deletedAt,
    bool clearDeleted = false,
    int? deletedDocs,
    bool? deleting,
    int? phones,
    String? period,
    DateTime? paidFrom,
    int? branches,
    int? staff,
    bool? prioritySupport,
  }) =>
      Subscription(
        id: id,
        showroom: showroom,
        email: email,
        pcId: pcId,
        lifetime: lifetime,
        trialStartedOn: trialStartedOn,
        trialEndsAt: trialEndsAt,
        deleteAt: deleteAt,
        paidUntil: paidUntil ?? this.paidUntil,
        planId: planId ?? this.planId,
        planName: planName ?? this.planName,
        pricePaidPkr: pricePaidPkr ?? this.pricePaidPkr,
        paymentPending: paymentPending ?? this.paymentPending,
        deletedAt: clearDeleted ? null : deletedAt ?? this.deletedAt,
        deletedDocs: deletedDocs ?? this.deletedDocs,
        ownerUid: ownerUid,
        branchId: branchId,
        deleting: deleting ?? this.deleting,
        phones: phones ?? this.phones,
        period: period ?? this.period,
        paidFrom: paidFrom ?? this.paidFrom,
        branches: branches ?? this.branches,
        staff: staff ?? this.staff,
        prioritySupport: prioritySupport ?? this.prioritySupport,
      );
}

/// Online showrooms: trial, payment, and the delete of the cloud copy after
/// an unpaid trial. The PC data is never touched: the PC re-publishes
/// everything if the showroom pays later.
class SubscriptionRepository {
  SubscriptionRepository(this._store, this._plans, {DateTime Function()? clock, Random? random, this.auth})
      : _clock = clock ?? DateTime.now,
        _random = random ?? Random.secure();

  final DocStore _store;

  /// Gives and takes the owner's workspace claims (null: claims untouched).
  final AuthUsers? auth;
  final PlanRepository _plans;
  final DateTime Function() _clock;
  final Random _random;

  static final _workspaceId = RegExp(r'^ws-[a-z0-9]{6,}$');

  /// Today's date on this repository's clock (screens use it, so a test
  /// clock and the dialogs always agree).
  DateTime get today => _today;

  DateTime get _today => pakistanDate(_clock());

  static DateTime _addDays(DateTime d, int days) => DateTime.utc(d.year, d.month, d.day + days);
  static int _between(DateTime a, DateTime b) => b.difference(a).inHours ~/ 24;

  SubscriptionState stateOf(Subscription s) {
    final today = _today;
    if (s.deletedAt != null) return SubscriptionState.deleted;
    if (s.paidUntil != null) {
      if (!today.isAfter(s.paidUntil!)) return SubscriptionState.active;
      return today.isBefore(s.graceEndsAt!) ? SubscriptionState.grace : SubscriptionState.expired;
    }
    if (today.isBefore(s.trialEndsAt)) {
      return _between(today, s.trialEndsAt) <= 3 ? SubscriptionState.trialEnding : SubscriptionState.trial;
    }
    if (today.isBefore(s.deleteAt) || s.paymentPending) return SubscriptionState.unpaid;
    return SubscriptionState.deleteDue;
  }

  String daysText(Subscription s) {
    String days(int n) => '$n day${n == 1 ? '' : 's'}';
    return switch (stateOf(s)) {
      SubscriptionState.trial || SubscriptionState.trialEnding => 'Trial: ${days(_between(_today, s.trialEndsAt))} left',
      SubscriptionState.unpaid when s.paymentPending => 'Payment waiting for check',
      SubscriptionState.unpaid => 'Unpaid: online copy deleted in ${days(_between(_today, s.deleteAt))}',
      SubscriptionState.deleteDue => 'Due for delete',
      SubscriptionState.active => 'Paid until ${formatDisplayDate(s.paidUntil!)}',
      SubscriptionState.grace => 'Grace: ${days(_between(_today, s.graceEndsAt!))} left to renew',
      SubscriptionState.expired => 'Expired ${formatDisplayDate(s.paidUntil!)}',
      SubscriptionState.deleted => 'Online copy deleted ${formatDisplayDate(s.deletedAt!)}',
    };
  }

  /// The date that matters next, for sorting.
  DateTime _nextDate(Subscription s) => switch (stateOf(s)) {
        SubscriptionState.trial || SubscriptionState.trialEnding => s.trialEndsAt,
        SubscriptionState.unpaid || SubscriptionState.deleteDue => s.deleteAt,
        SubscriptionState.active || SubscriptionState.grace || SubscriptionState.expired => s.paidUntil!,
        SubscriptionState.deleted => s.deletedAt!,
      };

  /// All online showrooms, most urgent first.
  Future<List<Subscription>> list() async {
    final all = [for (final d in await _store.list('subscriptions')) Subscription.fromDoc(d.id, d.data)];
    return all..sort(compareUrgency);
  }

  int compareUrgency(Subscription a, Subscription b) {
    final state = stateOf(a).index.compareTo(stateOf(b).index);
    if (state != 0) return state;
    final date = _nextDate(a).compareTo(_nextDate(b));
    return date != 0 ? date : a.showroom.toLowerCase().compareTo(b.showroom.toLowerCase());
  }

  /// One online showroom as it is now.
  Future<Subscription> get(String id) => _get(id);

  /// Reads the subscription, applies [change] and writes it only if nobody
  /// changed it meanwhile (with [extra] in the same all-or-nothing commit),
  /// trying again on a clash. [change] returns null to do nothing (then
  /// null), or throws to refuse.
  Future<Subscription?> _update(
    String id,
    Subscription? Function(Subscription current) change, {
    List<DocWrite> extra = const [],
    List<DocWrite> Function(Subscription next)? finish,
    int attempts = 5,
  }) async {
    for (var i = 0; i < attempts; i++) {
      final d = await _store.read('subscriptions/$id');
      if (d == null) throw ArgumentError('Online showroom not found.');
      final next = change(Subscription.fromDoc(id, d.data));
      if (next == null) return null;
      final ok = await _store.commit([
        DocWrite.set('subscriptions/$id', {
          ...next.toDoc(),
          if (d.data.containsKey('deleteRequest')) 'deleteRequest': d.data['deleteRequest'],
          if (d.data.containsKey('deletedOnRequest')) 'deletedOnRequest': d.data['deletedOnRequest'],
        }, ifVersion: d.version),
        ...(finish == null ? extra : finish(next)),
      ]);
      if (ok) return next;
    }
    throw const ConcurrentChangeException();
  }

  Future<Subscription> _get(String id) async {
    final d = await _store.get('subscriptions/$id');
    if (d == null) throw ArgumentError('Online showroom not found.');
    return Subscription.fromDoc(id, d);
  }

  String _newId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return 'ws-${List.generate(10, (_) => chars[_random.nextInt(chars.length)]).join()}';
  }

  /// Starts the free trial of a new online showroom. [startedOn] may be an
  /// earlier day (a trial agreed before it was entered), never a later one.
  Future<Subscription> startTrial({
    required String showroom,
    required String email,
    required String pcId,
    bool lifetime = false,
    DateTime? startedOn,
    String ownerUid = '',
    String branchId = '',
  }) async {
    final name = showroom.trim();
    final mail = email.trim().toLowerCase();
    final pc = LicenseData.normalizeDevice(pcId);
    if (name.isEmpty) throw ArgumentError('Enter the showroom name.');
    if (!RegExp(r'^[^@\s/]+@[^@\s/]+\.[^@\s/]+$').hasMatch(mail)) throw ArgumentError('Enter a valid email.');
    if (pc.isEmpty) throw ArgumentError('Enter the PC ID.');
    final start = startedOn == null ? _today : DateTime.utc(startedOn.year, startedOn.month, startedOn.day);
    if (start.isAfter(_today)) throw ArgumentError('The trial cannot start in the future.');

    final pcKey = 'trials/pc_$pc';
    final mailKey = 'trials/email_$mail';
    if (await _store.get(pcKey) != null) throw ArgumentError('This PC already had a free trial.');
    if (await _store.get(mailKey) != null) throw ArgumentError('This email already had a free trial.');

    final config = await _plans.config();
    final ends = _addDays(start, config.trialDays);
    final s = Subscription(
      id: _newId(),
      showroom: name,
      email: mail,
      pcId: pc,
      lifetime: lifetime,
      trialStartedOn: start,
      trialEndsAt: ends,
      deleteAt: _addDays(ends, config.deleteAfterDays),
      ownerUid: ownerUid,
      branchId: branchId,
    );
    // The trial records are taken with the subscription, all or nothing:
    // two Approves at the same time cannot both start a trial.
    final trialDoc = {'usedOn': formatIsoDate(start), 'workspace': s.id};
    final ok = await _store.commit([
      DocWrite.set('subscriptions/${s.id}', s.toDoc(), mustNotExist: true),
      DocWrite.set(pcKey, trialDoc, mustNotExist: true),
      DocWrite.set(mailKey, trialDoc, mustNotExist: true),
    ]);
    if (!ok) {
      if (await _store.get(pcKey) != null) throw ArgumentError('This PC already had a free trial.');
      if (await _store.get(mailKey) != null) throw ArgumentError('This email already had a free trial.');
      throw const ConcurrentChangeException();
    }
    await _log('trial started', s.id, '$name, ${config.trialDays} days, until ${formatIsoDate(ends)}');
    return s;
  }

  /// A paid plan from the start (the owner paid with the request): no free
  /// trial is used, so a PC or email that had its trial can still buy.
  /// Saved paid, with its log, in one commit; [requestKey] (one per owner
  /// request) makes a second Approve of the same request find this one.
  Future<Subscription> startPaid({
    required String showroom,
    required String email,
    required String pcId,
    required String planId,
    int? amountPkr,
    bool lifetime = false,
    String ownerUid = '',
    String branchId = '',
    String requestKey = '',
    DateTime? paidAt,
    BillingPeriod? period,
    String method = '',
    String tid = '',
  }) async {
    final name = showroom.trim();
    final mail = email.trim().toLowerCase();
    final pc = LicenseData.normalizeDevice(pcId);
    if (name.isEmpty) throw ArgumentError('Enter the showroom name.');
    if (pc.isEmpty) throw ArgumentError('Enter the PC ID.');
    final plan = (await _plans.list()).where((p) => p.id == planId).firstOrNull;
    if (plan == null) {
      throw ArgumentError('The plan the owner paid for is no longer offered. Reject with a reason.');
    }
    final guard = requestKey.isEmpty ? null : 'paid_starts/${requestKey.replaceAll('/', '_')}';
    if (guard != null) {
      final done = await _alreadyStarted(guard);
      if (done != null) return done;
    }
    final config = await _plans.config();
    final terms = plan.termsAt(paidAt);
    final per = _periodOf(plan.name, terms, period);
    final start = _today;
    final s = Subscription(
      id: _newId(),
      showroom: name,
      email: mail,
      pcId: pc,
      lifetime: lifetime,
      trialStartedOn: start,
      // No trial days: the paid period runs from today.
      trialEndsAt: _addDays(start, -1),
      deleteAt: _addDays(start, config.deleteAfterDays),
      ownerUid: ownerUid,
      branchId: branchId,
      paidUntil: _addDays(start, per.days),
      planId: plan.id,
      planName: plan.name,
      pricePaidPkr: amountPkr ?? config.priceFor(terms.priceFor(per), lifetime: lifetime),
      phones: terms.phones,
      period: per.name,
      paidFrom: start,
      branches: terms.branches,
      staff: terms.staff,
      prioritySupport: terms.prioritySupport,
    );
    final ok = await _store.commit([
      DocWrite.set('subscriptions/${s.id}', s.toDoc(), mustNotExist: true),
      if (guard != null) DocWrite.set(guard, {'workspace': s.id, 'at': _clock().toUtc()}, mustNotExist: true),
      _logWrite('paid plan started', s.id,
          '$name: ${plan.name} ${per.label}, Rs ${s.pricePaidPkr}, until ${formatIsoDate(s.paidUntil!)}',
          extra: _paymentFields(
              showroom: name, amountPkr: s.pricePaidPkr, plan: plan.name, period: per.name, method: method, tid: tid)),
    ]);
    if (!ok) {
      final done = guard == null ? null : await _alreadyStarted(guard);
      if (done != null) return done;
      throw const ConcurrentChangeException();
    }
    return s;
  }

  Future<Subscription?> _alreadyStarted(String guard) async {
    final reservation = await _store.read(guard);
    final ws = reservation?.data['workspace'];
    if (reservation == null || ws is! String) return null;
    final entry = await _store.get('subscriptions/$ws');
    if (entry != null) return Subscription.fromDoc(ws, entry);
    // Older approvals could roll back the subscription without the reservation.
    await _store.commit([DocWrite.delete(guard, ifVersion: reservation.version)]);
    return null;
  }

  Future<Subscription> setPaymentPending(String id, bool pending) async {
    final s = (await _update(id, (c) => c.copyWith(paymentPending: pending)))!;
    await _log(pending ? 'payment received, to check' : 'payment check cleared', id, s.showroom);
    return s;
  }

  /// The period to charge: [asked], or the first one the category sells.
  static BillingPeriod _periodOf(String name, PlanTerms terms, BillingPeriod? asked) {
    final per = asked ?? terms.periods.firstOrNull;
    if (per == null || terms.priceFor(per) <= 0) {
      throw ArgumentError('$name is not sold ${asked == null ? 'for any period' : asked.label}. Choose another period.');
    }
    return per;
  }

  /// What paying for [planId] and [period] means for this showroom today:
  /// renew, upgrade (with the credit) or a lower category too early.
  Future<PaymentQuote> quote(String id, String planId, BillingPeriod period, {DateTime? paidAt}) async {
    final all = await _plans.list();
    final plan = all.where((p) => p.id == planId).firstOrNull ?? (throw ArgumentError('Choose a plan.'));
    return _quote(await _get(id), plan, all, period, paidAt, await _plans.config());
  }

  PaymentQuote _quote(
      Subscription s, CloudPlan plan, List<CloudPlan> all, BillingPeriod? asked, DateTime? paidAt, BillingConfig config) {
    final terms = plan.termsAt(paidAt);
    final per = _periodOf(plan.name, terms, asked);
    // A plan no longer in the list (removed, or from before categories)
    // counts as the lowest: any category is an upgrade from it.
    final current = all.where((p) => p.id == s.planId).firstOrNull;
    return CloudBilling.quote(
      today: _today,
      paidUntil: s.paidUntil,
      paidFrom: s.paidFrom,
      pricePaidPkr: s.pricePaidPkr,
      currentPeriod: BillingPeriod.parse(s.period),
      samePlan: plan.id == s.planId,
      higher: current == null || plan.order > current.order,
      pricePkr: config.priceFor(terms.priceFor(per), lifetime: s.lifetime),
      period: per,
    );
  }

  /// The unused part of what the current period is worth.
  int _unused(Subscription s, DateTime today) => CloudBilling.unusedPkr(
      today: today,
      paidUntil: s.paidUntil,
      paidFrom: s.paidFrom,
      pricePaidPkr: s.pricePaidPkr,
      period: BillingPeriod.parse(s.period));

  /// Records a payment for [planId] and [period] (null: the first period
  /// the category sells). The same category renews: it runs on from the
  /// last paid day if that has not passed. A higher one while the plan runs
  /// is an upgrade: the unused part is credited and it starts today. A
  /// lower one waits for the last paid day. The prices and features are the
  /// plan's as they were at [paidAt] (when the owner paid). [amountPkr] is
  /// the money received (default: the price, less the credit, with the
  /// Lifetime discount); the period is worth that plus what was left of the
  /// one before.
  ///
  /// The period and its log are saved in one commit, only if the showroom
  /// did not change meanwhile; refused while the cloud copy is being
  /// deleted, and after it (the owner goes online again: a new workspace).
  /// [alsoWrite] goes in the same commit (the payment proof). The same
  /// [paymentId] again (a retry after a lost reply) credits nothing.
  Future<Subscription> markPaid(String id, String planId,
      {BillingPeriod? period,
      int? amountPkr,
      List<DocWrite> alsoWrite = const [],
      int attempts = 5,
      String? paymentId,
      DateTime? paidAt,
      String method = '',
      String tid = ''}) async {
    final all = await _plans.list();
    final plan = all.where((p) => p.id == planId).firstOrNull;
    if (plan == null) throw ArgumentError('Choose a plan.');
    if (amountPkr != null && amountPkr < 0) throw ArgumentError('The amount cannot be negative.');
    final logId = 'pay_${(paymentId ?? _newId()).replaceAll('/', '_')}';
    if (paymentId != null && await _store.get('billing_log/$logId') != null) return _get(id);
    final config = await _plans.config();
    final terms = plan.termsAt(paidAt);
    final per = _periodOf(plan.name, terms, period);
    late PaymentQuote q;
    return (await _update(id, (s) {
      if (s.deleting) {
        throw ArgumentError('The online copy of ${s.showroom} is being deleted right now. '
            'The owner can Go Online again from the PC afterwards.');
      }
      if (s.deletedAt != null) {
        throw ArgumentError('The online copy of ${s.showroom} was deleted. The owner can Go Online again '
            'from the PC (Settings → Cloud) and pay there: that makes a new online showroom.');
      }
      q = _quote(s, plan, all, per, paidAt, config);
      if (q.kind == PaymentKind.lowerTooEarly) {
        throw ArgumentError('${s.showroom} is paid for a higher plan until ${formatDisplayDate(s.paidUntil!)}. '
            '${plan.name} can start after that, at the renewal.');
      }
      final today = _today;
      final paid = amountPkr ?? q.duePkr;
      return s.copyWith(
        paidUntil: q.until,
        paidFrom: today,
        planId: plan.id,
        planName: plan.name,
        period: per.name,
        // What the period is worth: the money, and what was left before
        // (the credit of an upgrade, or the days a renewal runs on from).
        pricePaidPkr: paid + (q.kind == PaymentKind.upgrade || q.kind == PaymentKind.renew ? _unused(s, today) : 0),
        paymentPending: false,
        phones: terms.phones,
        branches: terms.branches,
        staff: terms.staff,
        prioritySupport: terms.prioritySupport,
      );
    },
        attempts: attempts,
        finish: (next) => [
              ...alsoWrite,
              _logWrite(
                  'paid',
                  id,
                  '${next.showroom}: ${plan.name} ${per.label}, Rs ${amountPkr ?? q.duePkr}'
                  '${q.kind == PaymentKind.upgrade ? ' (upgrade, credit Rs ${q.creditPkr})' : q.kind == PaymentKind.renew ? ' (renew)' : ''}'
                  ', until ${formatIsoDate(next.paidUntil!)}',
                  docId: logId,
                  extra: _paymentFields(
                      showroom: next.showroom,
                      amountPkr: amountPkr ?? q.duePkr,
                      plan: plan.name,
                      period: per.name,
                      method: method,
                      tid: tid)),
            ]))!;
  }

  /// The text the cleanup prints. Without [names] (GitHub Actions, whose
  /// logs may be public) it gives only counts, never customer names.
  static String report(List<({String showroom, int documents})> done, {bool names = true}) {
    if (done.isEmpty) return 'Nothing to delete.';
    final head = 'Deleted the online copy of ${done.length} showroom${done.length == 1 ? '' : 's'}';
    if (!names) return '$head (${done.fold(0, (n, d) => n + d.documents)} documents).';
    return [
      '$head:',
      for (final d in done) '- ${d.showroom} (${d.documents} documents)',
    ].join('\n');
  }

  /// Unpaid trials past their delete date (none with a payment waiting),
  /// and deletes that were cut off half way.
  Future<List<Subscription>> dueForDelete() async =>
      (await list()).where((s) => s.deleting || stateOf(s) == SubscriptionState.deleteDue).toList();

  /// Deletes the cloud copy of every workspace due for delete. Each one is
  /// checked again just before (it may have been paid since the list).
  Future<List<({String showroom, int documents})>> cleanup() async {
    final done = await resumeRequestedDeletes();
    for (final s in await dueForDelete()) {
      final n = await _deleteCloudCopy(s.id, (c) => stateOf(c) == SubscriptionState.deleteDue);
      if (n != null) done.add((showroom: s.showroom, documents: n));
    }
    return done;
  }

  static const _deleteSteps = ['start', 'closeRequest', 'workspace', 'pairings', 'proofs', 'claims', 'login', 'requestDoc', 'finish'];

  Future<int> deleteOnRequest(String id, {required String requestRef, required String confirmedShowroomName}) async {
    _checkDeleteWorkspace(id);
    final ref = requestRef.trim();
    if (ref.isEmpty || ref.length > 300) throw ArgumentError('Enter the owner request reference (up to 300 characters).');
    final path = 'subscriptions/$id';
    final current = await _store.read(path);
    if (current == null) throw ArgumentError('Online showroom not found.');
    final s = Subscription.fromDoc(id, current.data);
    if (s.showroom != confirmedShowroomName) throw ArgumentError('Type the exact showroom name.');
    if (s.deletedAt != null || s.deleting) throw StateError('Refresh the list. This showroom already has a deletion.');
    if (s.ownerUid.isNotEmpty && auth == null) throw StateError('Connect with Firebase Auth admin access first.');
    await _checkRequestedDeleteOwner(s);
    final count = await cloudDocCount(id);
    final ok = await _store.commit([
      DocWrite.set(path, {
        ...current.data, 'deleting': true, 'syncUntil': pakistanMidnight(DateTime.utc(2000)),
        'deleteRequest': {'ref': ref, 'startedAt': _clock().toUtc(), 'done': ['start'], 'documents': count},
      }, ifVersion: current.version),
    ]);
    if (!ok) throw const ConcurrentChangeException();
    return resumeRequestedDelete(id);
  }

  Future<List<({String showroom, int documents})>> resumeRequestedDeletes() async {
    final completed = <({String showroom, int documents})>[];
    for (final s in await list()) {
      if (!s.requestedDeletionPending) continue;
      completed.add((showroom: s.showroom, documents: await resumeRequestedDelete(s.id)));
    }
    return completed;
  }

  Future<int> resumeRequestedDelete(String id) async {
    _checkDeleteWorkspace(id);
    final path = 'subscriptions/$id';
    var conflicts = 0;
    while (conflicts < 5) {
      final current = await _store.read(path);
      if (current == null) throw ArgumentError('Online showroom not found.');
      final s = Subscription.fromDoc(id, current.data);
      final marker = current.data['deleteRequest'];
      if (marker is! Map || s.requestedDeletionRef == null) throw StateError('No owner deletion request is saved.');
      final done = (marker['done'] as List).whereType<String>().toSet();
      final count = marker['documents'] as int;
      if (done.contains('finish')) return count;
      if (!s.deleting) throw StateError('The saved deletion is no longer active.');
      final step = _deleteSteps.firstWhere((name) => !done.contains(name));
      final finished = step == 'finish';
      if (!finished) await _performRequestedDeleteStep(s, step);
      final ref = s.requestedDeletionRef!;
      final next = <String, Object?>{
        ...current.data,
        'deleteRequest': {...marker.cast<String, Object?>(), 'done': [...done, step]},
        if (finished) ...{
          'deleting': false, 'deletedAt': formatIsoDate(_today), 'deletedDocs': count,
          'deletedOnRequest': ref, 'paymentPending': false, 'email': '', 'ownerUid': '',
        },
      };
      final ok = await _store.commit([
        DocWrite.set(path, next, ifVersion: current.version),
        if (finished) _logWrite('deleted on owner request', id, ref, docId: 'requested_delete_$id'),
      ]);
      if (!ok) {
        conflicts++;
      } else if (finished) {
        return count;
      } else {
        conflicts = 0;
      }
    }
    throw const ConcurrentChangeException();
  }

  void _checkDeleteWorkspace(String id) {
    if (!_workspaceId.hasMatch(id)) throw ArgumentError('Invalid workspace id.');
  }

  Future<void> _checkRequestedDeleteOwner(Subscription s) async {
    if (s.ownerUid.isEmpty) return;
    final request = await _store.get('trial_requests/${s.ownerUid}');
    final requestedWorkspace = request?['workspace'];
    final linkedElsewhere = (await list()).any((other) =>
        other.id != s.id && other.deletedAt == null &&
        other.ownerUid == s.ownerUid);
    if (linkedElsewhere ||
        (requestedWorkspace is String && requestedWorkspace.isNotEmpty &&
          requestedWorkspace != s.id)) {
      throw StateError('This login is linked to another showroom. Review the owner account before deleting.');
    }
  }

  Future<void> _performRequestedDeleteStep(Subscription s, String step) async {
    final requestPath = s.ownerUid.isEmpty ? null : 'trial_requests/${s.ownerUid}';
    switch (step) {
      case 'closeRequest':
        if (requestPath == null) return;
        final record = await _store.read(requestPath);
        if (record != null && record.data['workspace'] == s.id) {
          final closed = await _store.commit([DocWrite.set(requestPath, {
            ...record.data,
            'status': 'closed', 'deletedOn': formatIsoDate(_today), 'deletedOnRequest': true,
          }, ifVersion: record.version)]);
          if (!closed) throw const ConcurrentChangeException();
        }
      case 'workspace':
        await _deleteWorkspace(s);
      case 'pairings':
        for (final doc in await _store.list('pairings')) {
          if (doc.data['ws'] == s.id) await _store.delete('pairings/${doc.id}');
        }
      case 'proofs':
        await _store.delete('payment_proofs/${s.id}');
      case 'claims' || 'login':
        if (s.ownerUid.isEmpty) return;
        await _checkRequestedDeleteOwner(s);
        final users = auth ?? (throw StateError('Firebase Auth admin access is required to resume.'));
        if (await users.user(s.ownerUid) == null) return;
        if (step == 'claims') {
          await users.setClaims(s.ownerUid, null);
        } else {
          await users.deleteUser(s.ownerUid);
        }
      case 'requestDoc':
        if (requestPath == null) return;
        final request = await _store.read(requestPath);
        if (request?.data['workspace'] == s.id &&
            !await _store.commit([DocWrite.delete(requestPath, ifVersion: request!.version)])) {
          throw const ConcurrentChangeException();
        }
      default:
        throw StateError('Unexpected delete step: $step');
    }
  }

  /// Deletes the cloud copy of an unpaid trial before its date. Refused for
  /// a running trial, a paid or expired plan, or a payment waiting.
  Future<int> deleteNow(String id) async {
    final s = await _get(id);
    final st = stateOf(s);
    if (s.paymentPending || await _proofWaiting(id)) {
      throw ArgumentError('A payment is waiting for check. Accept or reject it first.');
    }
    if (st != SubscriptionState.unpaid && st != SubscriptionState.deleteDue) {
      throw ArgumentError('Only an unpaid trial can be deleted.');
    }
    final n = await _deleteCloudCopy(id, (c) {
      final now = stateOf(c);
      return !c.paymentPending && (now == SubscriptionState.unpaid || now == SubscriptionState.deleteDue);
    });
    if (n == null) throw ArgumentError('${s.showroom} changed meanwhile (a payment?). Refresh and look again.');
    return n;
  }

  /// Documents the cloud holds for workspace [id].
  Future<int> cloudDocCount(String id) async =>
      (await _store.list('workspaces/$id/records')).length +
      (await _store.list('workspaces/$id/commands')).length +
      (await _store.list('workspaces/$id/members')).length +
      (await _store.get('workspaces/$id') == null ? 0 : 1);

  /// Removes pairing codes (screen 4) made more than a day ago: the PC
  /// removes its own, this catches the ones left by a PC that was closed.
  Future<int> removeOldPairings() async {
    final before = _clock().toUtc().subtract(const Duration(days: 1));
    var n = 0;
    for (final d in await _store.list('pairings')) {
      final at = d.data['createdAt'];
      if (at is! DateTime || at.isBefore(before)) {
        await _store.delete('pairings/${d.id}');
        n++;
      }
    }
    return n;
  }

  /// Manual testing only: writes [records] sample records and one command
  /// into an online showroom's workspace, so a delete can be seen.
  Future<void> seedTestData(String id, {int records = 5}) async {
    final s = await _get(id);
    if (!_workspaceId.hasMatch(s.id)) throw ArgumentError('Not a workspace id: $id');
    final ws = 'workspaces/${s.id}';
    await _store.set(ws, {'changeSeq': records});
    for (var i = 0; i < records; i++) {
      await _store.set('$ws/records/test_$i', {'seq': i + 1, 'deleted': false, 'test': true});
    }
    await _store.set('$ws/commands/test_0', {'status': 'applied', 'test': true});
  }

  /// Removes an entry from the list for good: its online data, its row and
  /// its trial records, so the same PC and email may start a trial again.
  /// For test entries and mistakes; the action is logged.
  /// [claims] false: leave the login alone (taking back a half-done approval).
  Future<int> removeEntry(String id, {bool claims = true}) async {
    final s = await _get(id);
    if (s.requestedDeletionRef != null) throw StateError('Keep this deletion record and its trial markers.');
    final count = await _deleteWorkspace(s);
    if (claims) await _takeClaims(s);
    await _store.delete('subscriptions/${s.id}');
    for (final key in ['trials/pc_${s.pcId}', 'trials/email_${s.email}']) {
      if ((await _store.get(key))?['workspace'] == s.id) await _store.delete(key);
    }
    await _log('entry removed', s.id, '${s.showroom}: $count documents');
    return count;
  }

  /// Deletes the cloud copy of [id] if [allowed] still holds when it is
  /// read again; null when it no longer does (paid meanwhile). First marks
  /// it `deleting` (only if unchanged since read), so a payment cannot land
  /// in the middle; a run cut off is finished by the next cleanup.
  Future<int?> _deleteCloudCopy(String id, bool Function(Subscription) allowed) async {
    var s = await _get(id);
    if (s.requestedDeletionRef != null) return null;
    if (!s.deleting) {
      // A receipt sent after the list was read keeps the showroom.
      if (await _proofWaiting(id)) {
        await _update(id, (c) => c.paymentPending ? null : c.copyWith(paymentPending: true));
        return null;
      }
      final planned = await cloudDocCount(id);
      final claimed = await _update(
          id,
          (c) => c.deleting
              ? c
              : allowed(c)
                  ? c.copyWith(deleting: true, deletedAt: _today, deletedDocs: planned)
                  : null);
      if (claimed == null) return null;
      // One that landed while it was being marked calls the delete off
      // (nothing is gone yet; after this the login loses the workspace).
      if (await _proofWaiting(id)) {
        await _update(
            id, (c) => c.copyWith(deleting: false, clearDeleted: true, deletedDocs: 0, paymentPending: true));
        return null;
      }
      s = claimed;
    }
    await _takeClaims(s);
    await _deleteWorkspace(s);
    await _closeRequest(s);
    final done = await _update(id, (c) => c.deleting ? c.copyWith(deleting: false) : null) ?? s;
    await _log('online copy deleted', id, '${s.showroom}: ${done.deletedDocs} documents');
    return done.deletedDocs;
  }

  /// Tells the owner's PC (which can read only its own request once the
  /// workspace is gone) that the online copy was deleted; the owner may
  /// then ask again from the PC, for a new workspace.
  Future<void> _closeRequest(Subscription s) async {
    if (s.ownerUid.isEmpty) return;
    final path = 'trial_requests/${s.ownerUid}';
    final r = await _store.get(path);
    if (r == null || r['workspace'] != s.id || r['status'] == 'closed') return;
    await _store.update(path, {'status': 'closed', 'deletedOn': formatIsoDate(s.deletedAt ?? _today)});
  }

  Future<bool> _proofWaiting(String id) async => (await _store.get('payment_proofs/$id'))?['status'] == 'sent';

  /// The owner's login may sync this workspace from this PC.
  Future<void> giveClaims(Subscription s) => _giveClaims(s);

  Future<void> _giveClaims(Subscription s) async {
    if (auth == null || s.ownerUid.isEmpty) return;
    await auth!.setClaims(
        s.ownerUid, SyncClaims(ws: s.id, branch: s.branchId, role: SyncRole.authority, device: s.pcId));
  }

  Future<void> _takeClaims(Subscription s) async {
    if (auth == null || s.ownerUid.isEmpty) return;
    await auth!.setClaims(s.ownerUid, null);
  }

  /// Deletes `workspaces/<id>` and everything in it; checks nothing is left.
  Future<int> _deleteWorkspace(Subscription s) async {
    if (!_workspaceId.hasMatch(s.id)) throw StateError('Refusing to delete an odd workspace id: ${s.id}');
    final ws = 'workspaces/${s.id}';
    var count = 0;
    for (final sub in ['records', 'commands', 'members']) {
      for (final d in await _store.list('$ws/$sub')) {
        await _store.delete('$ws/$sub/${d.id}');
        count++;
      }
    }
    if (await _store.get(ws) != null) {
      await _store.delete(ws);
      count++;
    }
    final left = (await _store.list('$ws/records')).length +
        (await _store.list('$ws/commands')).length +
        (await _store.list('$ws/members')).length;
    if (left != 0 || await _store.get(ws) != null) {
      throw StateError('The delete of ${s.showroom} left $left documents. Run it again.');
    }
    return count;
  }

  Future<void> _log(String action, String target, String detail) =>
      _store.add('billing_log', {'at': _clock().toUtc(), 'action': action, 'target': target, 'detail': detail});

  /// A billing log entry written in the same commit as what it records.
  DocWrite _logWrite(String action, String target, String detail,
          {String? docId, Map<String, Object?> extra = const {}}) =>
      DocWrite.set(
          'billing_log/${docId ?? 'log_${_newId()}'}',
          {'at': _clock().toUtc(), 'action': action, 'target': target, 'detail': detail, ...extra},
          mustNotExist: true);

  /// The fields the payments ledger (LM03) reads from a Cloud payment line.
  static Map<String, Object?> _paymentFields(
          {required String showroom,
          required int amountPkr,
          required String plan,
          required String period,
          String method = '',
          String tid = ''}) =>
      {
        'kind': 'cloud',
        'showroom': showroom,
        'amountPkr': amountPkr,
        'plan': plan,
        'period': period,
        'method': method.trim(),
        'tid': tid.trim(),
      };
}
// Authored by: Moazzam Samoo
