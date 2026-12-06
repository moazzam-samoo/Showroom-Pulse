# Testing Guide: what tests to write when you change something

Read this before you change code. It says **which tests you must write for the kind of change you are making**, and how to write them in this repo.

Run everything with `flutter test` (about 1.5 minutes, ~360 tests) and `flutter analyze` (must stay at 0 errors and 0 warnings in app code). The shared rules package has its own suite: `cd packages/showroom_domain && dart test` (~48 tests). `flutter test` does not run it.

A change to installment, schedule, pool or tax math goes into `packages/showroom_domain`: write the failing package test first, then keep the app test that covers the same rule green.

---

## 1. Rules

1. **Test first.** Write the test, run it, and watch it fail for the right reason. Then write the fix. A test that has never failed proves nothing. (The `test-driven-development` skill in `.claude/skills/` describes the loop.)
2. **Use the real database.** `TestEnv.create()` gives every test a real Isar DB in a temp folder. Do not mock the DB, services or repositories.
3. **Every bug fix gets a test that fails without the fix.** Name it after the behaviour ("an expense above the cash is refused"), not the function.
4. **Put the logic where it can be tested.** Logic belongs in a service, a repository, or a `static` helper (for example `NewSaleController.cashBlockingError`, `ExpenseTracker.amountError`). Do not leave it inside a `build()` method or a button callback.
5. **Never write money or date code without edge cases** (section 4).
6. **Keep the tests green before you commit:** `flutter test`, `flutter analyze`, and `dart test` in `packages/showroom_domain`.

---

## 2. How to write a test here

```dart
import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  test('what should happen', () async {
    final bike = await env.addBike(purchase: 100000, price: 150000);
    final customer = await env.addCustomer();
    final contract = await env.addContract(bike: bike, customer: customer);
    // ... call the real service / repository, then read the DB back
  });
}
```

| Need | Use |
|---|---|
| Real DB, temp folder, `FileService` + `IsarService` | `TestEnv.create()` (`test/helpers/test_env.dart`) |
| Sample bike / customer / installment contract | `env.addBike`, `env.addCustomer`, `env.addContract` |
| A widget inside the app theme (1400x900 window) | `pumpWidgetInApp(tester, widget)` (`test/helpers/pump.dart`) |
| A controller | `Get.put(TheController())` (not `TheController()`: `onInit` builds its dependencies) |
| DB calls inside a widget test | wrap them in `tester.runAsync(() async { ... })` |
| Things the real app registers at startup | `Get.put(...)` them yourself (`SettingsController`, `NotificationService`, `ThemeService`, `WalkthroughService`) |

**Tricks that saved time**
- *Stub first.* To see a test fail for the right reason, add the new method with the **old behaviour** (an empty body or a `// stub`), run the test (RED), then implement.
- *Repeat the odd case twice.* A bug that flips state on each call (for example swapping two fields) hides when you run it an even number of times.
- *Check "nothing was saved".* When an action is refused, assert that the DB is unchanged, not only that an error came back.
- Windows paths: in Dart use a raw string for a backslash (`r'C:\x'`). In Python scripts that edit `.dart` files, build a backslash with `chr(92)`.
- Calls such as `AppNotificationDialog.showError` or `Get.dialog` need a `GetMaterialApp`. Return an error message from the logic and show it in the UI, so the logic stays testable.

---

## 3. If you change X, write these tests

### Anything that spends or moves money (expenses, purchases, withdrawals, price edits)
The rule: **nothing may spend more than the available cash.** Test every one of these:
- an amount **within** the cash works, and the cash drops by exactly that amount
- an amount **exactly equal** to the cash works
- an amount **above** the cash (by Rs 1) is refused, with a message that names the available cash
- when it is refused, **nothing is saved** (no record, no ledger row, cash unchanged)
- **two** actions together cannot pass the cash. Start them with `Future.wait([a(), b()])`, **not** one after the other: a test that awaits the first one never finds the race. The check, the pool split and every write must be inside **one** `writeTxn`
- **zero and negative** amounts are refused
- **editing**: raising within the free cash works, raising above it is refused and the old value stays, lowering gives cash back, changing only the text does not move cash
- **deleting** gives the cash back
- old records created before a rule existed still open, edit and delete
- the **dialog** shows the available cash and shows the error **inline** without closing (widget test)
- the money record (ledger row) is written **in the same transaction** as the thing it pays for (bike, batch, expense, payment)
- batch edits: replace a funded bike with a new one at the same price while free cash is 0: the new bike must be fully funded
- see: `features/reports/expense_service_test.dart`, `widgets/expense_tracker_test.dart`, `features/investment/investment_service_test.dart` (groups "cash guard", "withdrawals"), `features/inventory/inventory_add_bike_test.dart`, `features/procurement/batch_funding_test.dart`

