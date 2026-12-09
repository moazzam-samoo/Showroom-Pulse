import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:license_admin/auth_admin.dart';
import 'package:license_admin/license_admin.dart';
import 'package:license_admin/license_request_repository.dart';
import 'package:license_admin/payment_ledger.dart';
import 'package:license_admin/payment_proof_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:license_admin/trial_request_repository.dart';
import 'package:showroom_license/showroom_license.dart';

import 'config.dart';

enum ShowroomFilter { all, renewalDue, expired, active, disabled }

/// State and actions of Showroom Pulse Admin.
class ManagerController extends ChangeNotifier {
  ManagerController({
    ShowroomRepository? repository,
    PlanRepository? planRepository,
    SubscriptionRepository? subscriptionRepository,
    TrialRequestRepository? trialRequestRepository,
    PaymentProofRepository? paymentProofRepository,
    LicenseRequestRepository? licenseRequestRepository,
    PaymentLedger? paymentLedger,
    this.publicKey = '',
  }) : _repo = repository,
       _ledger = paymentLedger,
       _licenseRequests = licenseRequestRepository,
       _proofs = paymentProofRepository,
       _plans = planRepository,
       _subs = subscriptionRepository,
       _requests = trialRequestRepository;

  TrialRequestRepository? _requests;
  PaymentProofRepository? _proofs;
  LicenseRequestRepository? _licenseRequests;
  PaymentLedger? _ledger;

  /// Free trials ending within 3 days (today included): the follow-up list.
  List<Showroom> get followUps => _repo == null ? const [] : repo.trialsEnding(showrooms);

  /// Called with requests that arrived since the last look (the app shows a
  /// Windows notification). Not called for the requests found at start.
  void Function(List<LicenseRequest> fresh)? onNewRequests;

  /// Request ids already seen; null until the first load.
  Set<String>? _seenRequests;
  Timer? _watch;

  /// How often the open app looks for new requests.
  static const watchEvery = Duration(minutes: 2);

  /// Reads the requests again without the busy spinner and tells
  /// [onNewRequests] about new open ones. Errors are ignored (next look).
  Future<void> checkNewRequests() async {
    if (_licenseRequests == null || busy) return;
    try {
      await _reloadLicenseRequests();
      notifyListeners();
    } catch (_) {}
  }

  void _noticeNew() {
    final open = licenseRequests.where((r) => r.isOpen).toList();
    final seen = _seenRequests;
    _seenRequests = {...?seen, for (final r in licenseRequests) r.id};
    if (seen == null) return;
    final fresh = open.where((r) => !seen.contains(r.id)).toList();
    if (fresh.isNotEmpty) onNewRequests?.call(fresh);
  }

  /// LM03: every license and Cloud payment, newest first.
  List<LedgerEntry> ledger = [];

  /// LM03: totals per Pakistan month, newest first.
  List<MonthTotal> get monthTotals => PaymentLedger.totalsByMonth(ledger);

  /// The Cloud entries of showroom [s]'s PCs (same PC ID), newest first.
  List<Subscription> cloudFor(Showroom s) => [
        for (final x in subscriptions)
          if (s.devices.contains(LicenseData.normalizeDevice(x.pcId))) x,
      ];

  /// LM02: the payments of showroom [s]: its licenses and its Cloud plans.
  List<LedgerEntry> paymentsFor(Showroom s) =>
      PaymentLedger.forTarget(ledger, {s.id, for (final x in cloudFor(s)) x.id});

  /// LM01: trial, extension and Lifetime requests from the website (newest first).
  List<LicenseRequest> licenseRequests = [];

  /// Requests still to decide (shown as a count on the Requests tab).
  int get openLicenseRequests => licenseRequests.where((r) => r.isOpen).length;

  /// The showroom that already holds a request's PC (extend / Lifetime).
  Showroom? showroomForPc(String pcId) =>
      showrooms.where((s) => s.devices.contains(LicenseData.normalizeDevice(pcId))).firstOrNull;

