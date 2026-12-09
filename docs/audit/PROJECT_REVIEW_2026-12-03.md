# Showroom Pulse project review

Reviewed on 3 December 2026 against `appBugsFixes` at `edf616b` and the existing Customers worktree changes. Package and installer version 1.0.5. Showroom Pulse is a Windows desktop ERP for motorcycle stock, sales, installments, and showroom capital. Its feature structure suits the current application. The highest-impact issues are cash and payment validations outside write transactions, and backup restore switching the database before the media switch can succeed.

## Scope

The file inventory covers 273 tracked files plus the existing untracked Customers widget test. Application source comprises 170 authored Dart files with 49,494 lines and 12 generated Isar files with 25,139 lines. The inventory includes tests, documentation, assets, dependency configuration, the Windows runner, and the Inno Setup script. Local Firebase configuration and the redistributable were checked for their presence and build role. Build caches, Git internals, IDE state, and downloaded dependencies were excluded. The file index describes each project file. The deepest source checks focused on startup, transactions, persistence, and recovery. Three isolated tests used disposable Isar databases.

## Architecture and startup

The code uses feature folders with GetX views, controllers, and route bindings. Controllers call services and repositories, which work directly with Isar collections. `core` supplies the theme and widgets, app lifecycle, validation and formatting, device licensing, filesystem access, backup, notifications, and export services. `data/models` owns the persisted schema. GetX serves both as a reactive UI mechanism and as a service locator. Several controllers register other controllers or reach across features directly. Some database writes live in presentation code.

```mermaid
flowchart LR
  W[Windows runner] --> M[Flutter entry point]
  M --> L[Device license gate]
  L --> S[Splash and service initialization]
  L --> F[Firestore device status]
  S --> V[GetX routes and feature views]
  V --> C[Controllers and reactive state]
  C --> R[Services and repositories]
  R --> I[(Local Isar database)]
  R --> D[Local media and exports]
```

`main.dart` initializes Firebase and desktop plugins, configures the window and single-instance handling, and opens `LicenseGateApp`. The license gate reads a Windows motherboard UUID and verifies Firestore status when reachable. SharedPreferences stores the last device-bound decision for offline reuse. The splash initializes the data root, applies any staged checkpoint, opens Isar, repairs older media and bike data, and links eligible legacy expense rows. It then loads settings and theme, creates due checkpoints, initializes login and walkthrough state, and starts notifications. Window and tray exits use a shared shutdown path that closes Isar. [Entry point](../../lib/main.dart) · [Service bootstrap](../../lib/app/core/bindings/initial_binding.dart) · [Licensing](../../lib/app/core/license/device_license.dart)

## Feature map

| Feature | Responsibility and flow |
| --- | --- |
| Auth | Local users, device-local saved sessions, password changes, lockout, and legacy hash upgrade. [AuthService](../../lib/app/features/auth/data/auth_service.dart) |
| Dashboard | Aggregates sales, capital, stock, upcoming contracts, and paper reminders. [DashboardController](../../lib/app/features/dashboard/presentation/controllers/dashboard_controller.dart) |
| Procurement | Supplier records, purchase batches, invoice images, linked stock and allocation of purchase funding. [SupplierController](../../lib/app/features/procurement/presentation/controllers/supplier_controller.dart) · [SupplierService](../../lib/app/features/procurement/domain/supplier_service.dart) |
| Inventory | Individual stock, new and used bike data, purchase and cash prices, document tracking and status filters. [InventoryController](../../lib/app/features/inventory/presentation/controllers/inventory_controller.dart) · [InventoryService](../../lib/app/features/inventory/domain/inventory_service.dart) |
| Sales | Bike and customer selection, optional witnesses, cash or installment terms, paper promises, invoice and reversal. [NewSaleController](../../lib/app/features/sales/presentation/controllers/new_sale_controller.dart) · [Sale reversal](../../lib/app/features/sales/domain/sale_reversal.dart) |
| Installments | Due dates, arrears, payment collection, discounts, waivers, and reconciliation with payment records. [InstallmentRepository](../../lib/app/features/installments/data/repositories/installment_repository.dart) · [InstallmentSchedule](../../lib/app/core/utils/installment_schedule.dart) |
| Customers | Profiles, purchase history, contracts, outstanding balances, and PDF/ZIP exports. [CustomerRepository](../../lib/app/features/customers/data/repositories/customer_repository.dart) · [CustomerExportService](../../lib/app/core/services/customer_export_service.dart) |
| Investment | Capital injections, four funding pools, withdrawals, advances, returns, profit and historical reconciliation. [InvestmentService](../../lib/app/features/investment/domain/investment_service.dart) |
| Reports | Revenue and profit trends, stock distribution, expenses and report PDFs. Expenses written through `ExpenseService` affect both expenses and the cash ledger. [ReportsRepository](../../lib/app/features/reports/data/repositories/reports_repository.dart) · [ExpenseService](../../lib/app/features/reports/domain/expense_service.dart) |
| Settings | Profile, theme, defaults, bike lists, credentials, exports, database backup and checkpoints. [SettingsController](../../lib/app/features/settings/presentation/controllers/settings_controller.dart) |
| Walkthrough | First-launch onboarding and per-feature coach marks. [WalkthroughService](../../lib/app/core/services/walkthrough_service.dart) |

## Data and business rules