### Installments, EMI, due dates, statuses
Put the math in `core/utils/installment_schedule.dart` / `installment_calculator.dart` and test:
- first, middle and last installment (the last one is smaller)
- a **late** payment, a **partial** payment, **two installments at once**, an over-payment (refused), and **two payments at the same moment** (`Future.wait`) cannot overpay
- due date on the **31st** (February, 30-day months), leap year, December to January
- a **discount** in the middle of a plan, and the repair that runs on screen load (it must not change totals)
- zero down payment, down payment bigger than the price, 1 month, 36 months
- status: active, partially paid, overdue, completed, waived
- see: `core/installment_schedule_test.dart`, `core/installment_calculator_test.dart`, `features/installments/installment_repository_test.dart`, `widgets/record_payment_dialog_test.dart`

### A new sale, or anything in `NewSaleController`
- what **blocks** the sale (no price, 0 amount, bad months, down payment too high) and what is only a warning
- the sale, bike status, contract, witnesses, payment **and revenue record** are saved together (a failure leaves nothing half-saved)
- a customer without a CNIC never overwrites another customer
- the bike is **re-read inside the transaction**: a bike sold or deleted since it was picked is refused, and two sales of one bike at the same moment give one sale
- the invoice shows Maker = `Bike.model`, Horse Power = `Bike.brand`, the same on the new-sale and sales-history invoices
- photos are copied into `Media/` before the transaction, and only filenames are stored
- see: `features/sales/sale_validation_test.dart`, `features/sales/bike_picker_test.dart`, `features/sales/sale_commit_test.dart`, `features/sales/invoice_bike_fields_test.dart`

### Sales tax (`SalesTaxService`, `SaleService.commit`, receipts)
- money is **integer paisa**: check add-on (gross = net + tax) and tax-included (gross = entered price exactly) over many random prices, with percentage and fixed rules together
- `Sale`, contract, payments and Investment rows stay **tax-exclusive**; the tax is only in `SaleTaxRecord`
- a quote made before a rate, STRN or bike-price change is **refused** and nothing is written (no sale, no receipt, receipt counter unchanged)
- receipt numbers are unique under `Future.wait` and never reused after a cancel or a restore (new series)
- installments: all tax upfront, EMI from the tax-exclusive total, later payments do not touch the receipt
- a taxed sale needs a reason to cancel; customer delete-with-history refuses it; the cancelled receipt is kept
- backup round-trip keeps receipts; a tampered receipt makes the import fail with live data kept
- see: `features/sales/sales_tax_test.dart`, `features/sales/sales_tax_simulation_test.dart`, `features/sales/sale_service_test.dart`, `widgets/tax_settings_section_test.dart`

### Anything that deletes
- deleting a sale: the bike is free again, and the contract, payments, witnesses and **revenue/profit records are gone** (use `reverseSaleInTxn`)
- a **sold** bike, or a batch/supplier that contains one, **cannot** be deleted
- deleting a customer with history leaves no ghost bikes
- deleting never removes other records or other people's files (a supplier with an Urdu name once removed every supplier's photos)
- see: `features/sales/sale_deletion_test.dart`, `core/file_service_test.dart`

### A new or changed database field (`@collection` model)
1. `dart run build_runner build --delete-conflicting-outputs` (then undo line-ending-only changes in the other `*.g.dart` files).
2. Add the field to **both** mappers in `BackupService` (`_xToMap` and the deserializer). Export and import are hand-written, so a forgotten field is silently lost.
3. Write a **backup round-trip test** that sets the field, exports, wipes, imports and reads it back (`core/backup_service_test.dart`).
4. Old data: decide what the field is for records that already exist, and test that case.