  /// Payment proofs sent from Windows apps, waiting for a check.
  List<PaymentProof> payments = [];

  /// Trials asked for from Windows apps, oldest first.
  List<TrialRequest> trialRequests = [];

  SubscriptionRepository? _subs;
  SubscriptionRepository get subsRepo => _subs!;
  Timer? _daily;

  /// Online showrooms (`subscriptions/`), most urgent first.
  List<Subscription> subscriptions = [];

  /// Deleted entries are listed only when this is on.
  bool showDeleted = false;

  int get deletedCount => _subs == null
      ? 0
      : subscriptions
            .where((s) => _subs!.stateOf(s) == SubscriptionState.deleted)
            .length;

  /// The rows the Online tab shows.
  List<Subscription> get visibleSubscriptions => showDeleted || _subs == null
      ? subscriptions
      : subscriptions
            .where((s) => _subs!.stateOf(s) != SubscriptionState.deleted)
            .toList();

  void setShowDeleted(bool v) {
    showDeleted = v;
    notifyListeners();
  }

  /// What the automatic cleanup deleted since the manager opened.
  List<({String showroom, int documents})> autoDeleted = [];

  void clearAutoDeleted() {
    autoDeleted = [];
    notifyListeners();
  }

  /// Unpaid trials past their delete date.
  List<Subscription> get dueForDelete => _subs == null
      ? const []
      : subscriptions
            .where((s) => _subs!.stateOf(s) == SubscriptionState.deleteDue)
            .toList();

  ShowroomRepository? _repo;
  PlanRepository? _plans;

  /// 0: Showrooms, 1: Plans.
  int tab = 0;
  List<CloudPlan> plans = [];
  BillingConfig billing = const BillingConfig();
  http.Client? _client;
  String publicKey;
  String projectId = '';

  bool get connected => _repo != null;
  ShowroomRepository get repo => _repo!;

  bool busy = false;
  String? error;
  List<Showroom> showrooms = [];
  List<LegacyDevice> legacy = [];
  String? selectedId;
  List<HistoryEntry> history = [];
  String search = '';
  ShowroomFilter filter = ShowroomFilter.all;

  /// true: client apps can read `licenses/`; false: rule missing; null: unknown.
  bool? rulesOk;

  Showroom? get selected =>
      showrooms.where((s) => s.id == selectedId).firstOrNull;

  Map<ShowroomStatus, int> get counts => repo.counts(showrooms);

  List<Showroom> get visible {
    final q = search.trim().toLowerCase();
    return showrooms.where((s) {
      final st = repo.statusOf(s);
      final okFilter = switch (filter) {
        ShowroomFilter.all => true,
        ShowroomFilter.renewalDue => st == ShowroomStatus.expiringSoon,
        ShowroomFilter.expired =>
          st == ShowroomStatus.grace || st == ShowroomStatus.readOnly,
        ShowroomFilter.active => st == ShowroomStatus.active,
        ShowroomFilter.disabled => st == ShowroomStatus.disabled,
      };
      if (!okFilter) return false;
      if (q.isEmpty) return true;
      return [
        s.name,
        s.owner,
        s.phone,
        s.city,
        ...s.devices,
      ].any((f) => f.toLowerCase().contains(q));
    }).toList();
  }

