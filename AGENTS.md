# AGENTS.md — Showroom Pulse (tahir_showroom)

Guide for AI agents and developers working in this repo. Read this before changing code.
The full audit and fix history is in [docs/audit/BUG_REPORT.md](docs/audit/BUG_REPORT.md). All project docs are indexed in [docs/README.md](docs/README.md).

---

## 1. What this app is

A **Windows desktop** Flutter app for a Pakistani motorcycle showroom. It runs fully offline on a local Isar database. It covers:

- **Procurement**: suppliers and purchase batches (dealer stock).
- **Inventory**: individual bikes, new or used, with dealer and customer paper tracking.
- **Sales**: cash and installment sales, with a customer, witnesses and a payment plan.
- **Installments**: contracts, EMI collection, discounts, admin completion.
- **Customers**: profiles with full transaction history.
- **Investment**: a capital ledger with personal, partnership, other and loan pools, plus returns and profit.
- **Reports**: profit by model, trends, expense tracker, PDF export.
- **Settings**: profile, financial defaults, inventory lists, backup/restore, checkpoints.

The brand was renamed from "Tahir Showroom" to **"Showroom Pulse"**. The package name is still `tahir_showroom`.

## 2. Stack & commands

| Item | Value |
|---|---|
| Flutter SDK | `>=3.2.0 <4.0.0`, desktop **Windows only** (`Platform.isWindows` checks throughout) |
| State / DI / routing | **GetX** `get ^4.7.2` |
| DB | **`isar_community` 3.4.1** (maintained Isar 3 fork; opens files written by Isar 3.1; generated `*.g.dart`, do not hand-edit) |
| PDF | `pdf`, `printing` |
| Charts | `fl_chart` |
| Desktop | `window_manager`, `tray_manager`, `local_notifier`, `windows_single_instance` |
| Cloud (Go Online) | `firebase_auth` (owner login, Windows works, spike S3 Q7), Firestore over REST with the owner's ID token (`packages/showroom_firestore`) |
| Licensing | Signed Ed25519 licenses (`packages/showroom_license`, renewed from Firestore `licenses/<PC id>`); old PCs fall back to Firestore `allowed_devices` |

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # after editing any @collection model
flutter analyze            # 0 errors/warnings in app code; ~360 infos (withOpacity deprecations, generated files)
flutter test               # ~690 tests, see §11
flutter run -d windows
```
The installer is `installer/setup.iss` (Inno Setup) with `installer/vc_redist.x64.exe`.

## 3. Startup sequence (`lib/main.dart`)

1. `localNotifier.setup` → `Firebase.initializeApp` → `WindowsSingleInstance.ensureSingleInstance("ShowroomPulseInstance")` → `windowManager` (1280×720, min 800×600, `setPreventClose(true)`).
2. `LicenseGateApp` → `LicenseGate.resolve()`: a signed license for this PC (`SignedLicense`, offline check, online renewal from `licenses/<PC id>`) opens the app, read-only included. Without one it falls back to the old `DeviceLicense.isDeviceAuthorized()`:
   - Device id = motherboard UUID via PowerShell `Win32_ComputerSystemProduct`.
   - Online: reads Firestore `allowed_devices/{uuid}.active` and caches a **device-bound token** in SharedPreferences (`device_license_authorized`); a plain bool or a token from another PC is ignored.
   - Offline: uses the cache. With no cache it shows `UnauthorizedApp` (`core/license/unauthorized_screen.dart`): PC ID + Copy, "Request free trial on website" (`LicenseLinks.request`, `showroompulse.web.app/contact/?pc=…&topic=trial`), WhatsApp (number from `billing/config.whatsapp`), Check again, and a check every minute that opens the app when the license arrives. The app never writes the request itself.
   - A **free trial** license (`LicenseData.trial`, set by the License Manager's Requests tab) has **no grace**: read-only the day after `validUntil`. Paid licenses keep `LicensePolicy.graceDays` (15). The banner and Settings → License show the trial days left with Extend trial / Buy Lifetime (website links with the PC ID); Settings → License also shows the prices from `billing/config` (`LicenseLinks.loadPrices`).
   - Once a signed license has opened the app on a PC (`license_used_device` in prefs), the old check is never used there again: a deleted or damaged license shows `UnauthorizedApp`.
   - Re-checks on `AppLifecycleState.resumed`, at most every 6 hours (`DeviceLicense.recheckInterval`). An unreadable device id is never authorized.
3. `TahirShowroomApp` uses a manual `MaterialApp` with `navigatorKey: Get.key` instead of `GetMaterialApp`, so it can set `themeAnimationDuration: Duration.zero`. It registers GetX config, bindings and all `GetPage`s once in `initState`, and sets up the tray menu (Show App / Exit). Every exit (window close, tray, dashboard Exit, restart) goes through `AppShutdown`, which closes Isar first.
4. `SplashScreen` → `initializeAsyncServices()` (`core/bindings/initial_binding.dart`), in this order:
   `FileService` (applies a staged checkpoint restore) → `IsarService` → `SyncKeyRepair` (R0.2 uids) → `MediaPathRepair` + `BikeDataRepair` → `SettingsRepository` + `SettingsController (permanent)` + saved theme applied → `CheckpointService.autoCheckpoint()` → `AuthService` → `WalkthroughService` → `ensureDefaultUser()` (creates **admin / admin123** on an empty DB) → `NotificationService (permanent)` + first `checkAndNotify()` + 6h timer → `ReportPdfService` → `CustomerExportService` → … → `UpdateService (permanent)`.start() (Windows updater, below).
5. Routing: a fresh DB goes to `/walkthrough`. If the walkthrough is not done it also goes to `/walkthrough`. A saved session goes to `/dashboard`, otherwise `/login`.

## 4. Routes (`main.dart`)

| Route | View | Binding |
|---|---|---|
| `/login` | `LoginView` | `LoginBinding` (LoginController) |
| `/dashboard` | `DashboardView` | `DashboardBinding` (view also does `Get.put(DashboardController())`) |
| `/procurement` | `ProcurementView` | `ProcurementBinding` |
| `/inventory/add` | `AddStockView` | `ProcurementBinding` |
| `/inventory` | `InventoryView` | `InventoryBinding` |
| `/sales` | `SalesView` | `SalesBinding` |
| `/sales/new` | `NewSaleView` | `NewSaleBinding` |
| `/installments` | `InstallmentsView` | `InstallmentsBinding` (view also `Get.put`s) |
| `/customers` | `CustomersView` | `CustomersBinding` (view also `Get.put`s) |
| `/reports` | `ReportsView` | `ReportsBinding` |
| `/investment` | `InvestmentView` | `InvestmentBinding` |
| `/settings` | `SettingsView` | `SettingsBinding` |
| `/walkthrough` | `WalkthroughView` | `WalkthroughBinding` |

Navigation between modules goes through `core/widgets/sidebar_navigation.dart` using `Get.offNamed`, so screens are replaced, not stacked.

## 5. Folder layout

```
README.md, AGENTS.md            the only Markdown files at the root
.github/workflows/cloud-cleanup.yml   nightly delete of unpaid trials' cloud copy (license_admin cleanup --no-names; secret FIREBASE_ADMIN_JSON)
pubspec.yaml, analysis_options.yaml, firebase.json
lib/                            app code (below)
packages/showroom_domain/       pure-Dart business rules shared with mobile/server (installments, schedule, pools, tax)
packages/showroom_license/      signed license format, verification and expiry policy
packages/showroom_sync/         pure-Dart sync: outbox, push, branch authority, pull over a SyncStore (Firestore / memory); spike S3
packages/showroom_firestore/    Firestore over REST: FirestoreSyncStore, FirestoreCodec, IdTokenClient (calls as the signed-in owner, so the rules apply); used by the app and the tools
tools/license_admin/            developer CLI + shared logic: keygen, issue, publish, doctor; Firestore REST, ShowroomRepository (never shipped)
tools/sync_spike/               spike S3: live tests of FirestoreSyncStore (now in packages/showroom_firestore) and benchmark in a scratch area, Auth admin (test users, claims) (never shipped)
tools/auth_spike/               spike S3 Q7: Windows Flutter app that tests Firebase Auth sign-in (never shipped)
tools/license_manager/          developer Windows app: client licenses (list, create, renew, edit, disable) a Plans tab (Cloud plans, prices, trial settings and where owners pay in `plans/`, `billing/config`) and an Online tab (trial requests with Approve/Reject that set the owner's Auth claims, trials, payments, payment proofs to check, delete of unpaid trials in `subscriptions/`, `trials/`, `trial_requests/`, `payment_proofs/`), a Requests tab (website trial / extend / Lifetime requests in `license_requests/`, Approve issues the license; Follow up lists free trials ending within 3 days; a Windows notification when a new request arrives, checked every 2 minutes) and a Payments tab (`PaymentLedger`: license and Cloud payments from `billing_log`, totals per Pakistan month); a showroom's detail has Move license (new PC gets the same plan and end date, the old PC a suspended copy) and its payments (never shipped). Firebase Auth admin calls (`AuthAdmin`) live in `tools/license_admin/lib/auth_admin.dart`
test/                           core/, features/<feature>/, widgets/, helpers/
integration_test/               go_online_live_test.dart: live Go Online on real Firebase with a dummy owner (run by tools/license_admin/tool/go_online_sim.sh; docs/testing/TESTING_GUIDE.md §8)
firebase/firestore.rules        the one copy of the Firestore security rules (the owner publishes it in the console)
firebase/rules_test/            rules tests on the Firestore emulator (npm test; README there), also runs tools/sync_spike on the emulator (npm run test:sync)
assets/                         logo, icon
installer/                      setup.iss (Inno Setup) + vc_redist
windows/                        Flutter Windows runner
docs/                           audit/, architecture/, design/, features/, project/, plans/ (index: docs/README.md)
```

```
lib/
  main.dart                      app entry, license gate, tray, splash, routes
  firebase_options.dart
  app/
    core/
      bindings/initial_binding.dart   async service bootstrap
      constants/                      AppColors, AppTypography, AppSpacing, AppRadius, AppShadows, AppAssets
      license/                        device_license.dart, unauthorized_screen.dart
      services/                       file, isar, backup, checkpoint, notification, report_pdf, statement,
                                      customer_export, pdf_output, media_path_repair, theme, walkthrough
      theme/app_theme.dart            light + dark ThemeData
      utils/                          calculators, input formatters, DataRefresher, FormNavigationManager
      widgets/                        shared UI (see §9)
    data/models/                      Isar @collection models + *.g.dart
    features/<feature>/
      data/repositories/  or  domain/<x>_service.dart     DB access
      presentation/{bindings,controllers,views,widgets}
```

## 6. On-disk data layout (`FileService`)

The root is `Documents/ShowroomPulse/`. On first launch after the rebrand, the legacy folder `Documents/TahirShowroom/` is renamed to it. If the rename fails, the app stays on the legacy folder.

```
ShowroomPulse/
  Database/default.isar            Isar DB (name: 'default')
  Checkpoints/checkpoint_*.isar    weekly auto snapshots (max 2)
  cloud_publish_hold               written by a restore or factory reset: the cloud publisher waits for the owner
  RestoreStaging/database/         checkpoint to roll back to; applied by FileService on next start
  Media/
    Bikes/bike_<engine>.jpg, purchaser_cnic_<front|back>_<engine>.jpg
    Customers/<cnic>/profile.jpg, cnic_front.jpg, cnic_back.jpg, Witness/
    Suppliers/<FileService.supplierFolderName>/Profile/profile.jpg, CNIC/cnic.jpg, <purchase YYYY-MM-DD>/inv_<id>.jpg
    Settings/logo_<ts>.<ext>       (stored as ABSOLUTE path in AppSettings)
    Profile/profile_<ts>.<ext>     (stored as ABSOLUTE path in AppSettings)
```
Images are compressed to max 1200 px wide, JPEG q75 (`_compressImage`).
**Convention:** the DB stores **filenames only**; widgets resolve them with `FileService.bikeMedia()` / `get*Path`. `MediaPathRepair` fixes absolute paths left by older versions on every start.

## 7. Data model (`lib/app/data/models`)

| Collection | Key fields | Relations |
|---|---|---|
| `Bike` | unique `engineNumber`, unique `chassisNumber`, `model`, `brand`, `color`, `modelYear`, `purchasePrice`, `cashSalePrice`, `status` (available/sold/installment), `condition` (newBike/usedBike), `fundedByPersonal/Partnership/Other/Loan`, `investmentAmount`, purchaser* (used bikes), dealer/customer paper flags & promised dates, `dateAdded`, `dateSold` | `batch` → `PurchaseBatch` |
| `Customer` | unique `cnicNumber`, `fullName`, `fatherName`, `phoneNumber`, image filenames | none |
| `Sale` | `saleType` (cash/installment), `bikeId`, `customerId`, `totalAmount`, `receivedAmount`, `installmentContractId?`, `discountAmount/Percentage` | id refs only |
| `InstallmentContract` | `bikeId`, `customerId`, `cashPrice`, `markupType` (percentage/fixed), `markupValue`, `totalMarkupAmount`, `totalAmount`, `downPayment`, `months`, `monthlyEMI`, `firstDueDate`, `dayOfMonth`, `nextDueDate`, `status` (active/partiallyPaid/overdue/completed/defaulted), `totalPaid`, `paymentsMade`, `discountAmount`, `isWaived` | id refs |
| `Payment` | `contractId`, `amount`, `paymentDate`, `method`, `isDownPayment`. Installments only: cash sales write **no** Payment (old versions wrote one with `contractId = 0`; `reverseSaleInTxn` removes it) | id refs |
| `Witness` | `contractId` = contract id for installments, **`-saleId` for cash sales** | id refs |
| `Supplier` | `name`, indexed `cnic` (optional; non-empty CNICs kept unique by `SupplierService`), `phone` | backlink `batches` |
| `PurchaseBatch` | `purchaseDate`, `totalAmount`, `totalUnits`, `billImageFilename` | `supplier` link, backlink `bikes` |
| `Expense` | `category`, `amount`, `date` | none |
| `Investment` | `type` (capitalInjection/bikePurchase/withdrawal/bikeSale/installmentPayment), `category`, `amount`, `profitAmount`, `bikeId?`, `purchaseBatchId?`, `saleId?`, `installmentContractId?`, `expenseId?`, `returnPersonal/Partnership/Other/Loan` | id refs |
| `AppSettings` | singleton row: markup default, late fee, showroom info, currency, date format, EMI rounding (unused), expense categories, owner, brand/model/year lists | none |
| `User` | unique `username` (lower-cased), `passwordHash` (`v3$iterations$salt$pbkdf2-sha256`; `v2` and legacy unsalted hashes upgrade on login). Failed attempts/lockout live in SharedPreferences (`auth_failed_attempts`, `auth_locked_until_ms`) | none |
| `NotificationAlert` | plain class, not persisted | none |
| `TaxConfig` (`sales_tax.dart`) | singleton id 1: `enabled`, `mode` (addOn/included), `strn`, receipt `series` + `nextNumber`, embedded `TaxRule`s (`value` = basis points or fixed paisa, scope new/used and cash/installment, `federal`, `verified`) | none |
| `SaleTaxRecord` | `saleId`, `saleUid` (the sale's uid, kept after the sale is undone: a local sale id can be reused, so the cloud links receipts by `saleUid`), unique `receiptNumber`, net/tax/gross/upfront in **paisa**, line snapshot (`SaleTaxLine`), `cancelledAt/By/Reason` (kept after the sale is undone) | id ref |
| `TaxRemittance` | tax paid to the authority: `date`, `federal`, `amountPaisa`, `reference` | none |
| `PublishState`, `PublishedRecord` (`publish_state.dart`) | **local to the PC, not synced, not in backups**: the workspace and `lastSeq` of the last publish, and the key + content hash of every record sent. A restored database starts without them and the publisher compares with the cloud | none |

### Sync keys (R0.2)
Every collection except `User` mixes in **`SyncKeyed`** (`data/models/sync_key.dart`): `uid` (UUID v4, hash index; the same id on every device, the Isar `id` stays local) and `branchId` (the main branch, `AppSettings.mainBranchUid`). A new object gets both from its field initializers; never build a replacement object for an existing row, load it and change it, or its `uid` changes. Rows saved before R0.2 have the fields missing (null in the file, read back as `''`, and **not found by a query for `''`**); `SyncKeyRepair` does one full pass per database (`AppSettings.syncKeysVersion`) and then only looks for `''`. Version 2 (once): two rows of one table with the same uid → the newer row gets a new uid; live tax receipts get their `saleUid`. A backup with duplicate uids in one table is refused (`BackupService.checkUniqueUids`). Backups carry `uid`/`branchId` (`syncKeyJson` / `readSyncKey`); an old backup restores them empty and the repair fills them on the next start.

### ⚠️ Naming inversion: Bike.model vs Bike.brand
In the UI and controllers, **`Bike.model` holds the MAKER** (Honda, Suzuki…) and **`Bike.brand` holds the HORSE POWER / variant** (CG125, CD70…).
See `InventoryController.addBike`: `model = data['maker']`, `brand = data['horsePower']`. Display strings are usually `'${bike.model} ${bike.brand}'` → "Honda CG125". Do not "fix" one side without migrating the data.

## 8. Business rules & formulas

- **Installment calculation** (`core/utils/installment_calculator.dart`):
  `markup = percentage ? cashPrice×v/100 : v`; `grandTotal = cashPrice + markup`; `loan = max(0, grandTotal − down)`; `EMI` = loan/months rounded **up** to 100 (falling back to 50/10/1 so the plan keeps all months); the last installment is smaller (`lastInstallment`).
  Here `cashPrice` = `bike.cashSalePrice − discount`. The setting `AppSettings.emiRounding` is **ignored**. The default markup type in the New Sale form is **Fixed**.
- **Contract creation** (`NewSaleController._executeSale`): `firstDueDate` = same day next month (clamped), `totalPaid = downPayment`, `paymentsMade = 0` (it counts installments, not the down payment). A `Payment(isDownPayment: true)` is written. The bike is re-read inside the transaction with `claimBikeForSaleInTxn` (refuses a bike no longer in stock); its status becomes `installment` (or `sold` for cash). Invoices map Maker/Horse Power with `SalesController.invoiceBikeFields`.
- **Payment** (`InstallmentRepository.recordPayment`): rejects `<= 0` and over-payment; `totalPaid += amt`, `paymentsMade += 1`; `nextDueDate` and `status` come from `InstallmentSchedule` (slot = `firstDueDate + n months`, n from the outstanding balance), so late/partial/double payments land on the right month.
- **Overdue**: `updateOverdueContracts()` re-derives every open contract's status (overdue ↔ partiallyPaid/active) on each Installments load.
- **Legacy repair**: `repairLegacyData()` runs once per Installments screen open. It only re-derives `totalPaid`/`paymentsMade`/due date/status from payment records (`reconcileContracts`); it never rewrites `totalAmount` or the EMI.
- **Profit (Investment module)** uses cost recovery. An installment payment counts as profit only after cumulative `totalPaid` exceeds `bike.purchasePrice`. A cash sale's profit is `saleAmount − purchasePrice`.
- **Profit (Reports module)**: cash sale = amount received − purchase price; completed installment = total paid − purchase price (running installments are not counted yet). Over a contract's life this matches the Investment module. Net Profit = period profit − period expenses.
- **Capital pools**: `InvestmentService.getCategoryFinancials` computes `available = injected − withdrawn − Σbike.fundedBy<pool> + returns<pool>`. Funding is allocated in this priority: Personal → Partnership → Other → Loan (`InvestmentService.splitAcrossPools`), always **inside the write transaction** that saves the stock and its `bikePurchase` ledger row (`InventoryService.addBikeWithMedia`, `SupplierService.savePurchaseBatch` / `updateFullPurchaseBatch`; a batch edit counts back the funding of every original bike first). Sale and installment revenue is split back to the pools in proportion to the bike's `fundedBy*`.
- **Cash rule: nothing may spend more than the available cash** (`InvestmentService.getAvailableBalance`). Expenses go through `ExpenseService` (`features/reports/domain/`): it checks the cash, saves the `Expense`, and records a ledger withdrawal (`Investment.type = withdrawal`, `category = expense`, `expenseId` = the expense) taken from the pools Personal → Partnership → Other → Loan; edit adjusts it and delete gives the cash back. Never write `Expense` rows directly. Single-bike and batch purchases are checked against the cash (a batch edit only needs the *increase*), and raising a funded bike's purchase price needs the extra cash (`InvestmentService.ensureCashForPriceChange`). Expenses that were entered before this rule have no ledger row; `linkLegacyExpenses()` connects the ones copied by the old migration, the rest are left as they are.
- **Cash-sale witnesses** use `Witness.contractId = -sale.id`.
- **Sales tax** (`features/sales/domain/sales_tax_service.dart`, plan in `docs/plans/sales-tax.md`): off by default. All tax math is integer paisa (`SalesTaxService.quote`). `Sale`, contracts, payments and the Investment ledger hold **tax-exclusive** amounts; the tax lives only in `SaleTaxRecord`. Installments collect all tax upfront (`upfrontPaisa` = down payment + tax). Every sale goes through `SaleService.commit`, which re-quotes inside the write transaction and refuses a stale quote (`TaxValidationException`). Federal rules need a 13-digit STRN; for registered used/installment sales they also need a verified taxable value + reference. A taxed sale can only be undone with a reason and password (`reverseSaleInTxn(cancellation: ...)`); customer delete-with-history refuses it. A restore (backup or checkpoint) starts a new receipt series (`rotateReceiptSeries`). Liability = collections − cancellations − remittances (Reports → tax view). Remittances (tax paid to the authority) touch no cash or pool; they are recorded, edited and deleted with the password through `TaxRemittanceService` (`features/reports/domain/`), an edit keeps the row's uid.
- **Notifications**: alerts are critical when overdue or due today, and warning when due in 1–3 days. Up to 3 Windows toasts fire per check, at startup and every 6 h.
- **Papers**: dealer papers are collected from the supplier, customer papers are delivered to the buyer. `DashboardController.checkOverduePapers` shows an OS toast and a snackbar.

## 9. Shared widgets (`lib/app/core/widgets`)

| Widget | Purpose |
|---|---|
| `AppButton`, `AppCard` (hover state), `AppTextField`, `AppDialog` (Enter=submit/Esc=cancel intents) | base UI kit |
| `AppNotificationDialog` (static: showError/showWarning/showConfirmation/showOptionalFieldsWarning) | modal messages; "optional fields" dialog lets the user proceed with missing data |
| `AppToast` (static: showSuccess/showError/showInfo/showFinancial) | snackbar toasts |
| `AppProgressBar`, `StatusBadge`, `AppBikeImage`, `AppShowroomLogo`, `BlinkingFocusBuilder`, `ColorSkinSelector` | misc |
| `SidebarNavigation` | left nav; routes via `Get.offNamed` |

Contract statuses use `ContractStatusBadge` (`features/installments/presentation/widgets/progress_ring.dart`).

## 10. Features: controllers, state, widgets

State uses GetX `Rx` fields. Views are `GetView<T>` or `StatefulWidget`s that call `Get.find`/`Get.put`. Cross-screen refresh goes through `core/utils/data_refresher.dart` (`DataRefresher.refreshAll()`) and direct `Get.find<X>().load…()` calls.

### auth
- `AuthService` (GetxService): `currentUser: Rx<User?>`; `login`, `logout`, `checkSavedSession` (prefs `keep_logged_in`, `logged_in_user_id`), `updateCredentials`, `ensureDefaultUser`.
- `LoginController`: `isLoading`, `keepMeLoggedIn`, `obscurePassword`, `errorMessage`.
- Widgets: `LoginView`, `LoginCard`.

### dashboard
- `DashboardController`, state: `ownerName`, `ownerProfilePicPath`, `showroomName/Address/Phone`, `isLoading`, `totalDailySales`, `dailyGrowth`, `pendingInstallments`, `overdueInstallments`, `activeContracts`, `newContractsMonth`, `monthlyRevenue`, `revenueOnTrack`, `weeklySalesData`, `todaySalesCount`, `newModels*/preOwned*`, `totalAssetValue`, `totalAssetGrowth`, `totalInvestment`, `allocatedInvestment`, `availableInvestment`, `unitsInStock`, `lowStockAlert`, `totalInstallmentValue`, `netProfit`, `upcomingInstallments`.
  Methods: `loadAllDashboardData`, `loadKPIData`, `loadUpcomingInstallments` (active, partially paid and overdue contracts due within 7 days), `checkOverduePapers`. Owner name/photo follow `SettingsController` (no second copy).
- Data comes from `SalesService.calculateDashboardStats`, `getWeeklySalesData`, `getStockAllocation`, `getLowStockAlert` and `InvestmentService`.
- Widgets: `DashboardView`, `KpiSection`/`KpiCard`, `kpi_detail_dialogs.dart` (functions), `PerformanceChart`, `StockAllocationChart`, `InvestmentSnapshotWidget`, `QuickActionsRow`, `LiveTransactionFeed`, `UpcomingInstallmentsWidget`.

### procurement (suppliers & batches)
- `SupplierService` (`domain/supplier_service.dart`): supplier CRUD, `savePurchaseBatch`, `updateFullPurchaseBatch`, `deletePurchaseBatch` (also deletes the batch's bikes), `deleteSupplier` (cascade), `deleteSupplierOnly` (unlinks bikes).
- `SupplierController`: `suppliers`, `selectedSupplier`, `searchQuery`, `isNewSupplier`, `newSupplierProfilePic/CnicPic`, `editingBatch`, `purchaseDate`, `billImage`, `bikeEntries: RxList<BikeEntry>`, `totalBatchCost`. Also handles PDF export of suppliers.
- Widgets: `ProcurementView`, `AddStockView` (batch entry grid), `SupplierHistoryView` (+ private `_BikeDetailDialog`).
- Batch bikes are created with `cashSalePrice = 0`. The price must be set later in Inventory.

### inventory
- `InventoryService` (`domain/`): CRUD with duplicate engine/chassis checks.
- `InventoryController`: `bikes`, `isLoading`, `errorMessage`, filters `selectedBrand`, `selectedCC`, `selectedStatus` (default **'Available'**), `selectedCondition`, `selectedColor`, `selectedSkin`, `selectedDealerPapers`, `minPrice`, `maxPrice`, and `searchController`. The computed getter is `filteredBikes`.
  `loadBikes()` only loads; it does not modify bikes.
- Widgets: `InventoryView`, `BikeCard`, `BikeFilterBar`, `AddBikeDialog` (single bike, with optional capital use), `EditBikeDialog`, `BikeDetailDialog`.

### sales
- `SalesService` (`domain/`): `getAllSales` → `SaleCardData` (defined in `widgets/sale_card.dart`), dashboard stats, `deleteSaleWithCascade`.
- `SalesController`: `allSales`, `isLoading`, `selectedDateRange`, `selectedStatus`, `selectedCustomerPapers`, `searchQuery`.
- `NewSaleController` (about 1400 lines): `currentStep`, `selectedBike`, `selectedCustomer`, `isNewCustomer`, `customerProfileImagePath`, `customerCnicFront/BackPath`, `searchResults`, `isSearching`, `saleType`, `markupType`, `calculationResult`, `isProcessingSale`, `isCustomerPapersDelivered`, `customerPapersPromisedDate`, `availableBikes`, `expandedModel`. It also owns many `TextEditingController`s and `FocusNode`s (customer, witness 1/2, payment), with `FormNavigationManager` for Enter-to-next.
  Flow: `finalizeSale()` validates (blocking: cash amount, installment price/months/down payment/discount; customer and witness details are "optional" warnings) → photos copied into Media/ → `_executeSale()` (one Isar txn for the customer, bike, sale, contract, witnesses, down payment **and** investment revenue) → refresh controllers → success dialog / invoice PDF.
  The bike picker has its own list and search (`availableBikes`, `bikeSearchController`), independent of the Inventory screen filters.
- Widgets: `SalesView`, `NewSaleView`, `BikeSelector`, `CustomerFormStep`, `WitnessFormStep`, `PaymentPlanStep`, `CustomerPaperTrackingStep`, `PriceSummaryCard`, `SaleCard`, `SalesCardGrid`, `SalesFilterBar`, `SalesStatsRow`, `RecentSalesTable`, `CashSaleDetailDialog`, `InstallmentSaleDetailDialog`.

### installments
- `InstallmentRepository`: queries (`getContractsDueSoon`, `getUpcomingOrOverdue`), `recordPayment`, `adminCompleteContract` (paid or waived), `applyDiscountToContract(newRemainingAmount)`, `updateOverdueContracts`, `repairLegacyData` → `reconcileContracts`.
- `InstallmentsController`: `contracts: List<ContractDisplayData>`, `isLoading`, `selectedContractId`, `searchQuery`, `dateFilter`, `statusFilter`, `showDueThisWeek`. Has `downloadStatement` / `downloadAllStatements` (`StatementService`).
- Widgets: `InstallmentsView`, `CustomerCard`, `PaymentSummaryCards`, `PaymentTimeline`, `ProgressRing`, `RecordPaymentDialog`, `ApplyDiscountDialog`.

### customers
- `CustomerRepository`: `getAllCustomersWithTransactions` (defines `CustomerWithTransactions`), stats, add/update (CNIC uniqueness), `deleteCustomer` (only without sales), `deleteCustomerWithHistory`.
- `CustomersController`: `customers`, `isLoading`, `searchQuery`, `expandedCustomerId`, `selectedCustomer`, `totalCustomers`, `customerGrowth`, `activeInstallmentsCount/Value`, `pendingPaymentsCount`, `pendingPaymentsDueSoon`, `sortByDateDesc`, `sortByPriceDesc`.
- Widgets: `CustomersView`, `CustomerListSidebar`, `CustomerHistoryPanel`, `VehicleCard`, `AddCustomerDialog`, `TransactionDetailsDialog`. PDF/ZIP export goes through `CustomerExportService`.

### investment
- `InvestmentService` (GetxService, about 1370 lines): capital injection and withdrawal, bike/batch purchase records, sale and installment revenue, category financials, profit/ROI/assets, future installment payments and profit, KPI detail lists, one-time migrations (flags in SharedPreferences `investment_*_done`), `cleanupOrphanedInvestments`.
- `InvestmentController`: 20+ KPI `RxDouble`s (`totalCapital`, `availableBalance`, `totalProfit`, `roiPercentage`, `futurePayments`, `futureProfit`, `accumulatedLoss`, …), `categoryFinancials`, `investmentHistory`, `filteredHistory`, filters (`selectedTimeRange`, `selectedTransactionType`, `selectedSpecificMonth`, `searchQuery`), and form state (`selectedDate`, `selectedCategory`, `selectedWithdrawalSources`), plus `showTourRequested`.
- Widgets: `InvestmentView`, `InvestmentSummaryCard`, `InvestmentFilterBar`, `InvestmentHistoryCard`, `AddInvestmentDialog`, `KpiDetailDialog` (+ table cells), `kpi_detail_popups.dart` (functions).

### reports
- `ReportsRepository`: profit-by-model, monthly/daily/annual trends, stock distribution, expenses CRUD.
- `ReportsController`: `isLoading`, `selectedTab`, `filterMode` (monthly/yearly/allTime), `selectedMonth`, `selectedYear`, `totalRevenue` (**available cash**, shown on the "Available Cash" card), `totalExpenses` (expense records of the period), `netProfit` (period profit − expenses), `monthlyProfitData`, `stockDistribution`, `profitByBrand`, `revenueTrend`, `revenueChartFilter`, `yearlyBreakdownData`, `expenses`, `expenseCategories`.
- Widgets: `ReportsView`, `KpiSummaryCards`, `MonthlyProfitChart`, `RevenueLineChart`, `StockDistributionChart`, `ProfitSummaryTable`, `ExpenseTracker`. PDFs come from `ReportPdfService`.

### settings
- `SettingsController` (permanent, registered at startup): `isLoading`, `settings: Rxn<AppSettings>`, `selectedCategory`, `isExporting`, `isImporting`, `exportProgress`, `importProgress`, `isCompressingMedia`, `compressMediaProgress`, plus text controllers (owner name etc.).
  Methods: `saveSettings`, `updateOwnerName`, `uploadOwnerProfilePicture`, PDF location, `updateCredentials`, `replayWalkthrough`, `exportDatabase` / `importDatabase` (`BackupService`, `.showroompulse` ZIP, which also accepts legacy `.tahir`), checkpoints, `compressHistoricalMedia`.
- Widgets: `SettingsView`, `ProfileSettingsView`, `GeneralSettingsView`, `FinancialSettingsView`, `InventorySettingsView`, `DatabaseSettingsView`.

### sync (R1, PC side)
- `CloudRecords.snapshot(isar)` (`features/sync/domain/cloud_records.dart`): one `SyncRecord` per synced row for the cloud. Money in paisa (`…Paisa`), references by uid (`bikeUid`, cash-sale witness → `saleUid`), local ISO dates, no file names, paths, users or passwords. `Bike.model`/`brand` go out as `maker`/`variant`.
- `Publisher` (`features/sync/domain/publisher.dart`): one run at a time per database and workspace (a second run waits). `PublishRun.status`: `synced`, `offline`, `retryLater` (the cloud kept moving: not synced), `duplicateIds` (nothing sent), `heldAfterRestore` (the file `FileService.cloudPublishHoldMarker` exists after a backup restore, checkpoint restore or factory reset; nothing is sent until the owner releases it with `Publisher.releaseHold`). Sends only what changed since the last publish (`SyncStore.publish`, guarded by `changeSeq`), tombstones rows that are gone (own branches only), chunks of 400, resumes after a cut, and re-reads the cloud when its `changeSeq` is not the remembered one (restore, checkpoint, lost reply, new PC). Not wired to Firestore or the UI yet (Go Online).

### cloud (Go Online, R1, option A; plan §4.6)
- `CloudAccount` (`features/cloud/domain/cloud_account.dart`): sign up (showroom, owner, phone, email, password ≥ 8), verification **link** (not OTP; send again at most once a minute), `requestTrial` writes `trial_requests/<uid>`, `status()` re-reads Firebase and returns the `GoOnlineStep` (account, verifyEmail, requestTrial, waitingApproval, rejected + reason, wrongPc, upload, connected; offline keeps the last step). The workspace comes from the login's claims (read from the ID token: `IdTokenResult.claims` is null on Windows) and is kept in prefs `cloud_workspace`. Seams: `CloudAuth`, `TrialRequestStore`; real ones in `data/firebase_cloud.dart`.
- `CloudUpload` + `CloudTotals`: publish everything, read the cloud back, and compare stock, open contracts, outstanding installments, cash per pool and sales tax due (PC figures from the app's own sources, each record rounded to the paisa as its cloud record is; every row must match **exactly**, no tolerance). Before anything is sent it saves a full backup (`backup:`; the binding writes `ShowroomPulse/Backups/Before_Go_Online_<time>.showroompulse`); no backup, nothing sent (`CloudBackupException`). PC data is only read.
- `CloudConnection.store()`: the `FirestoreSyncStore` for the signed-in owner.
- **Cloud flows open inside Settings → Cloud, not as pages** (`CloudPane` + `CloudPaneHost`, `widgets/cloud_pane.dart`; real wiring `ensureCloudPane()` in `bindings/cloud_pane_binding.dart`): `CloudPane.goOnline()`, `pay([planId])`, `pair()`, `home()` slide the Cloud area from one flow to the next with a "Back to Cloud" button; a flow's controller is made on entry and deleted after its page fades out. The Dashboard banner first switches Settings to Cloud. There are no `/go-online`, `/cloud/pay` or `/cloud/pair` routes.
- Screen 2, the wizard (`CloudPane.goOnline`): `GoOnlineController` (`step`, `busy`, `error`, `info`, `offline`, `trialDays` from `billing/config`, `uploading`, `uploadResult`, `uploadError`; polls `status()` every 5 s while waiting for the link click or the approval; `canApprove` only when every total matches) and `GoOnlinePanel` (onboarding: a step bar on top, "Step n of 5" when narrow, the step below; keys `goOnline.*`). The Plan step shows the free trial as one card among the plans (`goOnline.plan.trial`, `goOnline.plan.<id>`, Lifetime prices); the choice is kept in prefs `cloud_chosen_plan` (also chosen on the Upgrade card). **A paid plan is paid first**: "Continue to payment" opens the Pay form inside the wizard (`paying`, `makePay`, `PayPanel(embedded: true)`); its Send writes the request with `planId`, `planName`, `amountPkr`, `method`, `tid`, `image` (`CloudAccount.requestTrial(payment:)`; a request still waiting can get its payment, "Pay now"). The License Manager shows it as "Paid first" with View receipt; "Payment OK, approve" = `SubscriptionRepository.startPaid` (paid from today, no free trial used) + claims. A login deleted online sends the PC back to the account step (`CloudAuthErrorKind.loginGone`); the Upgrade card asks Firebase (`checkStatus`) and shows the plans until approval. Opening Settings → Cloud while Go Online is half way goes straight back into the wizard at its step (`load(open: true)`; the paid plan is kept in prefs `cloud_paid_plan`). A decision is told once by a Windows notification (`CloudAccount.onDecision`, set in `initializeAsyncServices`; `NotificationService.showMessage`), also with the wizard closed: `CloudApprovalWatcher` (permanent) checks a waiting request every 2 min. The License Manager's REST client is a `ResilientClient` (30 s limit per call, a GET tried once more on a broken connection, writes never resent; idle connections closed after 3 s). Verify email and Waiting for approval have a Check button (`goOnline.checkNow`, `checkNow()`) and no spinner. Reopened, the wizard starts at the last step (`CloudAccount.lastStepKey`); the Upgrade card shows where it stopped. `GoOnlineBinding` wires Firebase, the PC id (`SignedLicense.deviceId`), `mainBranchUid` and the showroom settings. Opened from Settings → Cloud.
- Screen 1, Settings → **Cloud** (`CloudSettingsView`): `UpgradeCloudCard` + `UpgradeCloudController` (`stage` notStarted/inProgress/connected from prefs, `offer`, `offline`). `CloudOffer` (`domain/cloud_offer.dart`) reads the active `plans/*` in order and `billing/config` (trial days, Lifetime discount; a Lifetime license is `LicenseData.isLifetime`: plan `offline` running to `LicenseData.lifetimeUntil`, 31 Dec 2099, set by the License Manager's Lifetime period; an offline trial or fixed period is not Lifetime and gets no discount) through `PlanSource` (`FirestorePlanSource`). Plans and billing are readable **without** signing in (rules).
- **Plan categories** (owner decision 2026-12-06): `plans/<id>` is a category (Basic, Pro, Max; `order` = rank, higher is better) with `prices` per period (`monthly`, `sixMonths`, `yearly`; 0 = not sold), `phones`, `branches` (≤ 3), `staff`, `support` (normal/priority). The money rules live in `packages/showroom_domain` (`BillingPeriod`, `CloudBilling.quote`, `PaymentKind`), used by the app and the License Manager alike: the same category **renews** (runs on from the last paid day), a higher one mid-plan is an **upgrade** (the unused part of `pricePaidPkr` over `paidFrom`…`paidUntil` is the credit, the new plan starts today), a lower one waits for the last paid day (`lowerTooEarly`). `subscriptions/<ws>` keeps `planId`, `period`, `paidFrom`, `pricePaidPkr` (what the period is worth: money + credit), `phones`, `branches`, `staff`, `support`. `CloudPlanPicker` (period switch + category cards, keys `<prefix>.period.<p>` / `<prefix>.plan.<id>`) is shared by the Upgrade card, the wizard and Pay; the chosen period is kept in prefs `cloud_chosen_period`. Payment proofs and paid-first requests carry `period` (and proofs `kind`, `creditPkr`). Settings → Cloud online shows **Your plan** (badge, "Pro · Yearly", paid until + days left, features, Upgrade tiles with "Rs X today, Rs Y credit" → `CloudPane.pay(planId, period)`; "You're on the top plan" on the highest). Turn off Cloud remembers a paid plan (prefs `cloud_remembered_plan`): the card then offers "Turn Cloud on again", no trial. Old duration plans (Monthly, 6 Months, Yearly) are hidden, never deleted.
- Heartbeat for the phone (plan Task 1b): after a publish run that ended synced, `Publisher` writes `workspaces/<ws>.pcSeenAt` (server time), `pcCloudOn: true` and `publishedSeq` (the `changeSeq` of a complete round; the phone applies only complete copies). `WorkspaceStatus` (`domain/workspace_status.dart`) writes `pcCloudOn: false` before Turn off signs out, and `proofState` (`waiting` / `rejected` / `none`, with `proofAt`) when Pay sends a proof or `CloudStatusService` sees it change (prefs `cloud_proof_state_written`). A failed write never fails the publish or the payment. `tools/sync_spike/bin/ws_status.dart` shows these fields and the paired phones (read only).
- `CloudSyncService` (`domain/cloud_sync_service.dart`, permanent, registered at the end of `initializeAsyncServices`): publishes with `Publisher` at start, every 5 min, after the wizard's Approve, when the indicator is tapped and **on each change** (`CloudRecords.changes(isar)`: `watchLazy` on the 14 synced tables, never `PublishedRecord`/`PublishState`/`User`; sent 3 s after the last write, at most 30 s after the first; a change during a publish is sent right after it); offline or busy tries again after 1 min; only once `cloud_workspace` is set and `cloud_upload_approved_ws` holds **that same workspace** (`CloudAccount.uploadApprovedFor`; a new workspace after a delete asks the owner again). `state`: hidden, syncing, synced, offline, needsAttention (+ `message`, `lastSynced`). `SyncIndicator` (sidebar, compact; expanded on the Cloud card).
- Release after restore (`ReleaseRestoreDialog`, `widgets/release_restore_dialog.dart`): when a publish comes back `heldAfterRestore`, `CloudSyncService.held` has the reason (backup restore, checkpoint restore, factory reset). The dialog "Send this restored data online?" opens by itself once per session on the Dashboard (`maybePrompt` / `takeHeldPrompt`) and again from the sync indicator. Not now keeps it held; Send = `CloudSyncService.sendRestored` (`Publisher.releaseHold`, then a sync that makes the online copy the same as the PC). After a factory reset the button says Empty the online copy.
- Screen 5, Settings → Cloud once online (`CloudSettingsView` switches on `UpgradeCloudController.stage`): `CloudSubscriptionPanel` + `CloudSubscriptionController` (Pay / Renew → screen 3; Sync; **Phones**: the paired phones with Revoke and Pair a phone; **Back up this PC** = the same `.showroompulse` backup Settings → Database imports, saved in `ShowroomPulse/Backups/Backup_<time>`; the phones show used / limit (`subscriptions/<ws>.phones`, copied at payment; Pair a phone off when full); **Go Online again** when the online copy was deleted (`CloudAccount.forgetWorkspace`, then the wizard without the free trial: a paid plan makes a new workspace); **Turn off Cloud** = confirm, sign out, forget the subscription, indicator hidden, PC data untouched). `CloudStatusService` (permanent, started in `initializeAsyncServices`, every 6 h, after Approve): reads `subscriptions/<ws>` over REST (`CloudConnection.subscriptionReader`; the Firestore plugin on Windows keeps a token without the `ws` claim and gets 403), caches it in prefs `cloud_subscription`. `CloudSubscription.statusOn(day)` gives the kind (trial, trialEnding, unpaid, paymentPending, active, grace = 14 days after the last paid day with sync still on, expired, deleted), texts and the banner; a refresh still running when Cloud is turned off is dropped (`forget()` moves a generation counter); `CloudBanner` sits on the Dashboard and the panel.
- Screen 4, Pair a phone (`CloudPane.pair`, `PairPhonePanel`, `PairPhoneController`, `PairPhoneBinding`; from the wizard's Connected step and Settings → Cloud; keys `pair.*`): a one-time 6-digit code shown as a **QR and digits together** (`PairingCode`; the QR holds only `showroompulse://pair?code=…`), 10-minute countdown, New code. A phone (anonymous Firebase login) asks on `pairings/<code>`; the PC shows its name with **Allow** / **Deny**; Allow writes `workspaces/<ws>/members/<phoneUid>` (role `ownerPhone`) and marks the code paired in one commit (`CloudConnection.pairings`, REST). The phone also sends `phoneId` (a hash of its ANDROID_ID, `mobile/lib/data/phone_id.dart`); Allow revokes the same phone's older active entries in that commit, so a reinstalled phone is listed once. Phones read records, the workspace and the subscription only (`phoneOf` in the rules), never write; Revoke sets the member `revoked`. The plan's `phones` limits active phones (1 on the trial, `PairPhoneBinding.phoneLimit`). An unused code is removed when the screen closes; the nightly cleanup removes codes older than a day (`removeOldPairings`) and a deleted workspace takes its members with it.
- Screen 3, Pay / Renew (`CloudPane.pay`, `PayPanel`, `PayController`, `PayBinding`; opened from the panel and the banner, keys `pay.*`): choose a plan (Lifetime PCs see both prices), choose JazzCash / EasyPaisa / bank (accounts from `billing/config`, `PaymentAccounts`, set in the License Manager's Plans tab; a way left empty is hidden), type the **TID (required)**, attach a receipt picture (optional, `ReceiptImage.shrink`: JPEG ≤ 150 KB, ≤ 1000 px). `PaymentProof` goes to `payment_proofs/<ws>` over REST (`CloudConnection.paymentProofs`, one commit, `sentAt` = server time; the rules allow a new proof only when none is waiting). `CloudStatusService(readProof:)` merges the proof into the subscription (`CloudSubscription.withProof`): a sent proof shows as payment being checked, a rejected one shows its reason with Pay again. The developer checks it in the License Manager's Online tab ("Payments to check": View receipt, Accept = Mark paid for the plan and amount sent, Reject with a reason; `PaymentProofRepository` in `tools/license_admin`). The nightly cleanup first marks subscriptions with a waiting proof as payment pending and removes receipt pictures 30 days after the decision (`beforeCleanup`).
- Billing writes in `tools/license_admin` are **version-checked and all-or-nothing** (`DocStore.read` gives the Firestore `updateTime`, `DocStore.commit` with `DocWrite.set/delete(ifVersion:, mustNotExist:)`): a trial takes the subscription and its `trials/pc_…`, `trials/email_…` records in one commit (two Approves cannot both start one); Accept saves the paid period and the closed proof together (a retry never credits a receipt twice); the delete first marks the subscription `deleting` only if it is still due (a payment that landed after the cleanup's list wins), Mark paid is refused while `deleting`, and a delete cut off half way is finished by the next cleanup. A paid plan syncs 14 days after its last paid day (`Subscription.graceDays`, `syncUntil`). Business dates are Pakistan dates (`pakistanDate`), also on GitHub's UTC runners. Also (audit after 5713ce8): a payment proof waiting stops a delete (checked again after the showroom is marked `deleting`; then the delete is called off) and Delete now; a paid-first request starts its subscription paid in one commit, guarded by `paid_starts/<uid>_<request time>`, so two Approves make one; a decision on a proof is version-checked (a late Reject never undoes an Accept); Mark paid writes its `billing_log` line in the same commit, and the same `paymentId` (one per License Manager dialog) never credits twice; a plan edit keeps the old terms in `plans/<id>.history` and a payment gets the terms in force when it was sent; `syncUntil` is midnight in Pakistan (19:00 UTC the day before); the receipt picture of a paid-first request goes 30 days after the decision; Mark paid is refused after the online copy was deleted, which closes the owner's `trial_requests/<uid>` (`status: closed`, `deletedOn`) so the PC shows it (read when the subscription is refused) and may ask again (rules allow an update from `closed`).

### updates (Phase 5, Windows updater; plan §5, §12.1, §12.8)
- Version: `core/app_version.dart` (`AppVersionInfo.version/build`) must equal pubspec `version:` and `installer/setup.iss` `AppVersion` (`test/core/app_version_test.dart`; `license_admin release` refuses a mismatch). Bump all three for a release.
- Feed: `windows_release_channels/stable-x64.activeReleaseId` → `windows_releases/<id>` (public read). Only a manifest signed with the **update key** (`updatePublicKey` in `core/services/update/update_feed.dart`, private half `%USERPROFILE%\.showroom_pulse\update_signing.key`) and `status: published` is offered.
- `UpdateService` (`core/services/update/update_service.dart`, permanent, `start()` at the end of `initializeAsyncServices`): checks at start and every 6 h; `stage` idle/checking/upToDate/offline/available/downloading/verifying/ready/backingUp/updated/failed. Download to `%LOCALAPPDATA%\ShowroomPulse\update` (size and SHA-256 checked); **Restart to update** = `CheckpointService.beforeUpdate` (`Checkpoints/before_update_<v>_*.isar`, last 2 kept) → `update_job.json` + `run_update.ps1` → `AppShutdown.closeDatabaseChecked` → wrapper started through `cmd /c powershell` (`wrapperCommand`) → exit. Refused while a sale or backup runs (`updateBusyReason`). The wrapper waits for the app, re-checks the SHA-256, runs setup `/SILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS /LOG=`, writes `update_result.json` (exit code, `cancelled` on UAC 1223, error) and always starts the app again. At the next start `readLastResult` shows Updated (7 days) or the failure.
- UI: `UpdatePill` (Dashboard header) and Settings → **Updates** (`UpdatesSettingsView`). Installer: `AppMutex=ShowroomPulseInstance.win.mutex`.
- Decisions: Lifetime gets all updates free; the launch version is the oldest supported build.

### walkthrough
- `WalkthroughService` uses prefs `walkthrough_completed` and `walkthrough_completed_<tab>`. `WalkthroughController` has `currentPage`.
- Widgets: `WalkthroughView`, `IntroSlide`, `CoachMarkOverlay` (custom painter), `CoachMarkTarget`, `InvestmentIntroOverlay`.

## 11. Tests

**Before changing code, read [docs/testing/TESTING_GUIDE.md](docs/testing/TESTING_GUIDE.md): it lists the tests you must write for each kind of change** (money, installments, sales, deletes, new DB fields, PDFs, dialogs, ...).

```bash
flutter test                      # whole suite (~690 tests, about 3 min)
flutter test test/core            # services, utils, PDFs
flutter test test/features/<x>    # one feature
cd packages/showroom_domain && dart test   # domain package (~48 tests, not run by flutter test)
cd packages/showroom_license && dart test  # license format and policy (~20)
cd packages/showroom_sync && dart test     # sync client, authority, publish, in-memory store (~32)
cd packages/showroom_firestore && dart test  # Firestore REST store, codec, ID-token client (~14)
cd tools/sync_spike && dart test           # live only: SYNC_SPIKE_LIVE=1 runs the Firestore store on a scratch area
cd firebase/rules_test && npm test         # Firestore rules on the emulator (needs Java: JAVA_HOME = Android Studio jbr)
cd tools/license_admin && dart test        # license admin tool, showroom, plan, subscription, trial request and payment proof repositories, Auth admin, billing races (~133)
cd tools/license_manager && flutter test   # License Manager UI, including the Plans and Online tabs (~37)
```

- `test/helpers/test_env.dart` → `TestEnv.create()` gives each test a temp root folder, a **real Isar DB** (it loads `libisar.dll` from the `isar_community_flutter_libs` package), `FileService` and `IsarService` registered in GetX, and mocked SharedPreferences. Fixtures: `addBike`, `addCustomer`, `addContract`. Always `tearDown(() => env.dispose())`.
- `test/helpers/pump.dart` → `pumpWidgetInApp(tester, widget)` wraps a widget in `GetMaterialApp` with the app theme on a 1400×900 window.
- Widget tests that touch Isar must run DB calls inside `tester.runAsync(...)` (see `test/widgets/login_flow_test.dart`).
- Logic lives in services/repositories or in `static` helpers on controllers (for example `NewSaleController.installmentBlockingError`, `SalesController.invoiceDataFor`), so it can be tested without UI.
- Workflow used on this repo: write the failing test, watch it fail, then fix (TDD).

## 12. Core helpers added during the bug-fix pass

| Helper | Use it for |
|---|---|
| `packages/showroom_domain` | Business rules with no Flutter/GetX/Isar: `InstallmentCalculator`, `InstallmentSchedule` (over `ContractTerms`), `CapitalPools.split`, `TaxCalculator`, and the stored enums (`ContractStatusEnum`, `MarkupType`, `InvestmentCategoryEnum`, `TaxPriceMode`, `TaxScope`). Models implement its interfaces and re-export its enums. Change a rule here, test-first with `dart test`. See `docs/plans/spike-s2-domain-package.md`. |
| `core/utils/installment_schedule.dart` (re-exports the package) | **All** due-date, remaining-installment, arrears and status math. Never derive due dates from the payment date. |
| `features/sales/domain/sale_reversal.dart` → `reverseSaleInTxn` | Undoing a sale anywhere (sales delete, customer delete). |
| `features/sales/domain/sale_service.dart` → `SaleService.commit` | Saving a sale (customer, bike, contract, witnesses, revenue, tax receipt) in one transaction. |
| `data/models/isar_schemas.dart` → `allSchemas` | The one schema list used by `IsarService` and `BackupService`. |
| `core/services/pdf_output.dart` | Folder and unique file name for every generated PDF/ZIP. |
| `core/services/media_path_repair.dart`, `features/inventory/domain/bike_data_repair.dart`, `core/services/sync_key_repair.dart` | Idempotent startup repairs for data written by older versions. |
| `FileService.bikeMedia(stored)` / `resolveMediaIn` | Turning a stored media filename (or legacy absolute path) into a path for widgets. |
| `core/utils/app_restarter.dart` | Restarting the app (works with the single-instance guard). |
| `core/utils/app_shutdown.dart` | Exiting the app (closes Isar, then exits). Never call `exit(0)` directly. |
| `core/widgets/sidebar_navigation.dart` → `performLogout` | Logging out (ends the saved session too). |

## 13. Conventions & gotchas for agents

1. **Run `build_runner`** after any change to an `@collection` model, **without `--build-filter`** (a filtered run with `--delete-conflicting-outputs` deletes the other models' `*.g.dart`). A new collection goes in `allSchemas`, mixes in `SyncKeyed` (unless it is local only, like `User`) and is added to `SyncKeyRepair`. Then also update `BackupService` (`_xToMap` + deserializer). Export and import are hand-written per field, so new fields are silently dropped.
2. **Isar transactions**: keep file I/O and network calls out of `writeTxn`. Do not fire un-awaited reads (`loadInvestmentData()`) from inside a txn.
3. **Do not persist absolute paths.** Store the filename and resolve it with `FileService`. Never `put()` an object whose image fields were rewritten for display.
4. **Isar filter precedence**: wrap `or()` chains in `.group(...)` when they are combined with other conditions.
5. Undo a sale only through `reverseSaleInTxn` (frees the bike, removes contract/payments/witnesses/revenue). Sold bikes cannot be deleted directly.
6. Controllers are often created ad hoc with `Get.put` inside views or `build()` methods. Check `Get.isRegistered` before you assume a controller exists.
7. UI text is English. Currency is shown as `Rs` with lakh grouping (`PriceFormatter.formatPKR`).
8. Firebase config is in `lib/firebase_options.dart`. Licensing: signed licenses are issued with `tools/license_admin` (private key in `%USERPROFILE%\.showroom_pulse`, never in the repo; see `docs/plans/spike-s4-signed-license.md`). Old PCs need Firestore doc `allowed_devices/<MOTHERBOARD-UUID>` with `active: true`.
9. Files end with `// Authored by: Moazzam Samoo`. Keep that footer.
10. Project docs live in `docs/` (see `docs/README.md`). Keep only `README.md` and `AGENTS.md` at the repo root.
11. **Read-only license:** every user write (add/edit/delete of bikes, sales, payments, expenses, capital, suppliers, customers) starts with `SignedLicense.ensureWritable()`. Add it to any new write entry point; `test/core/license/read_only_guard_test.dart` lists them. Every button that opens an add/edit/delete form also starts with `if (!licenseAllowsWrite()) return;` (`core/license/license_notice.dart`), so a read-only user sees "License expired" before any form; `test/core/license/write_entry_guard_test.dart` lists those files.