- **Models.** The 12 Isar collections cover settings, users, suppliers, purchase batches, bikes, customers, sales, installment contracts, payments, witnesses, expenses and investment entries. Stock links to a purchase batch, which links to a supplier. Sales and contracts reference customers and bikes by ID. The sale links to its installment contract when applicable. Payments and witnesses reference the contract, and cash-sale witnesses use the negative sale ID. Unique indexes protect bike engine and chassis numbers, customer CNICs, and usernames. The UI convention is `Bike.model` for maker and `Bike.brand` for variant. [Schema registration](../../lib/app/core/services/isar_service.dart) · [Bike](../../lib/app/data/models/bike.dart)
- **Sale and reversal.** The sale workflow saves images before the database transaction. The transaction creates or updates the customer, changes bike status, and writes the sale, applicable contract, witnesses, initial payment and revenue. Sale and customer deletion both use the shared reversal helper. [NewSaleController](../../lib/app/features/sales/presentation/controllers/new_sale_controller.dart#L695) · [Sale reversal](../../lib/app/features/sales/domain/sale_reversal.dart)
- **Installment schedule.** The calculator derives markup and financed balance, rounds installment amounts up where the number of months can be preserved, and allows a smaller final installment. The schedule computes the remaining slots from the balance and anchors dates to the original monthly due day, clamped to short months. Down payment starts `totalPaid`. Installment collection derives status from the schedule. [Calculator](../../lib/app/core/utils/installment_calculator.dart) · [Schedule](../../lib/app/core/utils/installment_schedule.dart)
- **Cash and profit.** Cash balances are derived from injections, withdrawals, bike funding, and incoming returns for Personal, Partnership, Other and Loan. The investment ledger recognizes installment profit after recovering bike cost. Reports count profit on cash sales and completed installment contracts, then deduct period expenses for net profit. Reports filter sales with `saleDate`, which can attribute a completed contract's profit to the sale period even if it completes later. [InvestmentService](../../lib/app/features/investment/domain/investment_service.dart#L502) · [ReportsRepository](../../lib/app/features/reports/data/repositories/reports_repository.dart#L25)
- **Storage.** The app uses `Documents/ShowroomPulse`, with a legacy root fallback. Isar is under `Database`, photos and documents under `Media`, and weekly database snapshots under `Checkpoints`. Most records store media filenames. Settings profile and logo retain absolute-path handling. Full backups use ZIP with JSON data and media and can read the legacy Isar-file format. Checkpoints stage a database-only replacement for the next start. [FileService](../../lib/app/core/services/file_service.dart) · [BackupService](../../lib/app/core/services/backup_service.dart) · [CheckpointService](../../lib/app/core/services/checkpoint_service.dart)
- **UI and outputs.** The desktop UI uses light and dark theme tokens, shared fields and dialogs, form focus handling, PKR formatting and chart widgets. Report, statement and customer export services route output through `PdfOutput`. The Windows runner embeds Flutter and registers native plugins. The x64 installer copies the release bundle and includes the Visual C++ runtime. [Theme](../../lib/app/core/theme/app_theme.dart) · [PDF output](../../lib/app/core/services/pdf_output.dart) · [Windows build](../../windows/CMakeLists.txt) · [Installer](../../installer/setup.iss)

## Findings

### High impact

1. **Concurrent expenses can overspend. Reproduced.** With Rs 100,000 in capital, two simultaneous Rs 60,000 expenses both committed and left cash at Rs −20,000. The guard and funding split run before `writeTxn`. The existing test called “several expenses together” awaits the first expense before starting the second. Run the guard, split and writes in one transaction and cover concurrent add and edit. Review the same boundary in purchases and withdrawals. [ExpenseService](../../lib/app/features/reports/domain/expense_service.dart#L59) · [Existing test](../../test/features/reports/expense_service_test.dart#L69)
2. **Concurrent installments can overpay. Reproduced.** Two simultaneous payments of Rs 60 against a Rs 100 balance recorded Rs 120. The balance is checked outside `writeTxn`. Inside the transaction the contract is reread and incremented without another balance check. Validate the fresh contract before creating payment and revenue records. [InstallmentRepository](../../lib/app/features/installments/data/repositories/installment_repository.dart#L147)
3. **A restore failure can leave the replacement database live. Reproduced with an injected exception.** The database switch completes before the media switch. An exception at the start of the media phase returned `false` while the restored database was already open. The database rollback catch only encloses the database copy and reopen. Restore should recover the database and media together and have failure tests before and between the media renames. [BackupService](../../lib/app/core/services/backup_service.dart#L244)
4. **A rejected single-bike add can replace an existing bike's photo or CNIC image. Source-confirmed.** `InventoryController` copies files to engine-number-based destinations before `InventoryService.addBike` checks for a duplicate. If the engine matches an existing bike, the file copy can overwrite its media even though the new row is rejected. Procurement already validates duplicate identifiers before copying. [InventoryController](../../lib/app/features/inventory/presentation/controllers/inventory_controller.dart#L110) · [InventoryService](../../lib/app/features/inventory/domain/inventory_service.dart#L27) · [FileService](../../lib/app/core/services/file_service.dart#L205)
5. **Batch replacement can under-allocate funding. Source-confirmed.** The batch edit guard compares the new total with the old total, but the allocation step adds back funding only from old bikes retained in `bikesToSave`. Replacing a fully funded bike with a same-price bike while free cash is zero can pass the price check and save the replacement with zero pool allocation. Calculate the reclaimed funding from the complete original batch and require the full replacement allocation before commit. [Batch guard](../../lib/app/features/procurement/presentation/controllers/supplier_controller.dart#L414) · [Allocator](../../lib/app/features/procurement/presentation/controllers/supplier_controller.dart#L654)

### Other correctness and design issues

6. **Sale commit trusts the selected bike object.** The sale transaction writes the object held by the picker without rereading its current Isar status. A stale selection can write over newer bike fields or commit a second sale. The normal Windows single-instance flow limits exposure. Enforce availability in the transaction itself. [NewSaleController](../../lib/app/features/sales/presentation/controllers/new_sale_controller.dart#L724)
7. **Cash-sale reversal leaves the initial payment row.** New cash sales create a `Payment` with `contractId = 0` and no stable reference to the sale. Reversal deletes cash witnesses and revenue, but cannot identify that payment. Undo leaves the row in Isar and it is included in backups. Add a sale reference with a legacy-data strategy or make `Sale.receivedAmount` the only persisted source for future cash receipts. [Payment creation](../../lib/app/features/sales/presentation/controllers/new_sale_controller.dart#L895) · [Payment model](../../lib/app/data/models/payment.dart) · [Reversal](../../lib/app/features/sales/domain/sale_reversal.dart#L27)
8. **Sales invoice maker and variant fields are inconsistent.** The new-sale invoice supplies `Bike.brand` as maker and `Bike.model` as variant. Sales history supplies the variant as maker and a combined display name for the second field. The PDF renders the keys as Maker and Horse Power. Use one invoice mapping with the established model field convention. [New sale invoice](../../lib/app/features/sales/presentation/controllers/new_sale_controller.dart#L1345) · [Sales history mapping](../../lib/app/features/sales/domain/sales_service.dart#L162) · [PDF labels](../../lib/app/core/services/report_pdf_service.dart#L1055)
9. **Changing a batch supplier can strand its existing invoice.** The full edit moves the invoice for a date change within the same supplier. It leaves the invoice in the old supplier folder for a supplier change, while preserving its filename in the newly linked batch unless a replacement is provided. [SupplierService](../../lib/app/features/procurement/domain/supplier_service.dart#L279)
10. **Some ledger changes can separate from their originating operation.** Single-bike and batch purchase history rows are written after stock commits and errors are logged. Installment payment revenue depends on `InvestmentService` registration and catches recording exceptions. Move required money records into the respective transaction and make dependency creation explicit. [Inventory purchase](../../lib/app/features/inventory/presentation/controllers/inventory_controller.dart#L201) · [Batch purchase](../../lib/app/features/procurement/presentation/controllers/supplier_controller.dart#L575) · [Payment revenue](../../lib/app/features/installments/data/repositories/installment_repository.dart#L190)
11. **The local account and export formats provide limited confidentiality.** New databases get known default credentials, the current password format uses a single salted SHA-256 calculation, and the lockout counter lives in memory. Backups include readable customer data and media in ordinary ZIP entries. The offline license cache accepts the last matching decision and has no expiration field. For a stronger local trust model, prioritize first-run credential setup, a password KDF with legacy upgrade, and an explicit policy for access to backup files and offline licensing. [AuthService](../../lib/app/features/auth/data/auth_service.dart) · [Backup export](../../lib/app/core/services/backup_service.dart#L48) · [DeviceLicense](../../lib/app/core/license/device_license.dart#L54)
12. **Repeated cross-feature loads are the clearest scalability risk.** `DataRefresher` starts independent async loads without awaiting them. Sales and Customers load broad record sets and assemble related rows through per-record queries. Investment scans capital and stock in aggregate methods called by multiple KPI loaders. Profile with representative data before adding indexes, batching joins or paginating. [DataRefresher](../../lib/app/core/utils/data_refresher.dart) · [Sales reads](../../lib/app/features/sales/domain/sales_service.dart#L20) · [Customer reads](../../lib/app/features/customers/data/repositories/customer_repository.dart#L106) · [Investment aggregation](../../lib/app/features/investment/domain/investment_service.dart#L521)

## Priorities

First address the transaction boundaries for cash, installments, and sale eligibility, plus restore recovery. Then align purchase funding and ledger rows and make photo and invoice updates safe when edits fail. Add integration coverage for new sale through collection, reports, backup, and restore, and regression tests for simultaneous money operations. Existing feature folders, `InstallmentSchedule`, `reverseSaleInTxn`, and `PdfOutput` are suitable places to extend the current design. An app-wide rewrite would add work before it addresses these failures.

## Verification

| Check | Result |
| --- | --- |
| Tracked Flutter tests | **290 passed** in about 62 seconds. |
| Tests with current worktree additions | The run reached 290 passing tests while the existing untracked Customers widget test remained running. The isolated run also did not complete during the audit. Both audit runs were interrupted. The test replaces `FlutterError.onError` and suppresses overflow messages, so a future passing run should be interpreted as coverage for the specific parent-data error. [Widget test](../../test/widgets/customer_history_panel_test.dart) |
| Temporary Isar checks | Three tests reproduced the concurrent expense, concurrent payment, and restore failure behaviors above. They asserted the observed outcomes and were removed after execution. |
| Flutter analyzer | **0 errors, 48 warnings, 314 infos.** All warnings were experimental API calls in generated Isar files. The analyzer exited with status 1. The most common info was `deprecated_member_use` with 279 occurrences. |
| Windows release build | `flutter build windows --release --no-pub` built `tahir_showroom.exe` using the workspace's local Firebase configuration. Firebase's bundled CMake file emitted a deprecation notice. A clean checkout requires local Firebase options for `main.dart`, and installer compilation also needs the ignored VC++ redistributable. [Ignore rules](../../.gitignore) · [Installer inputs](../../installer/setup.iss#L105) |
| Desktop acceptance coverage | Interactive startup with production permissions, live Firestore rules, tray and notification behavior, and Inno Setup compilation were outside these checks. The repository's testing guide lists additional manual workflow coverage. [Testing guide](../testing/TESTING_GUIDE.md#6-known-gaps-no-automated-test-yet) |

## File index

Each project file has one entry. The size column shows text lines or bytes for binary assets. Test entries list representative cases where the test name appears as a string literal. Local ignored configuration and tool artifacts are discussed in the scope above.


### Root configuration and documentation

| File | Size | Role |
| --- | ---: | --- |
| [.gitignore](../../.gitignore) | 81 | Repository ignore rules for build output, local tools and Firebase configuration. |
| [.metadata](../../.metadata) | 30 | Flutter project revision and migration metadata. |
| [AGENTS.md](../../AGENTS.md) | 284 | AGENTS.md — Showroom Pulse (tahir_showroom) |
| [README.md](../../README.md) | 164 | Clone the repository |
| [analysis_options.yaml](../../analysis_options.yaml) | 28 | Flutter analyzer and lint configuration. |
| [devtools_options.yaml](../../devtools_options.yaml) | 3 | DevTools extension configuration. |
| [pubspec.lock](../../pubspec.lock) | 1,098 | Resolved direct and transitive dependency versions. |
| [pubspec.yaml](../../pubspec.yaml) | 83 | Version, Dart constraints, dependencies, and bundled assets. |


### Assets

| File | Size | Role |
| --- | ---: | --- |
| [assets/app_icon.ico](../../assets/app_icon.ico) | 372,526 bytes | Application icon for tray and installer. |
| [assets/app_logo.jpeg](../../assets/app_logo.jpeg) | 15,548 bytes | Bundled showroom logo. |
| [assets/app_logo.svg](../../assets/app_logo.svg) | 50 | Vector Showroom Pulse logo. |
| [assets/imcs_logo.jpg](../../assets/imcs_logo.jpg) | 17,577 bytes | Bundled credits logo. |
| [assets/screenshots/Dashboard.png](../../assets/screenshots/Dashboard.png) | 313,909 bytes | Dashboard reference screenshot, 1919 × 1079. |
| [assets/screenshots/installments.png](../../assets/screenshots/installments.png) | 156,153 bytes | Installments reference screenshot, 1919 × 1079. |
| [assets/screenshots/inventory.png](../../assets/screenshots/inventory.png) | 243,953 bytes | Inventory reference screenshot, 1919 × 1074. |
| [assets/screenshots/reports.png](../../assets/screenshots/reports.png) | 109,213 bytes | Reports reference screenshot, 1919 × 1078. |


### Project documentation

| File | Size | Role |
| --- | ---: | --- |
| [docs/README.md](../../docs/README.md) | 49 | Showroom Pulse: Documentation |
| [docs/architecture/ARCHITECTURE_REVIEW.md](../../docs/architecture/ARCHITECTURE_REVIEW.md) | 333 | Showroom Pulse ERP - Senior Engineering Architecture & Flow Review |
| [docs/architecture/MASTER_IMPLEMENTATION_PLAN.md](../../docs/architecture/MASTER_IMPLEMENTATION_PLAN.md) | 183 | Showroom Pulse ERP - Master Technical Documentation & Implementation Plan |
| [docs/architecture/SOFTWARE_ANALYSIS.md](../../docs/architecture/SOFTWARE_ANALYSIS.md) | 953 | Showroom Pulse — Complete Software Analysis Report |
| [docs/audit/BUG_REPORT.md](../../docs/audit/BUG_REPORT.md) | 249 | Showroom Pulse: Deep Code Audit & Bug Report |
| [docs/design/DESIGN_SYSTEM.md](../../docs/design/DESIGN_SYSTEM.md) | 184 | 🧠 Showroom Pulse – AI Design Memory System |
| [docs/features/CURRENT_FEATURES.md](../../docs/features/CURRENT_FEATURES.md) | 61 | Showroom Pulse ERP - Current Capabilities & Features |
| [docs/features/FUTURE_FEATURES.md](../../docs/features/FUTURE_FEATURES.md) | 43 | 🚀 Future Development Roadmap & Features (Showroom Pulse) |
| [docs/plans/auto-comma-formatting.md](../../docs/plans/auto-comma-formatting.md) | 21 | Project overview, setup, screenshots, and release notes. |
| [docs/plans/dynamic-device-licensing.md](../../docs/plans/dynamic-device-licensing.md) | 393 | Dynamic Device Licensing via Firebase Firestore |
| [docs/plans/export-size-analysis.md](../../docs/plans/export-size-analysis.md) | 412 | 🔍 Export & Storage Crisis: Root Cause Analysis & Solutions |
| [docs/plans/export-storage-fix.md](../../docs/plans/export-storage-fix.md) | 364 | Fix Export & Storage Crisis — Implementation Plan |
| [docs/plans/settings-refinements.md](../../docs/plans/settings-refinements.md) | 52 | Plan: Profile & Settings Refinements |
| [docs/project/PROJECT_LOG.md](../../docs/project/PROJECT_LOG.md) | 101 | Showroom Pulse – Project Log |
| [docs/project/TASK_TRACKER.md](../../docs/project/TASK_TRACKER.md) | 155 | Showroom Pulse ERP – Task Tracker |
| [docs/testing/TESTING_GUIDE.md](../../docs/testing/TESTING_GUIDE.md) | 197 | Testing Guide: what tests to write when you change something |


### Application entry point

| File | Size | Role |
| --- | ---: | --- |
| [lib/main.dart](../../lib/main.dart) | 604 | Desktop startup, device gate, GetX routing, splash, and tray lifecycle. |


### Shared application code

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/core/bindings/initial_binding.dart](../../lib/app/core/bindings/initial_binding.dart) | 103 | `InitialBinding`, `LoginBinding`. Initialize async services. |
| [lib/app/core/constants/app_assets.dart](../../lib/app/core/constants/app_assets.dart) | 7 | `AppAssets`. Centralized asset paths for Showroom Pulse app. |
| [lib/app/core/constants/app_colors.dart](../../lib/app/core/constants/app_colors.dart) | 105 | `AppColors`. Showroom Pulse Color System. |
| [lib/app/core/constants/app_radius.dart](../../lib/app/core/constants/app_radius.dart) | 25 | `AppRadius`. Showroom Pulse Border Radius System. |
| [lib/app/core/constants/app_shadows.dart](../../lib/app/core/constants/app_shadows.dart) | 43 | `AppShadows`. Showroom Pulse Shadow System. |
| [lib/app/core/constants/app_spacing.dart](../../lib/app/core/constants/app_spacing.dart) | 28 | `AppSpacing`. Showroom Pulse Spacing System. |
| [lib/app/core/constants/app_typography.dart](../../lib/app/core/constants/app_typography.dart) | 151 | `AppTypography`. Showroom Pulse Typography System. |
| [lib/app/core/license/device_license.dart](../../lib/app/core/license/device_license.dart) | 138 | `DeviceLicense`. Fetches the unique Motherboard UUID from the current Windows device. |
| [lib/app/core/license/unauthorized_screen.dart](../../lib/app/core/license/unauthorized_screen.dart) | 602 | `UnauthorizedScreen`, `UnauthorizedApp`. Full-screen lock shown when the device UUID is not in the allow-list. |
| [lib/app/core/services/backup_service.dart](../../lib/app/core/services/backup_service.dart) | 1,057 | `BackupService`. BackupService — Handles database export and import operations. |
| [lib/app/core/services/checkpoint_service.dart](../../lib/app/core/services/checkpoint_service.dart) | 151 | `CheckpointInfo`, `CheckpointService`. CheckpointService — Creates and manages hidden database snapshots. |
| [lib/app/core/services/customer_export_service.dart](../../lib/app/core/services/customer_export_service.dart) | 206 | `CustomerExportService`. |
| [lib/app/core/services/file_service.dart](../../lib/app/core/services/file_service.dart) | 690 | `FileService`. FileService - Handles Windows file system operations. |
| [lib/app/core/services/isar_service.dart](../../lib/app/core/services/isar_service.dart) | 71 | `IsarService`. IsarService - Handles Isar database operations. |
| [lib/app/core/services/media_path_repair.dart](../../lib/app/core/services/media_path_repair.dart) | 152 | `MediaPathRepair`. Repairs media references written by older versions:. |
| [lib/app/core/services/notification_service.dart](../../lib/app/core/services/notification_service.dart) | 150 | `NotificationService`. |
| [lib/app/core/services/pdf_output.dart](../../lib/app/core/services/pdf_output.dart) | 47 | `PdfOutput`. Where every generated PDF / ZIP is saved. |
| [lib/app/core/services/report_pdf_service.dart](../../lib/app/core/services/report_pdf_service.dart) | 1,975 | `ReportPdfService`. PDF generation service for Reports & Revenue tabs. |
| [lib/app/core/services/statement_service.dart](../../lib/app/core/services/statement_service.dart) | 443 | `StatementService`. Statement PDF generation service. |
| [lib/app/core/services/theme_service.dart](../../lib/app/core/services/theme_service.dart) | 35 | `ThemeService`. ThemeService - Handles theme switching. |
| [lib/app/core/services/walkthrough_service.dart](../../lib/app/core/services/walkthrough_service.dart) | 56 | `WalkthroughService`. WalkthroughService manages the state of the first-time app walkthrough. |
| [lib/app/core/theme/app_theme.dart](../../lib/app/core/theme/app_theme.dart) | 371 | `AppTheme`. Showroom Pulse Theme Configuration. |
| [lib/app/core/utils/app_restarter.dart](../../lib/app/core/utils/app_restarter.dart) | 25 | `AppRestarter`. Restarts the desktop app. |
| [lib/app/core/utils/app_shutdown.dart](../../lib/app/core/utils/app_shutdown.dart) | 28 | `AppShutdown`. Ends the app cleanly: the database is closed before the process exits. |
| [lib/app/core/utils/cnic_input_formatter.dart](../../lib/app/core/utils/cnic_input_formatter.dart) | 81 | `CnicInputFormatter`. Input formatter for Pakistani CNIC numbers. |
| [lib/app/core/utils/data_refresher.dart](../../lib/app/core/utils/data_refresher.dart) | 18 | `DataRefresher`. |
| [lib/app/core/utils/financial_calculator.dart](../../lib/app/core/utils/financial_calculator.dart) | 122 | `FinancialCalculator`. Financial Calculator - Handles installment calculations. |
| [lib/app/core/utils/form_navigation_manager.dart](../../lib/app/core/utils/form_navigation_manager.dart) | 91 | `FormFieldInfo`, `FormNavigationManager`. |
| [lib/app/core/utils/formatters.dart](../../lib/app/core/utils/formatters.dart) | 163 | `Formatters`. Formatters - Handles all formatting for display. |
| [lib/app/core/utils/installment_calculator.dart](../../lib/app/core/utils/installment_calculator.dart) | 95 | `InstallmentCalculationResult`, `InstallmentCalculator`. |
| [lib/app/core/utils/installment_schedule.dart](../../lib/app/core/utils/installment_schedule.dart) | 83 | `InstallmentSchedule`. Installment schedule math. |
| [lib/app/core/utils/phone_number_input_formatter.dart](../../lib/app/core/utils/phone_number_input_formatter.dart) | 79 | `PhoneNumberInputFormatter`. Input formatter for Pakistani Phone numbers. |
| [lib/app/core/utils/price_formatter.dart](../../lib/app/core/utils/price_formatter.dart) | 83 | `PriceFormatter`. Pakistani Price Formatter. |
| [lib/app/core/utils/thousands_separator_input_formatter.dart](../../lib/app/core/utils/thousands_separator_input_formatter.dart) | 76 | `ThousandsSeparatorInputFormatter`. |
| [lib/app/core/widgets/app_bike_image.dart](../../lib/app/core/widgets/app_bike_image.dart) | 83 | `AppBikeImage`. Reusable Widget for Bike Images with stylized fallback. |
| [lib/app/core/widgets/app_button.dart](../../lib/app/core/widgets/app_button.dart) | 145 | `AppButtonVariant`, `AppButton`. AppButton - Standard button component with variants. |
| [lib/app/core/widgets/app_card.dart](../../lib/app/core/widgets/app_card.dart) | 100 | `AppCard`. AppCard - Standard card component with theme support. |
| [lib/app/core/widgets/app_dialog.dart](../../lib/app/core/widgets/app_dialog.dart) | 146 | `SubmitIntent`, `CancelIntent`, `AppDialog`. AppDialog. |
| [lib/app/core/widgets/app_notification_dialog.dart](../../lib/app/core/widgets/app_notification_dialog.dart) | 323 | `AppNotificationDialog`. |
| [lib/app/core/widgets/app_progress_bar.dart](../../lib/app/core/widgets/app_progress_bar.dart) | 78 | `AppProgressBar`. Progress Bar for displaying payment progress. |
| [lib/app/core/widgets/app_showroom_logo.dart](../../lib/app/core/widgets/app_showroom_logo.dart) | 90 | `AppShowroomLogo`. Centralized Showroom Logo Widget. |
| [lib/app/core/widgets/app_text_field.dart](../../lib/app/core/widgets/app_text_field.dart) | 127 | `AppTextField`. AppTextField - Standard text input component. |
| [lib/app/core/widgets/app_toast.dart](../../lib/app/core/widgets/app_toast.dart) | 165 | `AppToast`. |
| [lib/app/core/widgets/blinking_focus_builder.dart](../../lib/app/core/widgets/blinking_focus_builder.dart) | 21 | `BlinkingFocusBuilder`. |
| [lib/app/core/widgets/color_skin_selector.dart](../../lib/app/core/widgets/color_skin_selector.dart) | 287 | `ColorSkinSelector`. |
| [lib/app/core/widgets/sidebar_navigation.dart](../../lib/app/core/widgets/sidebar_navigation.dart) | 293 | `SidebarNavigation`. Sidebar Navigation Widget. |
| [lib/app/core/widgets/status_badge.dart](../../lib/app/core/widgets/status_badge.dart) | 76 | `BikeStatus`, `StatusBadge`. Status Badge for displaying availability status. |
| [lib/app/core/widgets/tile_list_surface.dart](../../lib/app/core/widgets/tile_list_surface.dart) | 16 | `TileListSurface`. Wrap a list of selectable `ListTile`s that sits inside a coloured. |


### Isar models

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/data/models/app_settings.dart](../../lib/app/data/models/app_settings.dart) | 76 | `AppSettings`. App Settings Collection - Stores application settings. |
| [lib/app/data/models/bike.dart](../../lib/app/data/models/bike.dart) | 106 | `BikeStatusEnum`, `BikeConditionEnum`, `Bike`. Bike Status Enum. |
| [lib/app/data/models/customer.dart](../../lib/app/data/models/customer.dart) | 47 | `Customer`. Customer Collection - Represents a customer. |
| [lib/app/data/models/expense.dart](../../lib/app/data/models/expense.dart) | 23 | `Expense`. Expense Collection — Tracks business expenses (salaries, bills, rent, etc.). |
| [lib/app/data/models/installment_contract.dart](../../lib/app/data/models/installment_contract.dart) | 122 | `ContractStatusEnum`, `MarkupType`, `InstallmentContract`. Contract Status Enum. |
| [lib/app/data/models/investment.dart](../../lib/app/data/models/investment.dart) | 84 | `InvestmentTypeEnum`, `InvestmentCategoryEnum`, `Investment`. Type of investment action. |
| [lib/app/data/models/notification_alert.dart](../../lib/app/data/models/notification_alert.dart) | 55 | `AlertSeverity`, `NotificationAlert`. |
| [lib/app/data/models/payment.dart](../../lib/app/data/models/payment.dart) | 51 | `PaymentMethod`, `Payment`. Payment Method Enum. |
| [lib/app/data/models/purchase_batch.dart](../../lib/app/data/models/purchase_batch.dart) | 26 | `PurchaseBatch`. |
| [lib/app/data/models/sale.dart](../../lib/app/data/models/sale.dart) | 48 | `SaleType`, `Sale`. |
| [lib/app/data/models/supplier.dart](../../lib/app/data/models/supplier.dart) | 24 | `Supplier`. |
| [lib/app/data/models/user.dart](../../lib/app/data/models/user.dart) | 30 | `User`. User Collection - Represents a local user for authentication. |
| [lib/app/data/models/witness.dart](../../lib/app/data/models/witness.dart) | 38 | `Witness`. Witness Collection - Represents a witness for installment contracts. |


### Generated Isar code

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/data/models/app_settings.g.dart](../../lib/app/data/models/app_settings.g.dart) | 3,526 | Generated `AppSettingsSchema` and typed query API. |
| [lib/app/data/models/bike.g.dart](../../lib/app/data/models/bike.g.dart) | 4,730 | Generated `BikeSchema` and typed query API. |
| [lib/app/data/models/customer.g.dart](../../lib/app/data/models/customer.g.dart) | 2,426 | Generated `CustomerSchema` and typed query API. |
| [lib/app/data/models/expense.g.dart](../../lib/app/data/models/expense.g.dart) | 1,000 | Generated `ExpenseSchema` and typed query API. |
| [lib/app/data/models/installment_contract.g.dart](../../lib/app/data/models/installment_contract.g.dart) | 3,408 | Generated `InstallmentContractSchema` and typed query API. |
| [lib/app/data/models/investment.g.dart](../../lib/app/data/models/investment.g.dart) | 2,057 | Generated `InvestmentSchema` and typed query API. |
| [lib/app/data/models/payment.g.dart](../../lib/app/data/models/payment.g.dart) | 1,496 | Generated `PaymentSchema` and typed query API. |
| [lib/app/data/models/purchase_batch.g.dart](../../lib/app/data/models/purchase_batch.g.dart) | 887 | Generated `PurchaseBatchSchema` and typed query API. |
| [lib/app/data/models/sale.g.dart](../../lib/app/data/models/sale.g.dart) | 1,388 | Generated `SaleSchema` and typed query API. |
| [lib/app/data/models/supplier.g.dart](../../lib/app/data/models/supplier.g.dart) | 1,323 | Generated `SupplierSchema` and typed query API. |
| [lib/app/data/models/user.g.dart](../../lib/app/data/models/user.g.dart) | 1,152 | Generated `UserSchema` and typed query API. |
| [lib/app/data/models/witness.g.dart](../../lib/app/data/models/witness.g.dart) | 1,746 | Generated `WitnessSchema` and typed query API. |


### Auth

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/features/auth/data/auth_service.dart](../../lib/app/features/auth/data/auth_service.dart) | 264 | `AuthService`, `LoginResult`. AuthService - Handles user authentication and session management. |
| [lib/app/features/auth/presentation/controllers/login_controller.dart](../../lib/app/features/auth/presentation/controllers/login_controller.dart) | 124 | `LoginController`. LoginController - Manages login form state and authentication flow. |
| [lib/app/features/auth/presentation/views/login_view.dart](../../lib/app/features/auth/presentation/views/login_view.dart) | 77 | `LoginView`. Login View - Entry point for authentication. |
| [lib/app/features/auth/presentation/widgets/login_card.dart](../../lib/app/features/auth/presentation/widgets/login_card.dart) | 164 | `LoginCard`. Login Card Widget - Main authentication card. |


### Dashboard

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/features/dashboard/presentation/bindings/dashboard_binding.dart](../../lib/app/features/dashboard/presentation/bindings/dashboard_binding.dart) | 11 | `DashboardBinding`. |
| [lib/app/features/dashboard/presentation/controllers/dashboard_controller.dart](../../lib/app/features/dashboard/presentation/controllers/dashboard_controller.dart) | 394 | `DashboardController`. |
| [lib/app/features/dashboard/presentation/views/dashboard_view.dart](../../lib/app/features/dashboard/presentation/views/dashboard_view.dart) | 572 | `DashboardView`. Dashboard View - Main screen after login. |
| [lib/app/features/dashboard/presentation/widgets/investment_snapshot.dart](../../lib/app/features/dashboard/presentation/widgets/investment_snapshot.dart) | 205 | `InvestmentSnapshotWidget`. |
| [lib/app/features/dashboard/presentation/widgets/kpi_detail_dialogs.dart](../../lib/app/features/dashboard/presentation/widgets/kpi_detail_dialogs.dart) | 261 | Dashboard KPI detail dialogs. |
| [lib/app/features/dashboard/presentation/widgets/kpi_section.dart](../../lib/app/features/dashboard/presentation/widgets/kpi_section.dart) | 359 | `KpiCard`, `KpiSection`. KPI Card Widget. |
| [lib/app/features/dashboard/presentation/widgets/performance_chart.dart](../../lib/app/features/dashboard/presentation/widgets/performance_chart.dart) | 283 | `PerformanceChart`. Performance Velocity Chart. |
| [lib/app/features/dashboard/presentation/widgets/quick_actions.dart](../../lib/app/features/dashboard/presentation/widgets/quick_actions.dart) | 176 | `QuickActionButton`, `QuickActionsRow`. |
| [lib/app/features/dashboard/presentation/widgets/stock_allocation_chart.dart](../../lib/app/features/dashboard/presentation/widgets/stock_allocation_chart.dart) | 227 | `StockAllocationChart`. Stock Allocation Chart. |
| [lib/app/features/dashboard/presentation/widgets/transaction_feed.dart](../../lib/app/features/dashboard/presentation/widgets/transaction_feed.dart) | 420 | `Transaction`, `LiveTransactionFeed`. Transaction Model for Live Feed. |
| [lib/app/features/dashboard/presentation/widgets/upcoming_installments.dart](../../lib/app/features/dashboard/presentation/widgets/upcoming_installments.dart) | 283 | `UpcomingInstallment`, `UpcomingInstallmentsWidget`. |


### Procurement

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/features/procurement/domain/supplier_service.dart](../../lib/app/features/procurement/domain/supplier_service.dart) | 373 | `SupplierService`. |
| [lib/app/features/procurement/presentation/bindings/procurement_binding.dart](../../lib/app/features/procurement/presentation/bindings/procurement_binding.dart) | 9 | `ProcurementBinding`. |
| [lib/app/features/procurement/presentation/controllers/supplier_controller.dart](../../lib/app/features/procurement/presentation/controllers/supplier_controller.dart) | 812 | `BikeEntry`, `SupplierController`. |
| [lib/app/features/procurement/presentation/views/add_stock_view.dart](../../lib/app/features/procurement/presentation/views/add_stock_view.dart) | 1,129 | `AddStockView`. |
| [lib/app/features/procurement/presentation/views/procurement_view.dart](../../lib/app/features/procurement/presentation/views/procurement_view.dart) | 147 | `ProcurementView`. |
| [lib/app/features/procurement/presentation/views/supplier_history_view.dart](../../lib/app/features/procurement/presentation/views/supplier_history_view.dart) | 1,509 | `SupplierHistoryView`. |


### Inventory

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/features/inventory/domain/bike_data_repair.dart](../../lib/app/features/inventory/domain/bike_data_repair.dart) | 35 | `BikeDataRepair`. One-off data fixes for bikes written by older versions. Idempotent. |
| [lib/app/features/inventory/domain/inventory_service.dart](../../lib/app/features/inventory/domain/inventory_service.dart) | 88 | `InventoryService`. |
| [lib/app/features/inventory/presentation/bindings/inventory_binding.dart](../../lib/app/features/inventory/presentation/bindings/inventory_binding.dart) | 9 | `InventoryBinding`. |
| [lib/app/features/inventory/presentation/controllers/inventory_controller.dart](../../lib/app/features/inventory/presentation/controllers/inventory_controller.dart) | 622 | `InventoryController`. |
| [lib/app/features/inventory/presentation/views/inventory_view.dart](../../lib/app/features/inventory/presentation/views/inventory_view.dart) | 399 | `InventoryView`. Inventory View. |
| [lib/app/features/inventory/presentation/widgets/add_bike_dialog.dart](../../lib/app/features/inventory/presentation/widgets/add_bike_dialog.dart) | 1,303 | `AddBikeDialog`. |
| [lib/app/features/inventory/presentation/widgets/bike_card.dart](../../lib/app/features/inventory/presentation/widgets/bike_card.dart) | 601 | `BikeCard`. Bike Card Widget for Inventory Grid (Pro Max UI - Compact v2). |
| [lib/app/features/inventory/presentation/widgets/bike_detail_dialog.dart](../../lib/app/features/inventory/presentation/widgets/bike_detail_dialog.dart) | 689 | `BikeDetailDialog`. |
| [lib/app/features/inventory/presentation/widgets/bike_filter_bar.dart](../../lib/app/features/inventory/presentation/widgets/bike_filter_bar.dart) | 467 | `BikeFilterBar`. Bike Filter Bar Widget. |
| [lib/app/features/inventory/presentation/widgets/edit_bike_dialog.dart](../../lib/app/features/inventory/presentation/widgets/edit_bike_dialog.dart) | 964 | `EditBikeDialog`. |


### Sales

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/features/sales/domain/sale_reversal.dart](../../lib/app/features/sales/domain/sale_reversal.dart) | 54 | Transactional reversal shared by sale and customer deletion. |
| [lib/app/features/sales/domain/sales_service.dart](../../lib/app/features/sales/domain/sales_service.dart) | 429 | `SalesService`. Sales Service - Handles sales-related database operations. |
| [lib/app/features/sales/presentation/bindings/new_sale_binding.dart](../../lib/app/features/sales/presentation/bindings/new_sale_binding.dart) | 9 | `NewSaleBinding`. |
| [lib/app/features/sales/presentation/bindings/sales_binding.dart](../../lib/app/features/sales/presentation/bindings/sales_binding.dart) | 11 | `SalesBinding`. |
| [lib/app/features/sales/presentation/controllers/new_sale_controller.dart](../../lib/app/features/sales/presentation/controllers/new_sale_controller.dart) | 1,384 | `NewSaleController`. |
| [lib/app/features/sales/presentation/controllers/sales_controller.dart](../../lib/app/features/sales/presentation/controllers/sales_controller.dart) | 335 | `SalesController`. |
| [lib/app/features/sales/presentation/views/new_sale_view.dart](../../lib/app/features/sales/presentation/views/new_sale_view.dart) | 205 | `NewSaleView`. |
| [lib/app/features/sales/presentation/views/sales_view.dart](../../lib/app/features/sales/presentation/views/sales_view.dart) | 222 | `SalesView`. |
| [lib/app/features/sales/presentation/widgets/bike_selector.dart](../../lib/app/features/sales/presentation/widgets/bike_selector.dart) | 206 | `BikeSelector`. |
| [lib/app/features/sales/presentation/widgets/cash_sale_detail_dialog.dart](../../lib/app/features/sales/presentation/widgets/cash_sale_detail_dialog.dart) | 920 | `CashSaleDetailDialog`. |
| [lib/app/features/sales/presentation/widgets/customer_form_step.dart](../../lib/app/features/sales/presentation/widgets/customer_form_step.dart) | 528 | `CustomerFormStep`. |
| [lib/app/features/sales/presentation/widgets/customer_paper_tracking_step.dart](../../lib/app/features/sales/presentation/widgets/customer_paper_tracking_step.dart) | 295 | `CustomerPaperTrackingStep`. |
| [lib/app/features/sales/presentation/widgets/installment_sale_detail_dialog.dart](../../lib/app/features/sales/presentation/widgets/installment_sale_detail_dialog.dart) | 1,070 | `InstallmentSaleDetailDialog`. |
| [lib/app/features/sales/presentation/widgets/payment_plan_step.dart](../../lib/app/features/sales/presentation/widgets/payment_plan_step.dart) | 352 | `PaymentPlanStep`. |
| [lib/app/features/sales/presentation/widgets/price_summary_card.dart](../../lib/app/features/sales/presentation/widgets/price_summary_card.dart) | 281 | `PriceSummaryCard`. |
| [lib/app/features/sales/presentation/widgets/recent_sales_table.dart](../../lib/app/features/sales/presentation/widgets/recent_sales_table.dart) | 323 | `RecentSalesTable`. |
| [lib/app/features/sales/presentation/widgets/sale_card.dart](../../lib/app/features/sales/presentation/widgets/sale_card.dart) | 672 | `WitnessData`, `SaleCardData`, `SaleCard`. WitnessData - Data class for witness information. |
| [lib/app/features/sales/presentation/widgets/sales_card_grid.dart](../../lib/app/features/sales/presentation/widgets/sales_card_grid.dart) | 296 | `SalesCardGrid`. |
| [lib/app/features/sales/presentation/widgets/sales_filter_bar.dart](../../lib/app/features/sales/presentation/widgets/sales_filter_bar.dart) | 151 | `SalesFilterBar`. |
| [lib/app/features/sales/presentation/widgets/sales_stats_row.dart](../../lib/app/features/sales/presentation/widgets/sales_stats_row.dart) | 137 | `SalesStatsRow`. |
| [lib/app/features/sales/presentation/widgets/witness_form_step.dart](../../lib/app/features/sales/presentation/widgets/witness_form_step.dart) | 426 | `WitnessFormStep`. |


### Installments

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/features/installments/data/repositories/installment_repository.dart](../../lib/app/features/installments/data/repositories/installment_repository.dart) | 461 | `InstallmentRepository`. Repository for managing installment contracts and payments. |
| [lib/app/features/installments/presentation/bindings/installments_binding.dart](../../lib/app/features/installments/presentation/bindings/installments_binding.dart) | 12 | `InstallmentsBinding`. Binding for the Installments feature. |
| [lib/app/features/installments/presentation/controllers/installments_controller.dart](../../lib/app/features/installments/presentation/controllers/installments_controller.dart) | 377 | `DateFilter`, `ContractDisplayData`, `InstallmentsController`. Data class for displaying contract with related info. |
| [lib/app/features/installments/presentation/views/installments_view.dart](../../lib/app/features/installments/presentation/views/installments_view.dart) | 795 | `InstallmentsView`. Installments View - Split layout with customer list and detail panel. |
| [lib/app/features/installments/presentation/widgets/apply_discount_dialog.dart](../../lib/app/features/installments/presentation/widgets/apply_discount_dialog.dart) | 365 | `ApplyDiscountDialog`. Dialog for applying discount to the remaining balance. |
| [lib/app/features/installments/presentation/widgets/customer_card.dart](../../lib/app/features/installments/presentation/widgets/customer_card.dart) | 160 | `CustomerCard`. Customer card for the installments list. |
| [lib/app/features/installments/presentation/widgets/payment_summary_cards.dart](../../lib/app/features/installments/presentation/widgets/payment_summary_cards.dart) | 290 | `PaymentSummaryCards`. Payment summary cards showing Total, Paid, Down Payment, Remaining, Next Due, Monthly EMI. |
| [lib/app/features/installments/presentation/widgets/payment_timeline.dart](../../lib/app/features/installments/presentation/widgets/payment_timeline.dart) | 252 | `PaymentTimeline`. Payment timeline/table showing payment history. |
| [lib/app/features/installments/presentation/widgets/progress_ring.dart](../../lib/app/features/installments/presentation/widgets/progress_ring.dart) | 142 | `ProgressRing`, `ContractStatusBadge`. Circular progress ring showing payment progress. |
| [lib/app/features/installments/presentation/widgets/record_payment_dialog.dart](../../lib/app/features/installments/presentation/widgets/record_payment_dialog.dart) | 334 | `RecordPaymentDialog`. Dialog for recording a new payment. |


### Customers

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/features/customers/data/repositories/customer_repository.dart](../../lib/app/features/customers/data/repositories/customer_repository.dart) | 435 | `CustomerWithTransactions`, `TransactionRecord`, `CustomerRepository`. Data class for customer with aggregated transaction data. |
| [lib/app/features/customers/presentation/bindings/customers_binding.dart](../../lib/app/features/customers/presentation/bindings/customers_binding.dart) | 12 | `CustomersBinding`. Binding for the Customers feature. |
| [lib/app/features/customers/presentation/controllers/customers_controller.dart](../../lib/app/features/customers/presentation/controllers/customers_controller.dart) | 459 | `CustomersController`. Controller for Customers screen. |
| [lib/app/features/customers/presentation/views/customers_view.dart](../../lib/app/features/customers/presentation/views/customers_view.dart) | 193 | `CustomersView`. Customers View - Customer data with sidebar and transaction history. |
| [lib/app/features/customers/presentation/widgets/add_customer_dialog.dart](../../lib/app/features/customers/presentation/widgets/add_customer_dialog.dart) | 570 | `AddCustomerDialog`. |
| [lib/app/features/customers/presentation/widgets/customer_history_panel.dart](../../lib/app/features/customers/presentation/widgets/customer_history_panel.dart) | 248 | `CustomerHistoryPanel`. |
| [lib/app/features/customers/presentation/widgets/customer_list_sidebar.dart](../../lib/app/features/customers/presentation/widgets/customer_list_sidebar.dart) | 219 | `CustomerListSidebar`. |
| [lib/app/features/customers/presentation/widgets/transaction_details_dialog.dart](../../lib/app/features/customers/presentation/widgets/transaction_details_dialog.dart) | 690 | `TransactionDetailsDialog`. |
| [lib/app/features/customers/presentation/widgets/vehicle_card.dart](../../lib/app/features/customers/presentation/widgets/vehicle_card.dart) | 292 | `VehicleCard`. |


### Investment

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/features/investment/domain/investment_service.dart](../../lib/app/features/investment/domain/investment_service.dart) | 1,462 | `InsufficientCashException`, `PoolSplit`, `CategoryFinancials`, `InvestmentService`. Thrown when something would spend more than the available cash. |
| [lib/app/features/investment/presentation/bindings/investment_binding.dart](../../lib/app/features/investment/presentation/bindings/investment_binding.dart) | 13 | `InvestmentBinding`. |
| [lib/app/features/investment/presentation/controllers/investment_controller.dart](../../lib/app/features/investment/presentation/controllers/investment_controller.dart) | 492 | `InvestmentFilter`, `InvestmentTransactionType`, `InvestmentController`. |
| [lib/app/features/investment/presentation/views/investment_view.dart](../../lib/app/features/investment/presentation/views/investment_view.dart) | 409 | `InvestmentView`. |
| [lib/app/features/investment/presentation/widgets/add_investment_dialog.dart](../../lib/app/features/investment/presentation/widgets/add_investment_dialog.dart) | 354 | `ThousandsFormatter`, `AddInvestmentDialog`. |
| [lib/app/features/investment/presentation/widgets/investment_filter_bar.dart](../../lib/app/features/investment/presentation/widgets/investment_filter_bar.dart) | 289 | `InvestmentFilterBar`. |
| [lib/app/features/investment/presentation/widgets/investment_history_card.dart](../../lib/app/features/investment/presentation/widgets/investment_history_card.dart) | 174 | `InvestmentHistoryCard`. |
| [lib/app/features/investment/presentation/widgets/investment_summary_card.dart](../../lib/app/features/investment/presentation/widgets/investment_summary_card.dart) | 105 | `InvestmentSummaryCard`. |
| [lib/app/features/investment/presentation/widgets/kpi_detail_dialog.dart](../../lib/app/features/investment/presentation/widgets/kpi_detail_dialog.dart) | 264 | `KpiDetailDialog`, `KpiTableHeaderCell`, `KpiTableCell`, `FundingBreakdownRow`, `KpiSummaryRow`. Reusable base dialog for KPI detail popups. |
| [lib/app/features/investment/presentation/widgets/kpi_detail_popups.dart](../../lib/app/features/investment/presentation/widgets/kpi_detail_popups.dart) | 1,000 | Investment KPI detail popups. |


### Reports

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/features/reports/data/repositories/reports_repository.dart](../../lib/app/features/reports/data/repositories/reports_repository.dart) | 264 | `ReportsRepository`. Repository for revenue calculations. |
| [lib/app/features/reports/domain/expense_service.dart](../../lib/app/features/reports/domain/expense_service.dart) | 143 | `ExpenseService`. Expenses entered in the Reports > Expense tracker. |
| [lib/app/features/reports/presentation/bindings/reports_binding.dart](../../lib/app/features/reports/presentation/bindings/reports_binding.dart) | 9 | `ReportsBinding`. |
| [lib/app/features/reports/presentation/controllers/reports_controller.dart](../../lib/app/features/reports/presentation/controllers/reports_controller.dart) | 257 | `ReportFilterMode`, `ReportsController`. |
| [lib/app/features/reports/presentation/views/reports_view.dart](../../lib/app/features/reports/presentation/views/reports_view.dart) | 490 | `ReportsView`. |
| [lib/app/features/reports/presentation/widgets/expense_tracker.dart](../../lib/app/features/reports/presentation/widgets/expense_tracker.dart) | 749 | `ExpenseTracker`. |
| [lib/app/features/reports/presentation/widgets/kpi_summary_cards.dart](../../lib/app/features/reports/presentation/widgets/kpi_summary_cards.dart) | 122 | `KpiSummaryCards`. |
| [lib/app/features/reports/presentation/widgets/monthly_profit_chart.dart](../../lib/app/features/reports/presentation/widgets/monthly_profit_chart.dart) | 154 | `MonthlyProfitChart`. |
| [lib/app/features/reports/presentation/widgets/profit_summary_table.dart](../../lib/app/features/reports/presentation/widgets/profit_summary_table.dart) | 211 | `ProfitSummaryTable`. |
| [lib/app/features/reports/presentation/widgets/revenue_line_chart.dart](../../lib/app/features/reports/presentation/widgets/revenue_line_chart.dart) | 230 | `RevenueLineChart`. |
| [lib/app/features/reports/presentation/widgets/stock_distribution_chart.dart](../../lib/app/features/reports/presentation/widgets/stock_distribution_chart.dart) | 124 | `StockDistributionChart`. |


### Settings

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/features/settings/data/repositories/settings_repository.dart](../../lib/app/features/settings/data/repositories/settings_repository.dart) | 40 | `SettingsRepository`. |
| [lib/app/features/settings/presentation/bindings/settings_binding.dart](../../lib/app/features/settings/presentation/bindings/settings_binding.dart) | 9 | `SettingsBinding`. |
| [lib/app/features/settings/presentation/controllers/settings_controller.dart](../../lib/app/features/settings/presentation/controllers/settings_controller.dart) | 583 | `SettingsController`. |
| [lib/app/features/settings/presentation/views/settings_view.dart](../../lib/app/features/settings/presentation/views/settings_view.dart) | 461 | `SettingsView`. |
| [lib/app/features/settings/presentation/widgets/database_settings_view.dart](../../lib/app/features/settings/presentation/widgets/database_settings_view.dart) | 494 | `DatabaseSettingsView`. |
| [lib/app/features/settings/presentation/widgets/financial_settings_view.dart](../../lib/app/features/settings/presentation/widgets/financial_settings_view.dart) | 350 | `FinancialSettingsView`. |
| [lib/app/features/settings/presentation/widgets/general_settings_view.dart](../../lib/app/features/settings/presentation/widgets/general_settings_view.dart) | 348 | `GeneralSettingsView`. |
| [lib/app/features/settings/presentation/widgets/inventory_settings_view.dart](../../lib/app/features/settings/presentation/widgets/inventory_settings_view.dart) | 237 | `InventorySettingsView`. |
| [lib/app/features/settings/presentation/widgets/profile_settings_view.dart](../../lib/app/features/settings/presentation/widgets/profile_settings_view.dart) | 569 | `ProfileSettingsView`. |