  /// Opens the signing key and the service account from [config].
  Future<void> connect(ManagerConfig config) async {
    await _run(() async {
      final keyFile = File(config.keyPath);
      if (!keyFile.existsSync()) {
        throw StateError('Signing key not found at ${config.keyPath}.');
      }
      final saFile = File(config.serviceAccountPath);
      if (!saFile.existsSync()) {
        throw StateError(
          'Service account file not found at ${config.serviceAccountPath}.',
        );
      }
      final privateKey = keyFile.readAsStringSync().trim();
      publicKey = LicenseKeys.fromPrivateKey(privateKey).publicKey;
      final fs = await connectFirestore(saFile);
      _client?.close();
      _client = fs.client;
      projectId = fs.projectId;
      _repo = ShowroomRepository(fs.store, privateKey: privateKey);
      _plans = PlanRepository(fs.store);
      final auth = AuthAdmin(fs.client, projectId: fs.projectId);
      _subs = SubscriptionRepository(fs.store, _plans!, auth: auth);
      _requests = TrialRequestRepository(fs.store, _subs!, auth);
      _proofs = PaymentProofRepository(fs.store, _subs!);
      _licenseRequests = LicenseRequestRepository(fs.store, _repo!);
      _ledger = PaymentLedger(fs.store);
      // Looks again once a day while open, so due deletes show up.
      _daily?.cancel();
      _daily = Timer.periodic(const Duration(hours: 24), (_) => refresh());
      _watch?.cancel();
      _watch = Timer.periodic(watchEvery, (_) => checkNewRequests());
      await Future.wait([_reload(), _checkClientRule(config.apiKey)]);
    });
  }

  Future<void> _checkClientRule(String apiKey) async {
    final plain = http.Client();
    try {
      rulesOk = await clientCanReadLicenses(plain, projectId: projectId, apiKey: apiKey)
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      rulesOk = null;
    } finally {
      plain.close();
    }
  }

  Future<void> refresh() => _run(_reload);

  Future<void> _reload() async {
    await Future.wait([_reloadShowrooms(), _reloadPlans(), _reloadOnline(), _reloadLicenseRequests(), _reloadLedger()]);
  }

  Future<void> _reloadLedger() async {
    final source = _ledger;
    if (source == null) return;
    ledger = await source.list();
  }

  Future<void> _reloadShowrooms() async {
    final (updatedShowrooms, updatedLegacy) = await (repo.list(), repo.legacyDevices()).wait;
    showrooms = updatedShowrooms;
    legacy = updatedLegacy;
    if (selectedId != null && selected == null) selectedId = null;
    history = selectedId == null ? [] : await repo.history(selectedId!);
  }

  Future<void> _reloadPlans() async {
    final source = _plans;
    if (source == null) return;
    final (updatedPlans, updatedBilling) = await (source.list(), source.config()).wait;
    plans = updatedPlans;
    billing = updatedBilling;
  }

  Future<void> _reloadOnline() async {
    final source = _subs;
    if (source == null) return;
    // Prune old receipts and preserve pending payments before due deletes.
    await _proofs?.beforeCleanup();
    subscriptions = await source.list();
    if (dueForDelete.isNotEmpty || subscriptions.any((s) => s.deleting)) {
      autoDeleted = [...autoDeleted, ...await source.cleanup()];
      subscriptions = await source.list();
    }
    final requests = _requests?.pending() ?? Future.value(trialRequests);
    final proofs = _proofs?.waiting(subscriptions: subscriptions) ?? Future.value(payments);
    final (updatedRequests, updatedPayments) = await (requests, proofs).wait;
    trialRequests = updatedRequests;
    payments = updatedPayments;
  }

  Future<void> _reloadLicenseRequests() async {
    final source = _licenseRequests;
    if (source == null) return;
    licenseRequests = await source.list();
    _noticeNew();
  }

  /// [approvalId]: one per Approve dialog; the same id finishes an approval
  /// that was cut off, and never issues or credits twice.
  Future<Showroom> approveLicenseRequest(
    LicenseRequest r, {
    required String approvalId,
    String? period,
    int amountPkr = 0,
    String method = '',
    String tid = '',
    String note = '',
  }) => _change(() async {
    try {
      final s = await _licenseRequests!.approve(r,
          approvalId: approvalId, period: period, amountPkr: amountPkr, method: method, tid: tid, note: note);
      selectedId = s.id;
      return s;
    } finally {
      await _refreshAfterChange(() async {
        await _reloadLicenseRequests();
        await _reloadShowrooms();
        await _reloadLedger();
      });
    }
  });

