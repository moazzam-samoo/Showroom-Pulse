import 'dart:math';

import 'package:showroom_license/showroom_license.dart';

import 'auth_admin.dart';
import 'firestore_rest.dart';
import 'plan_repository.dart';
import 'showroom_repository.dart' show formatDisplayDate, formatIsoDate;

/// Where an online showroom stands (plan §4.6).
enum SubscriptionState { deleteDue, unpaid, trialEnding, trial, expired, active, deleted }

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
  });

  /// The owner's Firebase Auth login (empty for a trial typed in by hand).
  final String ownerUid;

  /// The showroom's main branch (`AppSettings.mainBranchUid` on its PC).
  final String branchId;

  /// Until when the security rules allow sync: the trial end, or the day
  /// after the last paid day; long past once the online copy is deleted.
  DateTime get syncUntil => deletedAt != null
      ? DateTime.utc(2000)
      : paidUntil != null
          ? DateTime.utc(paidUntil!.year, paidUntil!.month, paidUntil!.day + 1)
          : trialEndsAt;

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
        'syncUntil': syncUntil,
      };

  static Subscription fromDoc(String id, Map<String, Object?> d) => Subscription(
        id: id,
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

  DateTime get _today {
    final n = _clock();
    return DateTime.utc(n.year, n.month, n.day);
  }

  static DateTime _addDays(DateTime d, int days) => DateTime.utc(d.year, d.month, d.day + days);
  static int _between(DateTime a, DateTime b) => b.difference(a).inHours ~/ 24;

  SubscriptionState stateOf(Subscription s) {
    final today = _today;
    if (s.deletedAt != null) return SubscriptionState.deleted;
    if (s.paidUntil != null) {
      return today.isAfter(s.paidUntil!) ? SubscriptionState.expired : SubscriptionState.active;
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
      SubscriptionState.expired => 'Expired ${formatDisplayDate(s.paidUntil!)}',
      SubscriptionState.deleted => 'Online copy deleted ${formatDisplayDate(s.deletedAt!)}',
    };
  }

  /// The date that matters next, for sorting.
  DateTime _nextDate(Subscription s) => switch (stateOf(s)) {
        SubscriptionState.trial || SubscriptionState.trialEnding => s.trialEndsAt,
        SubscriptionState.unpaid || SubscriptionState.deleteDue => s.deleteAt,
        SubscriptionState.active || SubscriptionState.expired => s.paidUntil!,
        SubscriptionState.deleted => s.deletedAt!,
      };

  /// All online showrooms, most urgent first.
  Future<List<Subscription>> list() async {
    final all = [for (final d in await _store.list('subscriptions')) Subscription.fromDoc(d.id, d.data)];
    all.sort((a, b) {
      final c = stateOf(a).index.compareTo(stateOf(b).index);
      if (c != 0) return c;
      final d = _nextDate(a).compareTo(_nextDate(b));
      return d != 0 ? d : a.showroom.toLowerCase().compareTo(b.showroom.toLowerCase());
    });
    return all;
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
    await _store.set('subscriptions/${s.id}', s.toDoc());
    final trialDoc = {'usedOn': formatIsoDate(start), 'workspace': s.id};
    await _store.set(pcKey, trialDoc);
    await _store.set(mailKey, trialDoc);
    await _log('trial started', s.id, '$name, ${config.trialDays} days, until ${formatIsoDate(ends)}');
    return s;
  }

  Future<Subscription> setPaymentPending(String id, bool pending) async {
    final s = (await _get(id)).copyWith(paymentPending: pending);
    await _store.set('subscriptions/$id', s.toDoc());
    await _log(pending ? 'payment received, to check' : 'payment check cleared', id, s.showroom);
    return s;
  }

  /// Records a payment for [planId]. The paid period runs on from the
  /// current one if that has not ended yet, otherwise from today. The price
  /// is the plan's (with the Lifetime discount) unless [amountPkr] is typed.
  Future<Subscription> markPaid(String id, String planId, {int? amountPkr}) async {
    final s = await _get(id);
    final plan = (await _plans.list()).where((p) => p.id == planId).firstOrNull;
    if (plan == null) throw ArgumentError('Choose a plan.');
    if (amountPkr != null && amountPkr < 0) throw ArgumentError('The amount cannot be negative.');
    final config = await _plans.config();
    final base = s.paidUntil != null && !s.paidUntil!.isBefore(_today) ? s.paidUntil! : _today;
    final paid = s.copyWith(
      paidUntil: _addDays(base, plan.days),
      planId: plan.id,
      planName: plan.name,
      pricePaidPkr: amountPkr ?? config.priceFor(plan.pricePkr, lifetime: s.lifetime),
      paymentPending: false,
      clearDeleted: true,
    );
    await _store.set('subscriptions/$id', paid.toDoc());
    // Paying after the delete opens the same workspace again.
    if (s.deletedAt != null) await _giveClaims(paid);
    await _log('paid', id,
        '${s.showroom}: ${plan.name}, Rs ${paid.pricePaidPkr}, until ${formatIsoDate(paid.paidUntil!)}');
    return paid;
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

  /// Unpaid trials past their delete date (none with a payment waiting).
  Future<List<Subscription>> dueForDelete() async =>
      (await list()).where((s) => stateOf(s) == SubscriptionState.deleteDue).toList();

  /// Deletes the cloud copy of every workspace due for delete.
  Future<List<({String showroom, int documents})>> cleanup() async => [
        for (final s in await dueForDelete()) (showroom: s.showroom, documents: await _deleteCloudCopy(s)),
      ];

  /// Deletes the cloud copy of an unpaid trial before its date. Refused for
  /// a running trial, a paid or expired plan, or a payment waiting.
  Future<int> deleteNow(String id) async {
    final s = await _get(id);
    final st = stateOf(s);
    if (s.paymentPending) throw ArgumentError('A payment is waiting for check. Clear it first.');
    if (st != SubscriptionState.unpaid && st != SubscriptionState.deleteDue) {
      throw ArgumentError('Only an unpaid trial can be deleted.');
    }
    return _deleteCloudCopy(s);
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
    final count = await _deleteWorkspace(s);
    if (claims) await _takeClaims(s);
    await _store.delete('subscriptions/${s.id}');
    for (final key in ['trials/pc_${s.pcId}', 'trials/email_${s.email}']) {
      if ((await _store.get(key))?['workspace'] == s.id) await _store.delete(key);
    }
    await _log('entry removed', s.id, '${s.showroom}: $count documents');
    return count;
  }

  Future<int> _deleteCloudCopy(Subscription s) async {
    final count = await _deleteWorkspace(s);
    await _takeClaims(s);
    await _store.set('subscriptions/${s.id}', s.copyWith(deletedAt: _today, deletedDocs: count).toDoc());
    await _log('online copy deleted', s.id, '${s.showroom}: $count documents');
    return count;
  }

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
}
// Authored by: Moazzam Samoo