### Walkthrough

| File | Size | Role |
| --- | ---: | --- |
| [lib/app/features/walkthrough/bindings/walkthrough_binding.dart](../../lib/app/features/walkthrough/bindings/walkthrough_binding.dart) | 9 | `WalkthroughBinding`. |
| [lib/app/features/walkthrough/presentation/controllers/walkthrough_controller.dart](../../lib/app/features/walkthrough/presentation/controllers/walkthrough_controller.dart) | 30 | `WalkthroughController`. |
| [lib/app/features/walkthrough/presentation/views/walkthrough_view.dart](../../lib/app/features/walkthrough/presentation/views/walkthrough_view.dart) | 150 | `WalkthroughView`. |
| [lib/app/features/walkthrough/presentation/widgets/coach_mark_overlay.dart](../../lib/app/features/walkthrough/presentation/widgets/coach_mark_overlay.dart) | 284 | `CoachMarkOverlay`. |
| [lib/app/features/walkthrough/presentation/widgets/coach_mark_target.dart](../../lib/app/features/walkthrough/presentation/widgets/coach_mark_target.dart) | 19 | `CoachMarkPosition`, `CoachMarkTarget`. |
| [lib/app/features/walkthrough/presentation/widgets/intro_slide.dart](../../lib/app/features/walkthrough/presentation/widgets/intro_slide.dart) | 67 | `IntroSlide`. |
| [lib/app/features/walkthrough/presentation/widgets/investment_intro_overlay.dart](../../lib/app/features/walkthrough/presentation/widgets/investment_intro_overlay.dart) | 107 | `InvestmentIntroOverlay`. |


