import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/navigation/sp_routes.dart';
import '../data/app_clock.dart';
import '../data/alert_builder.dart';
import '../data/emi_reminders.dart';
import '../data/cloud/pairing_client.dart';
import '../data/cloud/record_mapper.dart';
import '../data/local_wipe.dart';
import '../data/pin_store.dart';
import '../data/fixtures/fixture_ledger_builder.dart';
import '../data/fixtures/sample_fixtures.dart';
import '../data/models/home_kpi.dart';
import '../data/fixtures/sample_pairing_client.dart';
import '../data/session_store.dart';
import '../data/sync_status.dart';
import '../features/entry/qr_scanner.dart';
import '../data/models/subscription_info.dart';
import '../data/workspace_source.dart';
import 'app_scenarios.dart';
import 'refresh_scheduler.dart';
import 'workspace_session_state.dart';

enum SignInResult {
  successNeedsPinSetup,
  successLocked,
  unassigned,
  pendingDevice,
  invalidCredentials,
  offline,
}

class MockAppController extends ChangeNotifier {
  MockAppController({
    this.firebaseReady = true,
    this.useOwnerFixtures = true,
    WorkspaceSource? owner,
    AppClock? clock,
    PairingClient? pairing,
    SessionStore? sessions,
    Future<String?> Function()? deviceModel,
    this.qrScanner = const SampleQrScanner(),
    PinStore? pin,
    WorkspaceSource Function(SavedSession session)? ownerSourceFor,
    Future<void> Function()? deleteLogin,
    Future<void> Function()? signOutLogin,
    Future<void> Function()? clearCache,
    this.pdfDir,
    this.sharedPdfDir,
    this.reminders,
    Duration Function()? uptime,
    Timer Function(Duration, void Function(Timer))? refreshTimer,
  })  : clock = clock ?? AppClock.fixture,
        ownerSource = owner,
        sessions = sessions ?? SessionStore.memory(),
        pin = pin ?? PinStore.memory(),
        _ownerSourceFor = ownerSourceFor,
        _deleteLogin = deleteLogin ?? (() async {}),
        _signOutLogin = signOutLogin ?? (() async {}),
        _clearCache = clearCache,
        _uptime = uptime ?? _stopwatchUptime(),
        _deviceModel = deviceModel,
        _ownerSession = _initialOwnerSession(useOwnerFixtures, clock ?? AppClock.fixture),
        _demoSession = WorkspaceSessionState(
          dataset: SampleFixtures.buildDemoWorkspace(),
          cachedDocsMb: 4.2,
        ) {
    this.pairing = pairing ?? (useOwnerFixtures
        ? SamplePairingClient(isOffline: () => _offline)
        : const UnavailablePairingClient());
    pendingPhoneName = _fallbackPhoneName;
    autoRefresh = RefreshScheduler(
      hasNews: () async => await ownerSource?.hasNews() ?? false,
      refresh: refreshOwner,
      active: () => isOwner && !isLocked && ownerSource != null && ownerHasCopy,
      periodic: refreshTimer,
    );
    releaseSlot = ReleaseSlot(
      sessions: this.sessions,
      pairing: this.pairing,
      deleteLogin: _deleteLogin,
      signOut: _signOutLogin,
    );
  }

  static Duration Function() _stopwatchUptime() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// The App Lock PIN (a salted hash in secure storage).
  final PinStore pin;

  /// Makes the cloud source for a paired showroom (null: sample data).
  final WorkspaceSource Function(SavedSession session)? _ownerSourceFor;
  final Future<void> Function() _deleteLogin;
  final Future<void> Function() _signOutLogin;
  final Future<void> Function()? _clearCache;
  final Duration Function() _uptime;

  /// Saved PDFs, removed by the wipe.
  final Directory? pdfDir;
  final Directory? sharedPdfDir;
  final EmiReminders? reminders;

  /// M8: gives this phone's slot back to the PC.
  late final ReleaseSlot releaseSlot;

  /// The paired showroom, if any.
  SavedSession? get savedSession => sessions.session;

  /// Shown on Welcome after the online copy was deleted.
  String? welcomeNotice;
  static const deletedNotice =
      "This showroom's online copy was deleted. Your PC still has all its data.";

  /// Whether the phone holds a complete copy of the paired showroom.
  bool ownerHasCopy = false;

  /// The PC heartbeat read with the last copy (08 card).
  Heartbeat? ownerHeartbeat;

  /// §B row 3a: no copy yet and the PC cannot give a complete one.
  PcBlock? pcBlock;

  /// An extra note while cached data is shown (Update PC app, upload stuck).
  SyncNote? syncNote;

