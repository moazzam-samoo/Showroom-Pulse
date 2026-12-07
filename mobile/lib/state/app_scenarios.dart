enum SessionMode { signedOut, owner, demo }

enum StartupScenario {
  firstLaunch,
  returningLocked,
  pendingDevice,
  startupError,
}

enum PairingStatus { idle, waiting, approved, denied, revoked, closed }

enum SyncScenario {
  synced,
  offlineCached,
  offlineNoCache,
  staleOverOneDay,
  cloudTurnedOff,
  onlineCopyDeleted,
  loading,
  errorRetry,
}

enum WorkspaceAccessScenario {
  assignedSingle,
  unassigned,
  offlineCached,
  offlineNoCache,
  revoked,
}

enum DeletionRequestState { idle, submitting, submitted, failed }

enum MockPdfSaveState { idle, saved, cancelled, failed }

enum StockStatusFilter { all, available, installment, sold }

enum StockConditionFilter { all, newBike, usedBike }

enum InstallmentFilter { today, overdue, thisWeek, all }

enum ReportRangeFilter { today, thisWeek, thisMonth, allTime }

enum ReportSectionKind { salesAndProfit, outstandingEmis, stockValuation, taxSummary }
// Authored by: Moazzam Samoo
