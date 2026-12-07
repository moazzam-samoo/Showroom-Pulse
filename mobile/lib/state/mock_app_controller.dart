import 'package:flutter/foundation.dart';

import '../data/app_clock.dart';
import '../data/fixtures/sample_fixtures.dart';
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
  })  : clock = clock ?? AppClock.fixture,
        ownerSource = owner,
        _ownerSession = WorkspaceSessionState(
          dataset: SampleFixtures.buildOwnerWorkspace()
              .withClock(clock ?? AppClock.fixture),
          cachedDocsMb: 12.4,
        ),
        _demoSession = WorkspaceSessionState(
          dataset: SampleFixtures.buildDemoWorkspace(),
          cachedDocsMb: 4.2,
        );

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
  bool _willDenyPendingPairing = false;
  String pendingPhoneName = SampleFixtures.defaultPhoneName;
  String? pairingError;
  final Set<String> usedPairingCodes = <String>{};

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
    _willDenyPendingPairing = false;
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
      _willDenyPendingPairing = false;
      notifyListeners();
      return SignInResult.pendingDevice;
    }
    return SignInResult.invalidCredentials;
  }

  // Pairing flow
  String? submitPairingCode(String rawCode, {required String phoneName}) {
    final cleanPhone = phoneName.trim().isEmpty
        ? SampleFixtures.defaultPhoneName
        : phoneName.trim();
    pendingPhoneName = cleanPhone;

    if (syncScenario == SyncScenario.offlineNoCache ||
        syncScenario == SyncScenario.offlineCached) {
      pairingError = 'No internet connection. Connect to pair this phone.';
      notifyListeners();
      return pairingError;
    }

    final outcome = SampleFixtures.classifyPairingCode(
      rawCode,
      usedCodes: usedPairingCodes,
    );
    switch (outcome) {
      case PairingCodeOutcome.valid:
        usedPairingCodes.add(rawCode.trim());
        pairingStatus = PairingStatus.waiting;
        _willDenyPendingPairing = false;
        pairingError = null;
        notifyListeners();
        return null;
      case PairingCodeOutcome.willDeny:
        usedPairingCodes.add(rawCode.trim());
        pairingStatus = PairingStatus.waiting;
        _willDenyPendingPairing = true;
        pairingError = null;
        notifyListeners();
        return null;
      case PairingCodeOutcome.expired:
        pairingError = 'This pairing code has expired. Generate a new code on the PC.';
      case PairingCodeOutcome.alreadyUsed:
        pairingError = 'This code was already used. Generate a new code on the PC.';
      case PairingCodeOutcome.phoneLimitReached:
        pairingError = 'All phones on your plan are in use. Remove one on the PC.';
      case PairingCodeOutcome.invalid:
        pairingError = 'Enter a valid 6-digit pairing code from your branch PC.';
    }
    notifyListeners();
    return pairingError;
  }

  void checkPairingStatus() {
    if (pairingStatus == PairingStatus.waiting) {
      pairingStatus = _willDenyPendingPairing
          ? PairingStatus.denied
          : PairingStatus.approved;
    }
    notifyListeners();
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