  /// Screens show data (§B rows 5–6 show the cache too). Demo keeps its
  /// scenarios: loading, offline without a copy and errors block.
  bool get showsCachedData => ownerSource != null
      ? ownerHasCopy
      : !(syncScenario == SyncScenario.loading ||
          syncScenario == SyncScenario.offlineNoCache ||
          syncScenario == SyncScenario.errorRetry);

  /// True while 08 runs the first pull.
  bool ownerLoading = false;

  /// Splash already moved to the end screen (a wipe at start).
  static const alreadyRouted = '';

  /// Pairing with the owner's PC (sample codes when none is given).
  late final PairingClient pairing;

  /// What survives an app kill: the pending pairing and the saved session.
  final SessionStore sessions;

  /// The camera for the PC's pairing QR.
  final QrScanner qrScanner;

  final Future<String?> Function()? _deviceModel;

  bool get _offline =>
      syncScenario == SyncScenario.offlineNoCache || syncScenario == SyncScenario.offlineCached;

  /// The phone's model for the Phone name field (03).
  Future<String> deviceModel() async {
    try {
      final name = (await _deviceModel?.call())?.trim() ?? '';
      if (name.isNotEmpty) return name.length > 60 ? name.substring(0, 60) : name;
    } catch (_) {}
    return _fallbackPhoneName;
  }

  /// False when Firebase did not start; the owner flows (Tasks 2–3) then
  /// show "Unable to verify access". Demo never needs it.
  final bool firebaseReady;

  /// Widget tests can start with a fixture owner. Production starts empty.
  final bool useOwnerFixtures;

  /// "Now" for the owner session (Pakistan time; fixed in tests and previews).
  final AppClock clock;

  /// Where the owner's showroom comes from. Null: the sample data (tests,
  /// previews).
  WorkspaceSource? ownerSource;

  @override
  void dispose() {
    autoRefresh.stop();
    super.dispose();
  }

  /// Follows the PC while the app is open: a cheap check every 30 s, a
  /// refresh only when the PC sent something (owner's request, 2026-12-07).
  late final RefreshScheduler autoRefresh;

  Future<void>? _ownerRefresh;

  /// Shows the owner source's last complete copy, if it has one.
  Future<void> loadOwnerFromSource() async {
    final generation = LocalWipe.generation;
    final dataset = await ownerSource?.cached();
    if (dataset == null || generation != LocalWipe.generation) return;
    _applyOwner(dataset);
  }

  void _applyOwner(WorkspaceDataset dataset) {
    _ownerSession.updateSnapshot(dataset.withClock(clock));
    ownerHasCopy = true;
    _refreshAlerts();
    _scheduleReminders();
    notifyListeners();
  }

  void _useSession(SavedSession s) {
    pendingPhoneName = s.phoneName;
    final make = _ownerSourceFor;
    if (make != null) ownerSource = make(s);
    _ownerSession.readAlertIds
      ..clear()
      ..addAll(sessions.readAlerts(s.ws));
    _ownerSession.dueEmiAlertsEnabled = sessions.dueEmiAlerts(s.ws);
  }

  /// After the PIN: Home when a copy is on the phone, else 08 for the first pull.
  String get ownerHomeRoute => ownerSource != null && !ownerHasCopy ? SpRoutes.workspace : SpRoutes.shell;

  /// One refresh of the paired showroom (pull-to-refresh, 08's first pull).
  /// Revoked or deleted ends the session with the wipe.
  Future<void> refreshOwner() =>
      _ownerRefresh ??= _refreshOwner().whenComplete(() => _ownerRefresh = null);

  Future<void> _refreshOwner() async {
    final source = ownerSource;
    if (source == null) return;
    final generation = LocalWipe.generation;
    WorkspaceLoad result;
    try {
      result = await source.refresh();
    } catch (e) {
      result = Failed('$e', null);
    }
    if (generation != LocalWipe.generation) return; // the session ended meanwhile
    WorkspaceDataset? keep;
    switch (result) {
      case Revoked():
        await LocalWipe.all(end: WipeEnd.removed);
        return;
      case Deleted():
        await LocalWipe.all(end: WipeEnd.deleted);
        return;
      case Discarded():
        return;
      case Loaded(:final dataset, :final heartbeat):
        ownerHeartbeat = heartbeat;
        keep = dataset;
      case Offline(:final cached) ||
            Incomplete(:final cached) ||
            NeedsPcUpdate(:final cached) ||
            WaitingFirstUpload(:final cached) ||
            Failed(:final cached):
        keep = cached;
    }
    if (keep != null) {
      _ownerSession.updateSnapshot(keep.withClock(clock));
      ownerHasCopy = true;
    }
    // Plan §B: one value for the chip, the banners and the blocked states.
    final status = SyncStatusResolver.resolve(
      last: result,
      hasCache: ownerHasCopy,
      refreshing: false,
      now: clock.now(),
      heartbeat: ownerHeartbeat,
      plan: subscription.kind,
    );
    syncScenario = status.scenario;
    pcBlock = status.blocked;
    syncNote = status.note;
    workspaceScenario = !ownerHasCopy
        ? WorkspaceAccessScenario.offlineNoCache
        : result is Offline
            ? WorkspaceAccessScenario.offlineCached
            : WorkspaceAccessScenario.assignedSingle;
    _refreshAlerts();
    if (result is Loaded) _scheduleReminders();
    notifyListeners();
  }