### Tests and fixtures

| File | Size | Role |
| --- | ---: | --- |
| [test/core/app_shutdown_test.dart](../../test/core/app_shutdown_test.dart) | 20 | 2 cases. closeDatabase closes the open Isar instance / closeDatabase is safe when nothing is registered. |
| [test/core/backup_service_test.dart](../../test/core/backup_service_test.dart) | 164 | 7 cases. round-trip keeps bike paper tracking fields / import of a corrupt backup keeps existing data and media. |
| [test/core/checkpoint_service_test.dart](../../test/core/checkpoint_service_test.dart) | 77 | 4 cases. restoreFromCheckpoint stages the file and keeps the live DB open / a staged checkpoint is applied when the database is opened again. |
| [test/core/device_license_test.dart](../../test/core/device_license_test.dart) | 52 | 8 cases. round-trips for the same device / a token copied from another device is not accepted. |
| [test/core/file_service_test.dart](../../test/core/file_service_test.dart) | 151 | 12 cases. initWithRoot creates the data folders / saveCustomerImage stores under the CNIC folder and returns the filename. |
| [test/core/formatters_test.dart](../../test/core/formatters_test.dart) | 133 | 18 cases. formatCurrency rounds and groups / formatCurrencyWithDecimal keeps 2 decimals. |
| [test/core/installment_calculator_test.dart](../../test/core/installment_calculator_test.dart) | 131 | 7 cases. Calculates Percentage Markup Correctly (40%) / Calculates Fixed Markup Correctly (Rs 15,000). |
| [test/core/installment_schedule_test.dart](../../test/core/installment_schedule_test.dart) | 164 | 23 cases. adds months keeping the anchor day / clamps day 31 to the last day of shorter months. |
| [test/core/media_path_repair_test.dart](../../test/core/media_path_repair_test.dart) | 90 | 6 cases. joins a bare filename with the bikes folder / maps a stale absolute path from the old data folder to the current one. |
| [test/core/notification_service_test.dart](../../test/core/notification_service_test.dart) | 53 | 3 cases. overdue alert shows every missed installment, not one EMI / due soon (within 3 days) is a warning; later dues and finished contracts are ignored. |
| [test/core/pdf_reports_test.dart](../../test/core/pdf_reports_test.dart) | 155 | 7 cases. sale invoice (cash and installment) from real sale data / sales report. |
| [test/core/pdf_services_test.dart](../../test/core/pdf_services_test.dart) | 99 | 6 cases. uses the folder chosen in Settings / falls back to Documents when no folder is set. |
| [test/core/price_formatter_test.dart](../../test/core/price_formatter_test.dart) | 48 | 5 cases. $input -> $expected / decimals are shown when asked. |
| [test/features/auth/auth_service_test.dart](../../test/features/auth/auth_service_test.dart) | 111 | 10 cases. are stored salted: same password gives different hashes / legacy unsalted SHA-256 hashes still log in and get upgraded. |
| [test/features/auth/logout_test.dart](../../test/features/auth/logout_test.dart) | 38 | 1 case. logout ends the saved "keep me logged in" session. |
| [test/features/customers/customer_statement_test.dart](../../test/features/customers/customer_statement_test.dart) | 61 | 3 cases. installment rows count every payment, not only the down payment / cash rows are fully paid. |
| [test/features/dashboard/dashboard_stats_test.dart](../../test/features/dashboard/dashboard_stats_test.dart) | 104 | 5 cases. includes partially paid and overdue contracts, not only "active" / overdue = open contracts whose next due date has passed. |
| [test/features/installments/installment_repository_test.dart](../../test/features/installments/installment_repository_test.dart) | 172 | 10 cases. a late payment keeps the schedule (no skipped month) / the final payment completes the contract. |
| [test/features/inventory/bike_data_repair_test.dart](../../test/features/inventory/bike_data_repair_test.dart) | 69 | 4 cases. moves papers of unsold stock from customer to dealer fields / leaves sold bikes alone. |
| [test/features/investment/investment_service_test.dart](../../test/features/investment/investment_service_test.dart) | 212 | 18 cases. injection, bike funding and returns per pool / a withdrawal reduces the pools it was taken from. |
| [test/features/procurement/bike_entry_test.dart](../../test/features/procurement/bike_entry_test.dart) | 94 | 9 cases. batch "papers received" goes to the DEALER papers fields / received papers clear the promised date. |
| [test/features/procurement/duplicate_check_test.dart](../../test/features/procurement/duplicate_check_test.dart) | 41 | 3 cases. reports engine/chassis numbers already in the DB / reports repeats inside the same batch. |
| [test/features/procurement/supplier_service_test.dart](../../test/features/procurement/supplier_service_test.dart) | 59 | 4 cases. two suppliers without a CNIC both survive / a duplicate CNIC is rejected and the existing supplier is kept. |
| [test/features/reports/expense_service_test.dart](../../test/features/reports/expense_service_test.dart) | 260 | 19 cases. within the cash: saves the expense and takes the money out of cash / above the cash: rejected and nothing is saved. |
| [test/features/reports/reports_controller_expense_test.dart](../../test/features/reports/reports_controller_expense_test.dart) | 68 | 5 cases. an expense above the cash returns an error and saves nothing / an expense within the cash is saved and the Available Cash card drops. |
| [test/features/reports/reports_repository_test.dart](../../test/features/reports/reports_repository_test.dart) | 150 | 10 cases. batch bike with no list price: profit = sale amount - purchase / selling above the list price counts the premium. |
| [test/features/sales/bike_picker_test.dart](../../test/features/sales/bike_picker_test.dart) | 46 | 4 cases. empty query returns all stock / matches maker, horse power, engine and chassis, ignoring case. |
| [test/features/sales/sale_deletion_test.dart](../../test/features/sales/sale_deletion_test.dart) | 160 | 6 cases. cash sale: removes its revenue record and frees the bike / installment sale: removes contract, payments and installment revenue. |
| [test/features/sales/sale_validation_test.dart](../../test/features/sales/sale_validation_test.dart) | 70 | 12 cases. a valid plan has no error / a bike without a sale price cannot be sold on installments. |
| [test/features/settings/backup_info_format_test.dart](../../test/features/settings/backup_info_format_test.dart) | 21 | 3 cases. shows the date part of an ISO timestamp / does not crash on short or missing values. |
| [test/features/settings/settings_repository_test.dart](../../test/features/settings/settings_repository_test.dart) | 33 | 3 cases. creates defaults on first use / concurrent first calls create a single settings row. |
| [test/helpers/pump.dart](../../test/helpers/pump.dart) | 28 | Shared themed desktop-sized widget test harness. |
| [test/helpers/test_env.dart](../../test/helpers/test_env.dart) | 160 | Temporary real Isar database, GetX environment and fixtures. |
| [test/widgets/core_widgets_test.dart](../../test/widgets/core_widgets_test.dart) | 93 | 8 cases. shows its text and reacts to taps / does not react while loading. |
| [test/widgets/customer_history_panel_test.dart](../../test/widgets/customer_history_panel_test.dart) | 52 | 1 case. CustomerHistoryPanel can sit inside Expanded > Container without a layout error. |
| [test/widgets/expense_tracker_test.dart](../../test/widgets/expense_tracker_test.dart) | 149 | 11 cases. no amount / zero and negative. |
| [test/widgets/feature_widgets_test.dart](../../test/widgets/feature_widgets_test.dart) | 202 | 12 cases. ProgressRing shows paid / total months / ProgressRing copes with 0 months. |
| [test/widgets/list_tile_material_test.dart](../../test/widgets/list_tile_material_test.dart) | 33 | 1 case. selectable tiles inside a coloured panel do not trigger the ink warning. |
| [test/widgets/login_flow_test.dart](../../test/widgets/login_flow_test.dart) | 69 | 2 cases. wrong password shows the generic error and stays on login / right password opens the dashboard. |
| [test/widgets/record_payment_dialog_test.dart](../../test/widgets/record_payment_dialog_test.dart) | 52 | 4 cases. a default above the remaining balance is capped to the balance / an amount above the remaining balance is rejected in the dialog. |
| [test/widgets/theme_service_test.dart](../../test/widgets/theme_service_test.dart) | 29 | 2 cases. the saved preference is applied on start / toggling saves the new preference. |


