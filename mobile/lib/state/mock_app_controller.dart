import 'package:flutter/foundation.dart';

import '../core/navigation/sp_routes.dart';
import '../data/app_clock.dart';
import '../data/cloud/pairing_client.dart';
import '../data/fixtures/sample_fixtures.dart';
import '../data/fixtures/sample_pairing_client.dart';
import '../data/session_store.dart';
import '../features/entry/qr_scanner.dart';
import '../data/models/subscription_info.dart';
import '../data/workspace_source.dart';
import 'app_scenarios.dart';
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
    WorkspaceSource? owner,
    AppClock? clock,
    PairingClient? pairing,
    SessionStore? sessions,
    Future<String?> Function()? deviceModel,
    this.qrScanner = const SampleQrScanner(),
  })  : clock = clock ?? AppClock.fixture,
        ownerSource = owner,
        sessions = sessions ?? SessionStore.memory(),
        _deviceModel = deviceModel,
        _ownerSession = WorkspaceSessionState(
          dataset: SampleFixtures.buildOwnerWorkspace()
              .withClock(clock ?? AppClock.fixture),
          cachedDocsMb: 12.4,
        ),
        _demoSession = WorkspaceSessionState(
          dataset: SampleFixtures.buildDemoWorkspace(),
          cachedDocsMb: 4.2,
        ) {
    this.pairing = pairing ?? SamplePairingClient(isOffline: () => _offline);
  }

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
    return SampleFixtures.defaultPhoneName;
  }

  /// False when Firebase did not start; the owner flows (Tasks 2–3) then
  /// show "Unable to verify access". Demo never needs it.
  final bool firebaseReady;

  /// "Now" for the owner session (Pakistan time; fixed in tests and previews).
  final AppClock clock;

  /// Where the owner's showroom comes from. Null: the sample data (tests,
  /// previews) until Tasks 2–4 wire the cloud source.
  final WorkspaceSource? ownerSource;

  /// Shows the owner source's last complete copy, if it has one.
  Future<void> loadOwnerFromSource() async {
    final dataset = await ownerSource?.cached();
    if (dataset == null) return;
    _ownerSession = WorkspaceSessionState(
      dataset: dataset.withClock(clock),
      cachedDocsMb: _ownerSession.cachedDocsMb,
    );
    notifyListeners();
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
  String pendingPhoneName = SampleFixtures.defaultPhoneName;
  String? pairingError;

  /// The showroom named on the code (09 Showroom row).
  String? pairingShowroom;

  /// When the PC allowed this phone (the member doc's `pairedAt`).
  DateTime? pairedAt;

  bool isPinConfigured = false;
  bool isLocked = false;
  String? _configuredPin;
  bool biometricsEnabled = true;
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
      (!isDemo && cloudPlanKind == CloudPlanKind.deleted);

  WorkspaceSessionState get currentWorkspace =>
      isDemo ? _demoSession : _ownerSession;

  SubscriptionInfo get subscription =>
      SampleFixtures.subscriptionPreset(cloudPlanKind);

  void startOwnerSession({bool requireLock = false}) {
    _sessionMode = SessionMode.owner;
    isLocked = requireLock && isPinConfigured;
    notifyListeners();
  }

  void startDemo() {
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
    if (name.isEmpty) name = SampleFixtures.defaultPhoneName;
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
        await sessions.setSession(
            SavedSession(ws: pending.ws!, showroom: pending.showroom ?? '', phoneName: pending.phoneName));
        await sessions.setPendingPairing(null);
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
    if (sessions.session != null && !isPinConfigured) {
      startOwnerSession();
      return SpRoutes.appLockSetup;
    }
    final pending = sessions.pendingPairing;
    if (pending == null) return null;
    pendingPhoneName = pending.phoneName;
    pairingShowroom = pending.showroom;
    pairingStatus = PairingStatus.waiting;
    if (pending.ws != null) {
      final m = await pairing.member(pending.ws!);
      switch (m) {
        case MemberActive(pairedAt: final at):
          await sessions.setSession(
              SavedSession(ws: pending.ws!, showroom: pending.showroom ?? '', phoneName: pending.phoneName));
          await sessions.setPendingPairing(null);
          pairedAt = at;
          pairingStatus = PairingStatus.approved;
          startOwnerSession();
          return SpRoutes.appLockSetup;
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

  // App Lock
  void configurePin(String pin, {bool biometrics = true, bool autoLock = true}) {
    _configuredPin = pin;
    isPinConfigured = true;
    biometricsEnabled = biometrics;
    autoLockEnabled = autoLock;
    isLocked = false;
    pinError = null;
    notifyListeners();
  }

  bool unlockWithPin(String attempt) {
    final expected = _configuredPin ?? SampleFixtures.defaultReturningPin;
    if (attempt == expected) {
      isLocked = false;
      pinError = null;
      notifyListeners();
      return true;
    }
    pinError = 'Incorrect PIN. Try again.';
    notifyListeners();
    return false;
  }

  void unlockWithBiometrics() {
    if (!biometricsEnabled) return;
    isLocked = false;
    pinError = null;
    notifyListeners();
  }

  void handleAppResumed() {
    if (isOwner && isPinConfigured && autoLockEnabled) {
      isLocked = true;
      pinError = null;
      notifyListeners();
    }
  }

  void resetPinAndSignOut() {
    _configuredPin = null;
    isPinConfigured = false;
    signOut();
  }

  void updateLockPreferences({bool? biometrics, bool? autoLock}) {
    if (biometrics != null) {
      biometricsEnabled = biometrics;
    }
    if (autoLock != null) {
      autoLockEnabled = autoLock;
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
    notifyListeners();
  }

  void toggleAlertRead(String id) {
    if (currentWorkspace.readAlertIds.contains(id)) {
      currentWorkspace.readAlertIds.remove(id);
    } else {
      currentWorkspace.readAlertIds.add(id);
    }
    notifyListeners();
  }

  void markAllAlertsRead() {
    for (final a in currentWorkspace.alerts) {
      currentWorkspace.readAlertIds.add(a.id);
    }
    notifyListeners();
  }

  void setDueEmiAlertsEnabled(bool enabled) {
    currentWorkspace.dueEmiAlertsEnabled = enabled;
    notifyListeners();
  }

  Future<void> pullToRefresh() async {
    if (isRefreshing) return;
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

  void clearCachedDocuments() {
    currentWorkspace.cachedDocsMb = 0;
    notifyListeners();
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
    if (value == StartupScenario.returningLocked) {
      isPinConfigured = true;
      _configuredPin ??= SampleFixtures.defaultReturningPin;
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
    _ownerSession = WorkspaceSessionState(
      dataset: SampleFixtures.buildOwnerWorkspace(),
      cachedDocsMb: 12.4,
    );
    notifyListeners();
  }
}
// Authored by: Moazzam Samoo