  /// 08's first pull.
  Future<void> firstPull() async {
    ownerLoading = true;
    notifyListeners();
    await refreshOwner();
    ownerLoading = false;
    notifyListeners();
  }

  /// The wipe's data step (plan §E), registered by the app.
  Future<void> wipeData(WipeEnd end) async {
    final phone = sessions.session?.phoneName ?? pendingPhoneName;
    final clear = _clearCache;
    await LocalData(
      pin: pin,
      sessions: sessions,
      pdfDir: pdfDir,
      extras: [
        if (clear != null) clear,
        if (sharedPdfDir case final dir?) () => _deletePdfDirectory(dir),
        if (reminders != null) () => reminders!.replace(const []),
      ],
    ).wipe();
    _pinWaitTimer?.cancel();
    _sessionMode = SessionMode.signedOut;
    isLocked = false;
    isPinConfigured = false;
    pinError = null;
    pinWaiting = false;
    _wrongPins = 0;
    ownerSource = null;
    ownerHasCopy = false;
    ownerHeartbeat = null;
    pcBlock = null;
    syncNote = null;
    pairedAt = null;
    pairingShowroom = null;
    pendingPhoneName = phone;
    pairingStatus = end == WipeEnd.removed ? PairingStatus.revoked : PairingStatus.idle;
    welcomeNotice = end == WipeEnd.deleted ? deletedNotice : null;
    _ownerSession = _initialOwnerSession(useOwnerFixtures && _ownerSourceFor == null, clock)
      ..cachedDocsMb = 0;
    notifyListeners();
  }

  /// The screen the wipe ends on.
  String endRouteFor(WipeEnd end) => end == WipeEnd.removed ? SpRoutes.deviceAccess : SpRoutes.welcome;

  /// Forgot PIN (M8): release the slot, wipe, back to Welcome.
  Future<void> forgotPin() => releaseThisPhone();

  /// Sign Out, Forgot PIN and Remove this phone (M8): the phone revokes its
  /// own slot on the PC (later if offline), deletes its login, wipes
  /// everything local and ends on Welcome.
  Future<void> releaseThisPhone() async {
    final s = sessions.session;
    if (s != null) {
      await releaseSlot.run(s.ws);
    } else {
      await LocalWipe.all(end: WipeEnd.signedOut);
    }
  }

  SessionMode _sessionMode = SessionMode.signedOut;
  WorkspaceSessionState _ownerSession;
  WorkspaceSessionState _demoSession;

  StartupScenario startupScenario = StartupScenario.firstLaunch;
  SyncScenario syncScenario = SyncScenario.synced;
  CloudPlanKind cloudPlanKind = CloudPlanKind.active;
  WorkspaceAccessScenario workspaceScenario =
      WorkspaceAccessScenario.assignedSingle;

  PairingStatus pairingStatus = PairingStatus.idle;
  late String pendingPhoneName;
  String get _fallbackPhoneName => useOwnerFixtures ? SampleFixtures.defaultPhoneName : 'My phone';
  String? pairingError;

  /// The showroom named on the code (09 Showroom row).
  String? pairingShowroom;

  /// When the PC allowed this phone (the member doc's `pairedAt`).
  DateTime? pairedAt;

  bool isPinConfigured = false;
  bool isLocked = false;
  bool biometricsEnabled = false; // M5: PIN only
  bool pinWaiting = false;
  int _wrongPins = 0;
  Timer? _pinWaitTimer;
  Future<void>? _pinSaving;
  Duration? _pausedAt;
  static const pinWait = Duration(seconds: 30);

  static String _waitText(int seconds) => 'Too many tries. Try again in $seconds s.';
  static const autoLockAfter = Duration(minutes: 1);
  bool autoLockEnabled = true;
  String? pinError;

  bool isRefreshing = false;
  bool simulateEmptyAlerts = false;
  bool simulateDeletionFailure = false;
  bool simulatePdfSaveFailure = false;
  MockPdfSaveState pdfSaveState = MockPdfSaveState.idle;
  String? lastSavedPdfLocation;

