import '../data/fixtures/fixture_ledger_builder.dart';
import '../data/models/alert_record.dart';
import '../data/models/bike_record.dart';
import '../data/models/contract_record.dart';
import '../data/models/customer_record.dart';
import '../data/models/investment_record.dart';
import '../data/models/payment_record.dart';
import '../data/models/sale_record.dart';
import '../data/models/tax_record.dart';
import 'app_scenarios.dart';

class WorkspaceSessionState {
  WorkspaceSessionState({
    required WorkspaceDataset dataset,
    required this.cachedDocsMb,
    Set<String>? readAlertIds,
  })  : _dataset = dataset,
        readAlertIds = readAlertIds ?? <String>{'alert-sync-earlier'},
        lastUpdated = dataset.lastSyncedAt;

  WorkspaceDataset _dataset;
  WorkspaceDataset get dataset => _dataset;
  final Set<String> readAlertIds;

  void updateSnapshot(WorkspaceDataset dataset) {
    _dataset = dataset;
    lastUpdated = dataset.lastSyncedAt;
  }

  int activeTabIndex = 0;
  DateTime lastUpdated;
  double cachedDocsMb;
  bool dueEmiAlertsEnabled = true;

  String stockQuery = '';
  StockStatusFilter stockStatusFilter = StockStatusFilter.all;
  StockConditionFilter stockConditionFilter = StockConditionFilter.all;

  InstallmentFilter installmentFilter = InstallmentFilter.today;

  String customersQuery = '';

  ReportRangeFilter reportRange = ReportRangeFilter.thisMonth;
  ReportSectionKind selectedReportSection = ReportSectionKind.salesAndProfit;
  bool reportsTabularMode = false;

  DeletionRequestState deletionState = DeletionRequestState.idle;

  String get showroomName => dataset.showroomName;
  String get branchName => dataset.branchName;
  String get ownerName => dataset.ownerName;

  List<AlertRecord> get alerts => dataset.alerts;
  List<BikeRecord> get bikes => dataset.bikes;
  List<CustomerRecord> get customers => dataset.customers;
  List<ContractRecord> get contracts => dataset.contracts;
  List<PaymentRecord> get payments => dataset.payments;
  List<SaleRecord> get sales => dataset.sales;
  List<PoolSummary> get poolSummaries => dataset.poolSummaries;
  List<TaxReceiptRecord> get taxReceipts => dataset.taxReceipts;
  List<TaxRemittanceRecord> get taxRemittances => dataset.taxRemittances;

  bool isAlertRead(String id) => readAlertIds.contains(id);

  int get unreadAlertCount =>
      alerts.where((a) => !readAlertIds.contains(a.id)).length;
}
// Authored by: Moazzam Samoo