### Windows runner and installer

| File | Size | Role |
| --- | ---: | --- |
| [installer/setup.iss](../../installer/setup.iss) | 205 | Windows x64 installer, redistributable, shortcuts, and uninstall options. |
| [windows/.gitignore](../../windows/.gitignore) | 17 | Windows-specific generated and build exclusions. |
| [windows/CMakeLists.txt](../../windows/CMakeLists.txt) | 114 | Windows target, Flutter runner build and bundle installation. |
| [windows/flutter/CMakeLists.txt](../../windows/flutter/CMakeLists.txt) | 109 | Flutter-managed Windows build integration. |
| [windows/flutter/generated_plugin_registrant.cc](../../windows/flutter/generated_plugin_registrant.cc) | 38 | Generated native plugin registration calls. |
| [windows/flutter/generated_plugin_registrant.h](../../windows/flutter/generated_plugin_registrant.h) | 15 | Generated native plugin registration declaration. |
| [windows/flutter/generated_plugins.cmake](../../windows/flutter/generated_plugins.cmake) | 32 | Generated plugin build and asset inputs. |
| [windows/runner/CMakeLists.txt](../../windows/runner/CMakeLists.txt) | 40 | Windows runner source and linker configuration. |
| [windows/runner/Runner.rc](../../windows/runner/Runner.rc) | 121 | Windows executable icon and version resources. |
| [windows/runner/flutter_window.cpp](../../windows/runner/flutter_window.cpp) | 71 | Flutter host window implementation and plugin attachment. |
| [windows/runner/flutter_window.h](../../windows/runner/flutter_window.h) | 33 | Flutter host window declaration. |
| [windows/runner/main.cpp](../../windows/runner/main.cpp) | 43 | Win32 entry point, COM initialization and message loop. |
| [windows/runner/resource.h](../../windows/runner/resource.h) | 16 | Numeric Windows resource IDs. |
| [windows/runner/resources/app_icon.ico](../../windows/runner/resources/app_icon.ico) | 372,526 bytes | Icon compiled into the Windows runner. |
| [windows/runner/runner.exe.manifest](../../windows/runner/runner.exe.manifest) | 14 | Windows compatibility and PerMonitorV2 DPI declaration. |
| [windows/runner/utils.cpp](../../windows/runner/utils.cpp) | 65 | Console attachment and Windows command-line conversion. |
| [windows/runner/utils.h](../../windows/runner/utils.h) | 19 | Runner utility declarations. |
| [windows/runner/win32_window.cpp](../../windows/runner/win32_window.cpp) | 298 | Native Win32 window lifecycle, messages and DPI handling. |
| [windows/runner/win32_window.h](../../windows/runner/win32_window.h) | 102 | Win32 window abstraction declaration. |