### Profit, reports, dashboard numbers
There is **one** definition of profit: cash sale = received - purchase price; completed installment = total paid - purchase price. Test:
- a cash sale, a discounted sale, a sale above the list price, a bike whose list price is 0
- a completed installment, a **waived** one, and a running one (not counted yet)
- the month/year filter edges (first and last day of the month)
- net profit = profit - expenses of the same period
- the screen numbers agree with each other (Reports, Dashboard, Investment)
- see: `features/reports/reports_repository_test.dart`, `features/dashboard/dashboard_stats_test.dart`

### Files, photos, folders, PDFs
- the DB stores **filenames only**; a stored absolute path from an old version is still found (`FileService.resolveMediaIn`)
- paths never escape the target folder (zip-slip), and one record can never point at the root folder
- file names are unique, so a second report on the same day does not overwrite the first
- a save that is **refused** (duplicate engine, not enough cash) never overwrites or leaves behind a photo; an invoice follows its batch to a new supplier/date
- **every PDF generator** needs a test that creates the file, checks it starts with `%PDF-`, and checks it is saved by `PdfOutput`
- see: `core/media_path_repair_test.dart`, `core/pdf_services_test.dart`, `core/pdf_reports_test.dart`

### Backup, restore, checkpoints
- a **corrupt** backup must leave the current data and media untouched
- a valid backup replaces data and media; a safety snapshot of the old DB is kept
- a failure **in the middle** of the swap (use `BackupService.debugFailAt`) puts back the old database **and** the old media
- a staged checkpoint is applied on the next start
- see: `core/backup_service_test.dart`, `core/checkpoint_service_test.dart`

### Login, passwords, license
- wrong user and wrong password give the **same** message; lockout after 5 failures, and it **survives a restart** (new `AuthService` instance)
- old password hashes (legacy, `v2`) still work and are upgraded to `v3` (PBKDF2)
- logout ends a saved "keep me logged in" session
- the license cache is bound to the device, and an unknown device id is never authorized
- see: `features/auth/*`, `core/device_license_test.dart`

### A dialog, form or widget
- extract the validation into a `static` function and unit-test it (zero, negative, empty, too big, exact limit)
- widget test: what it shows, what happens on a valid value (callback gets the right values, dialog closes), on an invalid value (error text, dialog stays open, callback **not** called)
- a list of selectable `ListTile`s inside a coloured container must be wrapped in `TileListSurface` (`widgets/list_tile_material_test.dart`)

### Cloud billing in `tools/license_admin` (trials, payments, the nightly delete)
- Every write that can meet another process (the License Manager and the nightly cleanup, or two clicks) is a version-checked `DocStore.commit`. Write a test in `test/billing_races_test.dart` style: run the other action in the middle with a hook store (after a `list`, before a `delete`), and check the end state.
- A retry after a lost reply (`commit` applied, then an error) must not apply twice, and a failure before the write must leave nothing.
- Dates: use `pakistanDate`; test a clock in the hours 19:00–23:59 UTC (the next day in Pakistan).

### Text, money and number formatting
- `core/price_formatter_test.dart`, `core/formatters_test.dart`: lakh grouping, rounding carry-over (1,99,600 is "2 LAC"), negative values, 0, very large numbers, CNIC and phone masks while typing

### Alerts and notifications
- overdue shows **all** missed installments; due soon (1 to 3 days); completed contracts are ignored; critical alerts sort first (`core/notification_service_test.dart`)

### Startup repairs and migrations
- make them **idempotent** and test that running twice changes nothing (`core/media_path_repair_test.dart`, `features/inventory/bike_data_repair_test.dart`, `ExpenseService.linkLegacyExpenses`)

---

## 4. Edge-case checklist (copy into your test list)

**Money:** 0, 1, negative, exactly the limit, limit + 1, a very large number, decimals (0.5), two actions in a row.
**Dates:** day 1, day 28/29/30/31, February in a leap year, 31 December, first and last day of a month, "today".
**Text:** empty, spaces only, very long, Urdu/non-Latin letters, the same name twice.
**IDs (CNIC, engine, chassis):** empty, duplicate, duplicate inside one batch, changing it on an existing record.
**Records:** none, one, many; a record created by an older version of the app; a record whose related record was deleted.
**Failure:** the action is refused or throws. Is the DB exactly as before?

---

## 5. Before you commit or release