  SessionMode get sessionMode => _sessionMode;
  bool get isDemo => _sessionMode == SessionMode.demo;
  bool get isOwner => _sessionMode == SessionMode.owner;
  bool get isOnlineCopyDeleted =>
      syncScenario == SyncScenario.onlineCopyDeleted ||
      (!isDemo && ownerSource == null && cloudPlanKind == CloudPlanKind.deleted);

  WorkspaceSessionState get currentWorkspace =>
      isDemo ? _demoSession : _ownerSession;

  List<HomeKpi> _demoHomeKpis = HomeKpi.defaults;

  List<HomeKpi> get homeKpis => isDemo ? _demoHomeKpis : HomeKpi.restore(sessions.homeKpiOrder);

  Future<void> setHomeKpis(List<HomeKpi> order) async {
    if (order.length != HomeKpi.defaults.length || order.toSet().length != order.length) return;
    if (isDemo) {
      _demoHomeKpis = List.unmodifiable(order);
      notifyListeners();
      return;
    }
    final write = sessions.setHomeKpiOrder(order.map((kpi) => kpi.name).toList());
    notifyListeners();
    await write;
  }

  SubscriptionInfo get subscription {
    if (isDemo || (useOwnerFixtures && ownerSource == null)) {
      return SampleFixtures.subscriptionPreset(cloudPlanKind);
    }
    final ds = _ownerSession.dataset;
    return SubscriptionInfo.fromCloud(ds.subscriptionFields, clock.now(),
        proofState: ownerHeartbeat?.proofState ?? ds.paymentProofState);
  }

  void startOwnerSession({bool requireLock = false}) {
    _sessionMode = SessionMode.owner;
    isLocked = requireLock && isPinConfigured;
    notifyListeners();
  }

  void startDemo() {
    _demoHomeKpis = HomeKpi.defaults;
    _demoSession = WorkspaceSessionState(
      dataset: SampleFixtures.buildDemoWorkspace(),
      cachedDocsMb: 4.2,
    );
    _sessionMode = SessionMode.demo;
    isLocked = false;
    notifyListeners();
  }

  void exitDemo() {
    _demoSession = WorkspaceSessionState(
      dataset: SampleFixtures.buildDemoWorkspace(),
      cachedDocsMb: 4.2,
    );
    _sessionMode = SessionMode.signedOut;
    isLocked = false;
    notifyListeners();
  }

  void signOut() {
    _sessionMode = SessionMode.signedOut;
    isLocked = false;
    pinError = null;
    pairingStatus = PairingStatus.idle;
    notifyListeners();
  }

  SignInResult signIn(String rawEmail, String password) {
    if (!useOwnerFixtures) return SignInResult.invalidCredentials;
    final email = rawEmail.trim().toLowerCase();
    if (syncScenario == SyncScenario.offlineNoCache ||
        syncScenario == SyncScenario.offlineCached ||
        email == SampleFixtures.offlineEmail) {
      return SignInResult.offline;
    }
    if (password != SampleFixtures.ownerPassword) {
      return SignInResult.invalidCredentials;
    }
    if (email == SampleFixtures.ownerEmail) {
      workspaceScenario = WorkspaceAccessScenario.assignedSingle;
      startOwnerSession(requireLock: isPinConfigured);
      return isPinConfigured
          ? SignInResult.successLocked
          : SignInResult.successNeedsPinSetup;
    }
    if (email == SampleFixtures.unassignedEmail) {
      workspaceScenario = WorkspaceAccessScenario.unassigned;
      notifyListeners();
      return SignInResult.unassigned;
    }
    if (email == SampleFixtures.pendingEmail) {
      pairingStatus = PairingStatus.waiting;
      notifyListeners();
      return SignInResult.pendingDevice;
    }
    return SignInResult.invalidCredentials;
  }

  // Pairing flow (plan Task 2)
  static const unknownCodeText = 'Enter a valid 6-digit pairing code from your branch PC.';
  static const usedOrExpiredText = 'This code was already used or has expired. Make a new code on the PC.';
  static const offlinePairText = 'No internet connection. Connect to pair this phone.';
  static const offlineCheckText = 'No internet connection. Connect and check status again.';
  static const closedText = 'The PC closed pairing without a decision. Make a new code on the PC.';