  Future<void> rejectLicenseRequest(LicenseRequest r, String reason) => _change(() async {
    await _licenseRequests!.reject(r, reason);
    await _refreshAfterChange(_reloadLicenseRequests);
  });

  Future<void> select(String? id) => _run(() async {
    selectedId = id;
    history = id == null ? [] : await repo.history(id);
  });

  void setSearch(String v) {
    search = v;
    notifyListeners();
  }

  void setTab(int t) {
    tab = t;
    notifyListeners();
  }

  Future<CloudPlan> addPlan(PlanInput input) =>
      _planChange(() => _plans!.add(input));

  Future<CloudPlan> updatePlan(String id, PlanInput input) =>
      _planChange(() => _plans!.update(id, input));

  Future<CloudPlan> setPlanActive(String id, bool active) =>
      _planChange(() => _plans!.setActive(id, active));

  Future<void> movePlan(String id, int delta) =>
      _planChange(() => _plans!.move(id, delta));

  Future<BillingConfig> saveBilling(BillingConfig c) => _change(() async =>
      billing = await _plans!.saveConfig(c));

  Future<T> _planChange<T>(Future<T> Function() action) => _change(() async {
    final result = await action();
    await _refreshAfterChange(() async => plans = await _plans!.list());
    return result;
  });

  Future<Subscription> startTrial({
    required String showroom,
    required String email,
    required String pcId,
    bool lifetime = false,
    DateTime? startedOn,
  }) => _changeSubscription(
    () => _subs!.startTrial(
      showroom: showroom,
      email: email,
      pcId: pcId,
      lifetime: lifetime,
      startedOn: startedOn,
    ),
  );

  /// [paymentId]: one per Mark paid dialog, so pressing Save again after
  /// an error never credits the same payment twice.
  Future<Subscription> markPaid(String id, String planId,
          {BillingPeriod? period, int? amountPkr, String? paymentId}) =>
      _changeSubscription(() => _subs!.markPaid(id, planId, period: period, amountPkr: amountPkr, paymentId: paymentId));

  /// Renew, upgrade (with its credit) or too early for a lower category.
  Future<PaymentQuote> quote(String id, String planId, BillingPeriod period) => _subs!.quote(id, planId, period);

  Future<Subscription> setPaymentPending(String id, bool pending) =>
      _changeSubscription(() => _subs!.setPaymentPending(id, pending));

  Future<int> deleteNow(String id) => _change(() async {
    final result = await _subs!.deleteNow(id);
    await _refreshAfterChange(() async => _rememberSubscription(await _subs!.get(id)));
    return result;
  });

  Future<int> deleteOnRequest(String id, String ref, String confirmedName) => _requestedDelete(id,
      () => subsRepo.deleteOnRequest(id, requestRef: ref, confirmedShowroomName: confirmedName));

  Future<int> resumeRequestedDelete(String id) => _requestedDelete(id, () => subsRepo.resumeRequestedDelete(id));

  Future<int> _requestedDelete(String id, Future<int> Function() action) => _change(() async {
    try {
      final count = await action();
      payments = payments.where((p) => p.workspace != id).toList();
      return count;
    } finally {
      await _refreshAfterChange(() async => _rememberSubscription(await subsRepo.get(id)));
    }
  });

  Future<Subscription> approveRequest(String id) => _changeSubscription(() async {
    final result = await _requests!.approve(id);
    trialRequests = trialRequests.where((r) => r.id != id).toList();
    return result;
  });

  Future<void> rejectRequest(String id, String reason) => _change(() async {
    await _requests!.reject(id, reason);
    trialRequests = trialRequests.where((r) => r.id != id).toList();
  });

  Future<Subscription> acceptPayment(String ws) => _changeSubscription(() async {
    final result = await _proofs!.markPaid(ws);
    payments = payments.where((p) => p.workspace != ws).toList();
    return result;
  });