```bash
flutter analyze        # 0 errors, 0 warnings in app code
flutter test           # all green
```
Then run the app (`flutter run -d windows`) and click the screens you touched. Watch the console for `EXCEPTION CAUGHT` (layout and widget-tree errors only show up there). For a release: `flutter build windows --release`, then compile `installer/setup.iss`.

---

## 6. Known gaps (no automated test yet)

Be honest about these when you touch them, and test by hand:
- Whole-screen tests for each main screen. A test that opened all of them hung, so they are checked by running the app. Single widgets and dialogs are tested.
- The full `NewSaleController._executeSale` run end to end (only its static helpers and the DB rules are tested).
- Calls that open a dialog or a toast (`AppNotificationDialog`, `Get.dialog`): they need a `GetMaterialApp`, so the message is tested but not the popup.
- Windows-only parts: tray, window close, single-instance guard, PowerShell device id, OS notifications, Firebase.
- The walkthrough / coach-mark overlay.
- Hand-check the flows that touch several modules: new sale -> installment payment -> report -> backup -> restore.

---

## 7. Test map

| Folder | What is covered |
|---|---|
| `test/core/` | schedule and EMI math, formatters, backup/restore, checkpoints, files and media repair, PDFs, license, notifications, shutdown |
| `test/features/auth/` | login, passwords, lockout, logout |
| `test/features/customers/` | customer statement rows |
| `test/features/dashboard/` | dashboard statistics |
| `test/features/installments/` | payments, discounts, repair, status queries |
| `test/features/inventory/` | startup repair of bike data |
| `test/features/investment/` | pools, profit, ROI, cash guard |
| `test/features/procurement/` | suppliers, duplicate numbers, batch entry, batch cash |
| `test/features/reports/` | profit and expense rules, expense service, reports controller |
| `test/features/sales/` | validation, bike picker, deleting a sale, sale commit, sales tax and its simulations |
| `test/features/settings/` | settings row, backup info |
| `test/widgets/` | core widgets, feature widgets, dialogs, login flow, theme |
| `test/helpers/` | `TestEnv`, `pumpWidgetInApp` |

## 8. Live simulation on real Firebase (cloud features)

Every cloud screen or feature is also checked live, from the Windows build, with a dummy owner (`sim-…@example.com`; no mail is ever sent to it). Unit tests use fakes; this proves the real Firebase Auth, Firestore, security rules and the License Manager's logic work together.

```bash
bash tools/license_admin/tool/go_online_sim.sh closed   # before the new rules are published
bash tools/license_admin/tool/go_online_sim.sh open     # after firebase/firestore.rules is published
bash tools/license_admin/tool/go_online_sim.sh wizard   # screen 2: the Go Online wizard driven by taps
bash tools/license_admin/tool/go_online_sim.sh upgrade  # screen 1: plans before sign-in, sync indicator
bash tools/license_admin/tool/go_online_sim.sh subscription  # screen 5: trial, export, trial end (rules stop sync), paid, turn off
bash tools/license_admin/tool/go_online_sim.sh pair          # screen 4 with a simulated phone (anonymous login): deny, allow (reads, cannot write), phone limit, revoke
bash tools/license_admin/tool/go_online_sim.sh change        # publish on each change: an edit and a new bike reach the cloud by themselves
bash tools/license_admin/tool/go_online_sim.sh restore       # release dialog: held after a backup restore, Not now (nothing sent), Send (online copy = PC)
bash tools/license_admin/tool/go_online_sim.sh payment       # screen 3: proof with TID + picture, rules refuse a 2nd/self-paid/other proof, rejected (reason), sent again, accepted
```

- Owner side: `integration_test/go_online_live_test.dart` (in-memory settings and a temp database: the real app's data on the PC is never touched). It prints `SIM_WAIT=<step>` and waits.
- Developer side: `tools/license_admin/tool/go_online_sim.dart` (`verify`, `ask`, `approve`, `reject`, `expire`, `paid`, `show`, `cleanup`), only for `sim-…@example.com` logins. The script runs each step when asked (3 tries) and **always** runs `cleanup`, which checks that nothing is left.
- A screen phase pumps the real view (`testWidgets`) and drives it by its `Key('goOnline.…')` keys; verification mail is replaced by a no-op (`_NoMailAuth`), everything else is real.
- A new cloud screen adds its steps to both files. Security checks use plain REST calls with the owner's real token and expect 403 (`_Raw` in the test).