  /// Asks the PC on [rawCode]. Null when the PC got the request (then 09
  /// waits for Allow / Deny); otherwise the error to show on 03.
  Future<String?> submitPairingCode(String rawCode, {required String phoneName}) async {
    final code = rawCode.trim();
    var name = phoneName.trim();
    if (name.isEmpty) name = _fallbackPhoneName;
    if (name.length > 60) name = name.substring(0, 60);
    pendingPhoneName = name;
    if (!PairingQr.isCode(code)) return _pairingFailed(unknownCodeText);

    // Saved first: if the app dies while the PC decides, the next start
    // picks it up again.
    final pending = PendingPairing(code: code, phoneName: name, askedAt: clock.now());
    await sessions.setPendingPairing(pending);
    final result = await pairing.ask(code, name);
    switch (result) {
      case AskSent(:final ws, :final showroom):
        await sessions.setPendingPairing(pending.withShowroom(ws, showroom));
        pairingShowroom = showroom;
        pairedAt = null;
        pairingStatus = PairingStatus.waiting;
        pairingError = null;
        notifyListeners();
        return null;
      case AskUnknownCode():
        await sessions.setPendingPairing(null);
        return _pairingFailed(unknownCodeText);
      case AskUsedOrExpired():
        await sessions.setPendingPairing(null);
        return _pairingFailed(usedOrExpiredText);
      case AskOffline():
        await sessions.setPendingPairing(null);
        return _pairingFailed(offlinePairText);
      case AskFailed(:final message):
        await sessions.setPendingPairing(null);
        return _pairingFailed(message == UnavailablePairingClient.message
            ? message
            : 'Could not reach the server. Try again.');
    }
  }

  String _pairingFailed(String message) {
    pairingError = message;
    notifyListeners();
    return message;
  }

  /// Reads the PC's decision once. Returns an error to show, or null.
  Future<String?> checkPairingStatus() async {
    final pending = sessions.pendingPairing;
    if (pending == null || pairingStatus != PairingStatus.waiting) return null;
    final d = await pairing.decision(pending.code);
    switch (d) {
      case DecisionWaiting():
        return null;
      case DecisionOffline():
        return offlineCheckText;
      case DecisionPaired(:final ws, :final showroom):
        return _confirmMember(pending.withShowroom(ws, showroom), onMissing: PairingStatus.waiting);
      case DecisionDenied():
        await sessions.setPendingPairing(null);
        _setPairing(PairingStatus.denied);
        return null;
      case DecisionClosed():
        // The PC may have allowed it and cleaned up the code since.
        if (pending.ws != null) return _confirmMember(pending, onMissing: PairingStatus.closed);
        await sessions.setPendingPairing(null);
        _setPairing(PairingStatus.closed);
        return null;
    }
  }

  /// The member doc decides: active saves the session before Approved shows.
  Future<String?> _confirmMember(PendingPairing pending, {required PairingStatus onMissing}) async {
    final m = await pairing.member(pending.ws!);
    switch (m) {
      case MemberActive(pairedAt: final at):
        final saved =
            SavedSession(ws: pending.ws!, showroom: pending.showroom ?? '', phoneName: pending.phoneName);
        await sessions.setSession(saved);
        await sessions.setPendingPairing(null);
        _useSession(saved);
        pairedAt = at;
        _setPairing(PairingStatus.approved);
        return null;
      case MemberRevoked():
        await sessions.setPendingPairing(null);
        _setPairing(PairingStatus.revoked);
        return null;
      case MemberMissing():
        if (onMissing != PairingStatus.waiting) {
          await sessions.setPendingPairing(null);
          _setPairing(onMissing);
        }
        return null;
      case MemberOffline():
        return offlineCheckText;
    }
  }

  void _setPairing(PairingStatus status) {
    pairingStatus = status;
    pairingError = null;
    notifyListeners();
  }

  /// Enter New Pairing Code: forget the old request.
  Future<void> startNewPairing() async {
    await sessions.setPendingPairing(null);
    pairingShowroom = null;
    pairedAt = null;
    _setPairing(PairingStatus.idle);
  }