  Future<void> rejectPayment(String ws, String reason) => _change(() async {
    await _proofs!.reject(ws, reason);
    payments = payments.where((p) => p.workspace != ws).toList();
    await _refreshAfterChange(() async => _rememberSubscription(await _subs!.get(ws)));
  });

  Future<int> removeEntry(String id) => _change(() async {
    final result = await _subs!.removeEntry(id);
    subscriptions = subscriptions.where((s) => s.id != id).toList();
    payments = payments.where((p) => p.workspace != id).toList();
    return result;
  });

  Future<List<({String showroom, int documents})>> cleanup() => _change(() async {
    final result = await _subs!.cleanup();
    await _refreshAfterChange(() async => subscriptions = await _subs!.list());
    return result;
  });

  Future<Subscription> _changeSubscription(Future<Subscription> Function() action) => _change(() async {
    final result = await action();
    _rememberSubscription(result);
    await _refreshAfterChange(_reloadLedger);
    return result;
  });

  void _rememberSubscription(Subscription result) {
    subscriptions = [
      ...subscriptions.where((s) => s.id != result.id),
      result,
    ]..sort(subsRepo.compareUrgency);
  }

  /// These reads run after the change is already saved.
  Future<void> _refreshAfterChange(Future<void> Function() refresh) async {
    try {
      await refresh();
    } catch (e) {
      error = 'Change saved. Use Refresh to update this screen. ($e)';
    }
  }

  Future<T> _change<T>(Future<T> Function() action) async {
    if (busy) throw StateError('Wait for the current action to finish.');
    busy = true;
    error = null;
    notifyListeners();
    try {
      return await action();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  void setFilter(ShowroomFilter f) {
    filter = f;
    notifyListeners();
  }

  Future<Showroom> create(
    ShowroomInput input, {
    required String period,
    int amount = 0,
    String note = '',
    String method = '',
    String tid = '',
  }) => _mutate(
    () => repo.create(input, period: period, amount: amount, note: note, method: method, tid: tid),
  );

  Future<Showroom> renew(
    String id, {
    required String period,
    int amount = 0,
    String note = '',
    String method = '',
    String tid = '',
  }) =>
      _mutate(() => repo.renew(id, period: period, amount: amount, note: note, method: method, tid: tid));

  /// LM02: the license goes from PC [fromPc] to [toPc]; the old PC turns read-only.
  Future<Showroom> move(String id, {required String fromPc, required String toPc, String note = ''}) =>
      _mutate(() => repo.move(id, fromPc: fromPc, toPc: toPc, note: note));

  Future<Showroom> update(String id, ShowroomInput input) =>
      _mutate(() => repo.update(id, input));

  Future<Showroom> disable(String id, {String note = ''}) =>
      _mutate(() => repo.disable(id, note: note));

  Future<void> delete(String id) => _change(() async {
    await repo.delete(id);
    if (selectedId == id) {
      selectedId = null;
      history = [];
    }
    showrooms = showrooms.where((s) => s.id != id).toList();
    await _refreshAfterChange(_reloadShowrooms);
  });

  /// Runs a change; errors go to the caller (the dialog shows them), not to
  /// the screen-wide [error].
  Future<Showroom> _mutate(Future<Showroom> Function() action) => _change(() async {
    final result = await action();
    selectedId = result.id;
    await _refreshAfterChange(() async {
      await _reloadShowrooms();
      await _reloadLedger();
    });
    return result;
  });

  Future<void> _run(Future<void> Function() body) async {
    if (busy) return;
    await _change(() async {
      try {
        await body();
      } catch (e) {
        error = e is ArgumentError ? '${e.message}' : '$e';
      }
    });
  }

  @override
  void dispose() {
    _daily?.cancel();
    _watch?.cancel();
    _client?.close();
    super.dispose();
  }
}

// Authored by: Moazzam Samoo
