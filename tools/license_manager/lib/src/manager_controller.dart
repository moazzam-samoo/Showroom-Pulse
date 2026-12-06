import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:license_admin/auth_admin.dart';
import 'package:license_admin/license_admin.dart';
import 'package:license_admin/payment_proof_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:license_admin/trial_request_repository.dart';
import 'package:showroom_license/showroom_license.dart';

import 'config.dart';

enum ShowroomFilter { all, renewalDue, expired, active, disabled }

/// State and actions of the License Manager.
class ManagerController extends ChangeNotifier {
  ManagerController({
    ShowroomRepository? repository,
    PlanRepository? planRepository,
    SubscriptionRepository? subscriptionRepository,
    TrialRequestRepository? trialRequestRepository,
    PaymentProofRepository? paymentProofRepository,
    this.publicKey = '',
  }) : _repo = repository,
       _proofs = paymentProofRepository,
       _plans = planRepository,
       _subs = subscriptionRepository,
       _requests = trialRequestRepository;

  TrialRequestRepository? _requests;
  PaymentProofRepository? _proofs;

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
      // Looks again once a day while open, so due deletes show up.
      _daily?.cancel();
      _daily = Timer.periodic(const Duration(hours: 24), (_) => refresh());
      final plain = http.Client();
      try {
        rulesOk = await clientCanReadLicenses(
          plain,
          projectId: projectId,
          apiKey: config.apiKey,
        );
      } catch (_) {
        rulesOk = null;
      } finally {
        plain.close();
      }
      await _reload();
    }, rethrowError: false);
  }

  Future<void> refresh() => _run(_reload);

  Future<void> _reload() async {
    showrooms = await repo.list();
    legacy = await repo.legacyDevices();
    if (_plans != null) {
      plans = await _plans!.list();
      billing = await _plans!.config();
    }
    if (_requests != null) trialRequests = await _requests!.pending();
    if (_proofs != null) {
      // A waiting payment keeps its showroom from the delete below.
      await _proofs!.beforeCleanup();
      payments = await _proofs!.waiting();
    }
    if (_subs != null) {
      subscriptions = await _subs!.list();
      // Unpaid trials past their delete date go on their own (plan §4.6).
      if (dueForDelete.isNotEmpty) {
        autoDeleted = [...autoDeleted, ...await _subs!.cleanup()];
        subscriptions = await _subs!.list();
      }
    }
    if (selectedId != null && selected == null) selectedId = null;
    history = selectedId == null ? [] : await repo.history(selectedId!);
  }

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

  Future<BillingConfig> saveBilling(BillingConfig c) =>
      _planChange(() => _plans!.saveConfig(c));

  /// Runs a plan change and re-reads plans and settings; errors go to the caller.
  Future<T> _planChange<T>(Future<T> Function() action) async {
    busy = true;
    notifyListeners();
    try {
      final r = await action();
      plans = await _plans!.list();
      billing = await _plans!.config();
      return r;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<Subscription> startTrial({
    required String showroom,
    required String email,
    required String pcId,
    bool lifetime = false,
    DateTime? startedOn,
  }) => _subsChange(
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
      _subsChange(() => _subs!.markPaid(id, planId, period: period, amountPkr: amountPkr, paymentId: paymentId));

  /// Renew, upgrade (with its credit) or too early for a lower category.
  Future<PaymentQuote> quote(String id, String planId, BillingPeriod period) => _subs!.quote(id, planId, period);

  Future<Subscription> setPaymentPending(String id, bool pending) =>
      _subsChange(() => _subs!.setPaymentPending(id, pending));

  Future<int> deleteNow(String id) => _subsChange(() => _subs!.deleteNow(id));

  Future<Subscription> approveRequest(String id) async {
    try {
      return await _subsChange(() => _requests!.approve(id));
    } finally {
      trialRequests = await _requests!.pending();
      notifyListeners();
    }
  }

  Future<void> rejectRequest(String id, String reason) async {
    await _requests!.reject(id, reason);
    trialRequests = await _requests!.pending();
    notifyListeners();
  }

  Future<Subscription> acceptPayment(String ws) async {
    try {
      return await _subsChange(() => _proofs!.markPaid(ws));
    } finally {
      payments = await _proofs!.waiting();
      notifyListeners();
    }
  }

  Future<void> rejectPayment(String ws, String reason) async {
    try {
      await _subsChange(() => _proofs!.reject(ws, reason));
    } finally {
      payments = await _proofs!.waiting();
      notifyListeners();
    }
  }

  Future<int> removeEntry(String id) =>
      _subsChange(() => _subs!.removeEntry(id));

  Future<List<({String showroom, int documents})>> cleanup() =>
      _subsChange(_subs!.cleanup);

  Future<T> _subsChange<T>(Future<T> Function() action) async {
    busy = true;
    notifyListeners();
    try {
      return await action();
    } finally {
      subscriptions = await _subs!.list();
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
  }) => _mutate(
    () => repo.create(input, period: period, amount: amount, note: note),
  );

  Future<Showroom> renew(
    String id, {
    required String period,
    int amount = 0,
    String note = '',
  }) =>
      _mutate(() => repo.renew(id, period: period, amount: amount, note: note));

  Future<Showroom> update(String id, ShowroomInput input) =>
      _mutate(() => repo.update(id, input));

  Future<Showroom> disable(String id, {String note = ''}) =>
      _mutate(() => repo.disable(id, note: note));

  Future<void> delete(String id) async {
    busy = true;
    notifyListeners();
    try {
      await repo.delete(id);
      if (selectedId == id) selectedId = null;
      await _reload();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Runs a change; errors go to the caller (the dialog shows them), not to
  /// the screen-wide [error].
  Future<Showroom> _mutate(Future<Showroom> Function() action) async {
    busy = true;
    notifyListeners();
    try {
      final result = await action();
      selectedId = result.id;
      await _reload();
      return result;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _run(
    Future<void> Function() body, {
    bool rethrowError = true,
  }) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await body();
    } catch (e) {
      error = e is ArgumentError ? '${e.message}' : '$e';
      if (rethrowError) rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _daily?.cancel();
    _client?.close();
    super.dispose();
  }
}

// Authored by: Moazzam Samoo