  /// 01 Splash, before anything else: a saved session or a pairing the app
  /// was closed during. Returns the route to open, or null for the usual start.
  Future<String?> resumeAtStart() async {
    final paired = sessions.pendingRelease != null || sessions.pendingPairing != null || sessions.session != null;
    if (paired && !firebaseReady) {
      // Splash shows "Startup check failed" with Retry; nothing is wiped.
      throw StateError('Firebase did not start');
    }
    // 1. A release still owed to the PC (M8).
    if (sessions.pendingRelease != null) {
      await releaseSlot.resume();
      return SpRoutes.welcome;
    }
    // 2. A pairing the app was closed during (Task 2).
    final pending = sessions.pendingPairing;
    if (pending != null) {
      pendingPhoneName = pending.phoneName;
      pairingShowroom = pending.showroom;
      pairingStatus = PairingStatus.waiting;
      if (pending.ws != null) {
        final m = await pairing.member(pending.ws!);
        switch (m) {
          case MemberActive(pairedAt: final at):
            final saved =
                SavedSession(ws: pending.ws!, showroom: pending.showroom ?? '', phoneName: pending.phoneName);
            await sessions.setSession(saved);
            await sessions.setPendingPairing(null);
            _useSession(saved);
            pairedAt = at;
            pairingStatus = PairingStatus.approved;
            isPinConfigured = await pin.isSet;
            await loadOwnerFromSource();
            startOwnerSession(requireLock: isPinConfigured);
            return _startRoute();
          case MemberRevoked():
            await sessions.setPendingPairing(null);
            pairingStatus = PairingStatus.revoked;
          case MemberMissing() || MemberOffline():
            break; // 09 polls the code
        }
      }
      notifyListeners();
      return SpRoutes.deviceAccess;
    }
    // 3. No paired showroom: the usual start.
    final s = sessions.session;
    if (s == null) return null;
    // 4. A paired showroom: still a member? (skipped offline)
    _useSession(s);
    isPinConfigured = await pin.isSet;
    autoLockEnabled = sessions.autoLock;
    final m = await pairing.member(s.ws);
    if (m is MemberRevoked) {
      await LocalWipe.all(end: WipeEnd.removed);
      return alreadyRouted;
    }
    if (m is MemberMissing) {
      await LocalWipe.all(end: WipeEnd.deleted);
      return alreadyRouted;
    }
    await loadOwnerFromSource();
    startOwnerSession(requireLock: isPinConfigured);
    return _startRoute();
  }

  /// The PIN when set; Home (or 08) when the owner skipped it; else setup.
  String _startRoute() => isPinConfigured
      ? SpRoutes.appLock
      : sessions.pinSkipped
          ? ownerHomeRoute
          : SpRoutes.appLockSetup;

  /// Skip on App Lock setup: the PIN is optional (owner, 2026-12-08).
  Future<void> skipPin() async {
    await sessions.setPinSkipped(true);
    startOwnerSession(requireLock: false);
  }

  // App Lock
  /// Saves the PIN (as a hash). The fields change at once; the save runs on.
  Future<void> configurePin(String newPin, {bool biometrics = false, bool autoLock = true}) {
    isPinConfigured = true;
    biometricsEnabled = biometrics;
    autoLockEnabled = autoLock;
    isLocked = false;
    pinError = null;
    _wrongPins = 0;
    notifyListeners();
    final saving = Future.wait([pin.save(newPin), sessions.setAutoLock(autoLock), sessions.setPinSkipped(false)]);
    _pinSaving = saving;
    return saving;
  }

  Future<bool> unlockWithPin(String attempt) async {
    if (pinWaiting) return false;
    await _pinSaving;
    final ok = await pin.verify(attempt);
    if (ok) {
      isLocked = false;
      pinError = null;
      _wrongPins = 0;
      notifyListeners();
      unawaited(autoRefresh.check());
      return true;
    }
    _wrongPins++;
    if (_wrongPins >= 5) {
      pinWaiting = true;
      var left = pinWait.inSeconds;
      pinError = _waitText(left);
      _pinWaitTimer?.cancel();
      // A countdown the owner can see, one second at a time.
      _pinWaitTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        left--;
        if (left <= 0) {
          t.cancel();
          pinWaiting = false;
          _wrongPins = 0;
          pinError = null;
        } else {
          pinError = _waitText(left);
        }
        notifyListeners();
      });
    } else {
      pinError = 'Incorrect PIN. Try again.';
    }
    notifyListeners();
    return false;
  }

  void unlockWithBiometrics() {
    if (!biometricsEnabled) return;
    isLocked = false;
    pinError = null;
    notifyListeners();
  }

  void handleAppPaused() {
    _pausedAt ??= _uptime();
    autoRefresh.stop();
  }

  /// Locks when the app was away for a minute or more.
  void handleAppResumed() {
    final pausedAt = _pausedAt;
    _pausedAt = null;
    final away = pausedAt == null ? autoLockAfter : _uptime() - pausedAt;
    if (isOwner && isPinConfigured && autoLockEnabled && away >= autoLockAfter) {
      isLocked = true;
      pinError = null;
      notifyListeners();
    }
    autoRefresh.start();
    unawaited(autoRefresh.check());
  }

  void resetPinAndSignOut() {
    unawaited(pin.clear());
    isPinConfigured = false;
    signOut();
  }

  void updateLockPreferences({bool? biometrics, bool? autoLock}) {
    if (biometrics != null) {
      biometricsEnabled = biometrics;
    }
    if (autoLock != null) {
      autoLockEnabled = autoLock;
      unawaited(sessions.setAutoLock(autoLock));
    }
    notifyListeners();
  }

  void lockNow() {
    if (isOwner && isPinConfigured) {
      isLocked = true;
      pinError = null;
      notifyListeners();
    }
  }

  // Tab, Filters, Alerts
  void setTabIndex(int index) {
    if (currentWorkspace.activeTabIndex == index) return;
    currentWorkspace.activeTabIndex = index;
    notifyListeners();
  }

  void setStockSearchQuery(String query) {
    currentWorkspace.stockQuery = query;
    notifyListeners();
  }

  void setStockStatusFilter(StockStatusFilter filter) {
    currentWorkspace.stockStatusFilter = filter;
    notifyListeners();
  }

  void setStockConditionFilter(StockConditionFilter filter) {
    currentWorkspace.stockConditionFilter = filter;
    notifyListeners();
  }

  void clearStockFilters() {
    currentWorkspace.stockQuery = '';
    currentWorkspace.stockStatusFilter = StockStatusFilter.all;
    currentWorkspace.stockConditionFilter = StockConditionFilter.all;
    notifyListeners();
  }

  void setInstallmentFilter(InstallmentFilter filter) {
    currentWorkspace.installmentFilter = filter;
    notifyListeners();
  }

  void setCustomersQuery(String query) {
    currentWorkspace.customersQuery = query;
    notifyListeners();
  }

  void setReportRange(ReportRangeFilter range) {
    currentWorkspace.reportRange = range;
    notifyListeners();
  }

  void setSelectedReportSection(ReportSectionKind section) {
    currentWorkspace.selectedReportSection = section;
    notifyListeners();
  }

  void toggleReportsTabularMode() {
    currentWorkspace.reportsTabularMode = !currentWorkspace.reportsTabularMode;
    notifyListeners();
  }

  void markAlertRead(String id) {
    currentWorkspace.readAlertIds.add(id);
    _saveAlertReads();
    notifyListeners();
  }

  void toggleAlertRead(String id) {
    if (currentWorkspace.readAlertIds.contains(id)) {
      currentWorkspace.readAlertIds.remove(id);
    } else {
      currentWorkspace.readAlertIds.add(id);
    }
    _saveAlertReads();
    notifyListeners();
  }

  void markAllAlertsRead() {
    for (final a in currentWorkspace.alerts) {
      currentWorkspace.readAlertIds.add(a.id);
    }
    _saveAlertReads();
    notifyListeners();
  }

  void _saveAlertReads() {
    final session = savedSession;
    if (!isDemo && session != null) {
      unawaited(sessions.setReadAlerts(session.ws, currentWorkspace.readAlertIds));
    }
  }

  void _refreshAlerts() {
    if (ownerSource == null || !ownerHasCopy) return;
    final ds = _ownerSession.dataset;
    _ownerSession.updateSnapshot(ds.copyWith(alerts: AlertBuilder.build(
      ds, syncScenario, clock.now(), heartbeat: ownerHeartbeat, subscription: subscription,
    )));
  }

  void _scheduleReminders() {
    final service = reminders;
    if (service == null || !_ownerSession.dueEmiAlertsEnabled || !ownerHasCopy) return;
    final dates = EmiReminder.forDataset(_ownerSession.dataset, DateTime.now());
    unawaited(service.replace(dates).catchError((Object error) {
      debugPrint('Could not schedule EMI reminders: $error');
    }));
  }

  Future<bool> setDueEmiAlertsEnabled(bool enabled) async {
    final session = savedSession;
    final workspace = currentWorkspace;
    final service = isDemo ? null : reminders;
    final generation = LocalWipe.generation;
    if (enabled && service != null) {
      try {
        if (!await service.requestPermission()) return false;
      } catch (_) {
        return false;
      }
    }
    if (generation != LocalWipe.generation || workspace != currentWorkspace) return false;
    workspace.dueEmiAlertsEnabled = enabled;
    if (!isDemo && session != null) await sessions.setDueEmiAlerts(session.ws, enabled);
    if (generation != LocalWipe.generation) return false;
    notifyListeners();
    if (enabled) {
      _scheduleReminders();
    } else if (service != null) {
      await service.replace(const []);
    }
    return true;
  }

  Future<void> pullToRefresh() async {
    if (isRefreshing) return;
    if (isOwner && ownerSource != null) {
      isRefreshing = true;
      notifyListeners();
      try {
        await refreshOwner();
      } finally {
        isRefreshing = false;
        notifyListeners();
      }
      return;
    }
    final startingScenario = syncScenario;
    final workspace = currentWorkspace;
    final session = sessionMode;
    isRefreshing = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    isRefreshing = false;
    if (!isOnlineCopyDeleted &&
        sessionMode == session &&
        identical(currentWorkspace, workspace) &&
        syncScenario == startingScenario) {
      if (startingScenario == SyncScenario.errorRetry) {
        syncScenario = SyncScenario.synced;
      }
      if (syncScenario == SyncScenario.synced) {
        workspace.lastUpdated = workspace.dataset.clock.now();
      }
    }
    notifyListeners();
  }

  Future<void> measureCachedDocuments() async {
    if (isDemo || (pdfDir == null && sharedPdfDir == null)) return;
    final ws = currentWorkspace;
    final generation = LocalWipe.generation;
    var bytes = 0;
    try {
      for (final directory in [pdfDir, sharedPdfDir].nonNulls) {
        if (!await directory.exists()) continue;
        await for (final entry in directory.list(followLinks: false)) {
          if (entry is File) bytes += await entry.length();
        }
      }
    } on FileSystemException {
      return;
    }
    if (generation == LocalWipe.generation && ws == currentWorkspace) {
      ws.cachedDocsMb = bytes / (1024 * 1024);
      notifyListeners();
    }
  }

  Future<void> clearCachedDocuments() async {
    if (!isDemo) {
      for (final directory in [pdfDir, sharedPdfDir].nonNulls) {
        await _deletePdfDirectory(directory);
      }
    }
    currentWorkspace.cachedDocsMb = 0;
    notifyListeners();
  }

  static Future<void> _deletePdfDirectory(Directory directory) async {
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  Future<void> requestAccountDeletion() async {
    currentWorkspace.deletionState = DeletionRequestState.submitting;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (simulateDeletionFailure) {
      currentWorkspace.deletionState = DeletionRequestState.failed;
    } else {
      currentWorkspace.deletionState = DeletionRequestState.submitted;
    }
    notifyListeners();
  }

  void saveMockPdf(String locationLabel) {
    if (simulatePdfSaveFailure) {
      pdfSaveState = MockPdfSaveState.failed;
      lastSavedPdfLocation = null;
    } else {
      pdfSaveState = MockPdfSaveState.saved;
      lastSavedPdfLocation = locationLabel;
    }
    notifyListeners();
  }

  void cancelMockPdfSave() {
    pdfSaveState = MockPdfSaveState.cancelled;
    notifyListeners();
  }

  void resetMockPdfSave() {
    pdfSaveState = MockPdfSaveState.idle;
    lastSavedPdfLocation = null;
    notifyListeners();
  }

  // Scenario setters for widget tests.
  void setStartupScenario(StartupScenario value) {
    startupScenario = value;
    if (value == StartupScenario.returningLocked && !isPinConfigured) {
      isPinConfigured = true;
      _pinSaving = pin.save(SampleFixtures.defaultReturningPin);
    }
    notifyListeners();
  }

  void setSyncScenario(SyncScenario value) {
    syncScenario = value;
    notifyListeners();
  }

  void setCloudPlanKind(CloudPlanKind value) {
    cloudPlanKind = value;
    notifyListeners();
  }

  void setWorkspaceScenario(WorkspaceAccessScenario value) {
    workspaceScenario = value;
    if (value == WorkspaceAccessScenario.revoked && isOwner) {
      _sessionMode = SessionMode.signedOut;
      isLocked = false;
    }
    notifyListeners();
  }

  void setPairingStatus(PairingStatus value) {
    pairingStatus = value;
    if (value == PairingStatus.revoked && isOwner) {
      _sessionMode = SessionMode.signedOut;
      isLocked = false;
    }
    notifyListeners();
  }

  void setSimulatePdfSaveFailure(bool value) {
    simulatePdfSaveFailure = value;
    notifyListeners();
  }

  void setSimulateDeletionFailure(bool value) {
    simulateDeletionFailure = value;
    notifyListeners();
  }

  void setSimulateEmptyAlerts(bool value) {
    simulateEmptyAlerts = value;
    notifyListeners();
  }

  void resetOwnerWorkspace() {
    _ownerSession = _initialOwnerSession(useOwnerFixtures, clock);
    notifyListeners();
  }

  static WorkspaceSessionState _initialOwnerSession(bool useFixtures, AppClock clock) =>
      WorkspaceSessionState(
        dataset: useFixtures
            ? SampleFixtures.buildOwnerWorkspace().withClock(clock)
            : RecordMapper.toDataset(const [], workspace: '', heartbeat: const Heartbeat(), clock: clock),
        cachedDocsMb: useFixtures ? 12.4 : 0,
      );
}
// Authored by: Moazzam Samoo
