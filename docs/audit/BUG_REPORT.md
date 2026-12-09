# Showroom Pulse: Deep Code Audit & Bug Report

**Date:** 2026-11-22 · **Branch:** `main` (with uncommitted changes) · **Scope:** all 174 Dart files (~48.6k lines) in `lib/`, plus `flutter analyze` and `flutter test`

## Summary

| Severity | Count | Meaning |
|---|---|---|
| 🔴 Critical | 13 | Build broken, data loss, or wrong money figures in normal use |
| 🟠 High | 23 | Wrong results or crashes in common flows; security weaknesses |
| 🟡 Medium | 20 | Edge cases, performance, maintainability |

**Tooling results**
- `flutter analyze`: **380 issues**, including **1 compile error** (C1), 16 real warnings (unused imports/vars, dead code) and 279 `withOpacity` deprecations. There are also 6 `use_build_context_synchronously` hits (`kpi_detail_dialogs.dart:24,60,103,145`, `new_sale_controller.dart:1000`, `coach_mark_overlay.dart:66`).
- `flutter test test/unit`: **4/4 pass**. Only `InstallmentCalculator` is covered, and `test/widget_test.dart` is a placeholder. No test covers payments, sales, backup or investment math.

**The biggest themes**
1. **Backup and restore are not safe.** Fields are missing from exports, restore wipes data before it validates the backup, and checkpoint restore does nothing.
2. **Installment schedule math is inconsistent.** Contract creation, the payment code and the "repair" code each assume different meanings of `paymentsMade` and `totalAmount`, and the repair code runs on every screen load.
3. **Deletes do not cascade consistently.** Deleting bikes, sales, batches, suppliers or customers leaves orphan contracts, ghost bikes and phantom revenue.
4. **Paths leak into the DB.** Absolute paths get persisted, so images break after the folder rename, a restore, or a move to a new PC.
5. **Profit has three different definitions** (Investment module, Reports module, Dashboard), and they disagree.

---

## Fix status (branch `appBugsFixes`)

Every bug below was fixed test-first (a failing test was written and watched fail before the fix), except where noted.
The suite went from 4 tests to **239 passing tests**, and `flutter analyze` reports 0 errors.

| Bugs | Status | Commit |
|---|---|---|
| C1 | ✅ Fixed | `0b9d96e` |
| C2, C3, H13 | ✅ Fixed (restore builds a validated DB first and snapshots the live DB) | `97be3d6` |
| C4, M3, H18, H19 | ✅ Fixed (staged checkpoint is applied on startup; restart helper) | `f68d554` |
| C7, C8, C9, H8, M12, M13 | ✅ Fixed (`InstallmentSchedule`; EMI rounded **up**) | `39f1840` |
| C10, C11, H9, M8 | ✅ Fixed (`reverseSaleInTxn`; sold stock cannot be deleted) | `272aa17` |
| C13 | ✅ Fixed (unique+replace index removed; duplicate check in service) | `03e50bd` |
| C5, C6, H14 | ✅ Fixed (`MediaPathRepair` runs on startup) | `cd28a08` |
| H10, H11, H12 | ✅ Fixed | `09d6080` |
| C12, H1, H17 | ✅ Fixed (startup repair moves old batch papers to dealer fields) | `caf9ace` |
| H2, H3, H4, H5, H6, H7, M7 | ✅ Fixed (one profit definition from money received) | `53f2d25` |
| H21 | ✅ Fixed (salted hashes, lockout, current password required) | `4c9ce0c` |
| M6, H22, M14, M20 | ✅ Fixed | `ef529cb` |
| H15, H16, M16 | ✅ Fixed | `7cde5ec` |
| H20 | ✅ Fixed (device-bound cache token; **first start after update needs internet once**) | `8c341c3` |
| M4, M5 | ✅ Fixed | `89cabef` |
| M9, M10, M11 | ✅ Fixed | `b4a1934` |
| M1, M2, M15, M17, H23 | ✅ Fixed (no unit test: app lifecycle / UI wiring) | `bdb7ed0` |
| M18 (ad-hoc `Get.put`), M19 (migration flags in prefs) | ⏸ Not changed (architecture-level; low risk) | — |

### Bugs found while fixing (not in the original audit)

| # | Problem | Fix |
|---|---|---|
| N1 | A new customer saved without a CNIC was looked up by `''` and **overwrote the previous CNIC-less customer** (two people merged) | Blank CNIC gets a unique `NO-CNIC-…` placeholder (`b4a1934`) |
| N2 | Sale revenue was silently skipped when `InvestmentService` was not registered yet | Registered on demand, written in the sale transaction (`7cde5ec`) |
| N3 | Deleting an unsold bike refunded its capital **before** checking whether the delete was allowed | Status check runs first (`272aa17`) |
| N4 | Customer screens showed no bike photos (raw filenames were opened as paths) | Resolved through `FileService.bikeMedia` (`cd28a08`) |
| N5 | Statements and customer exports went to the user's **Downloads**, ignoring the PDF location setting; a second report on the same day **overwrote** the first; the customer profile PDF needed **internet** for its font | `PdfOutput` for all PDFs, time-stamped names, offline font fallback (`0be0c42`) |
| N6 | Customer statement PDFs counted only the **down payment** as paid for installment purchases | Rows use the contract's total paid (`879514f`) |
| N7 | Payment dialog suggested a full EMI for the smaller last installment, which the over-payment check then rejected; the dialog accepted 0 | Suggests the amount due capped to the balance; validates > 0 and ≤ balance (`159bb0b`) |
| N8 | Progress "4/12" counted payment records (two half payments showed 2/12) | Counts fully paid installments from the schedule (`159bb0b`) |
| N9 | A cash sale with an empty/zero amount was only a warning, so the bike was sold for Rs 0 | Blocked (`67e1054`) |
| N10 | The dark/light choice was never applied on start, and the dashboard toggle did not save it | Saved theme applied at startup, every change saved (`67e1054`) |
| N11 | A supplier with an Urdu-only name mapped to the `Suppliers` folder itself, so deleting them **deleted every supplier's media**; same-name suppliers shared one folder | Hash folder for such names, shared folders kept (`84da993`) |

| N12 | **Expenses ignored the cash.** The Expense tracker saved any amount (Rs 85,00,000 of expenses with Rs 8,30,000 cash) and never reduced the cash; the one-time migration had only copied the *old* expenses into the ledger | `ExpenseService`: cash check, ledger withdrawal linked by `Investment.expenseId`, edit/delete keep cash right, dialog shows available cash and the error inline (`a211176`) |
| N13 | Raising a funded bike's purchase price spent more capital with no cash check | `ensureCashForPriceChange` (`a211176`) |
| N14 | Editing a purchase batch compared the **whole** batch price with the cash (its bikes are already paid for), so lowering a price could be refused | Only the increase is checked (`a211176`) |

### Project review of 2026-12-03 ([PROJECT_REVIEW_2026-12-03.md](PROJECT_REVIEW_2026-12-03.md))

| # | Problem | Fix |
|---|---|---|
| R1 | Two expenses saved at the same moment could both pass the cash check (cash went negative) | Cash check, pool split and writes in one write transaction; withdrawals re-check each pool inside the transaction (`05d4076`) |
| R2 | Two payments at the same moment could overpay a contract | Contract re-read and balance checked inside the transaction (`05d4076`) |
| R3 | A restore that failed while switching media left the restored database live | Media failure rolls back the media folder **and** the database snapshot; failure-injection tests (`43138ba`) |
| R4 | A rejected single-bike add (duplicate engine) overwrote the existing bike's photos | `InventoryService.addBikeWithMedia`: duplicate check before any file; photos removed again if the save fails (`ba23857`) |
| R5 | Replacing a funded batch bike with a same-price bike saved it unfunded | `SupplierService` counts back the funding of the whole original batch and must fully fund the edited batch, inside the transaction (`8926eab`) |
| R6 | A sale wrote the bike object held by the screen (could sell a bike twice or overwrite newer edits) | `claimBikeForSaleInTxn` re-reads the bike in the sale transaction and refuses one not in stock (`44ad3b7`) |
| R7 | Deleting a cash sale left its `contractId = 0` payment row | New cash sales write no such row; reversal removes the old ones (amount + sale time) (`44ad3b7`) |
| R8 | Invoices printed horse power as maker (new sale) or the full name as horse power (history) | One mapping: `SalesController.invoiceBikeFields`, PDF reads `bikeHorsePower` (`df86b25`) |
| R9 | Changing a batch's supplier left its invoice in the old supplier folder | Invoice moved after the edit is saved (`FileService.moveInvoice`) (`8926eab`) |
| R10 | Purchase ledger rows were written after the stock was saved; installment revenue could be skipped | Single-bike, batch and installment money records are written in the same transaction (`ba23857`, `8926eab`, `05d4076`) |
| R11 | Weak local security | PBKDF2 password hashes (`v3$…`, old ones upgrade on login, checked off the UI thread) and a lockout kept in SharedPreferences (`4a9a0e2`). **Not changed (owner decision):** first-run default login `admin/admin123`, unencrypted backup ZIPs, no expiry on the offline license cache |
| R12 | Scalability | `DataRefresher.refreshAll` can be awaited and logs failures (`88f7a6d`). Per-record queries in Sales/Customers/Investment left as they are until profiled with real data |

**Second review pass** (after the fixes): dialogs, controllers and screens were checked again, and N7–N11 above came out of it. Areas checked with no new problems: withdrawals and capital, the expense tracker, sales filters, sale/customer detail dialogs (they reload the bike from the DB before saving), the discount dialog, and navigation arguments.

**Known, intentionally left:**
- Purchase/selling price 0 on a manually added bike is still only a warning. The design allows entering prices later.
- The Dart package and exe are still named `tahir_showroom`.
- M18 and M19 are unchanged.

---

## 🔴 Critical

### C1. App does not compile (uncommitted change)
- **Where:** `lib/app/features/settings/presentation/widgets/profile_settings_view.dart:117`
- **What:** `_handleProfilePicUpload()` was changed to take no parameters, but the button still calls `_handleProfilePicUpload(settings)`. Error: `extra_positional_arguments`.
- **Fix:** `onPressed: _handleProfilePicUpload,`

### C2. Backup silently drops bike paper-tracking data
- **Where:** `core/services/backup_service.dart:362-390` (`_bikeToMap`) and `:663-692` (`_mapToBike`)
- **What:** `isDealerPapersCollected`, `dealerPapersPromisedDate`, `isCustomerPapersDelivered` and `customerPapersPromisedDate` are never serialized.
- **Scenario:** The user exports a backup and restores it. Every bike now shows its papers as pending, and all promised dates are gone.
- **Fix:** Add the four fields to both mappers. Add a round-trip test (export → import → deep-equal).

### C3. Restore wipes all data before it knows the backup is valid
- **Where:** `backup_service.dart:223-263` (`_importV2`) and `:269-313` (V1)
- **What:** The order is close Isar with `deleteFromDisk: true` → delete `Database/` → delete `Media/` → extract → reopen → deserialize. Any exception during deserialization lands in `catch`, which only reopens an **empty** DB. For example, an old backup with a missing non-null field throws a cast error. Nothing is rolled back, and no safety snapshot is taken first.
- **Scenario:** A slightly malformed or old-format backup destroys the whole showroom database and media.
- **Fix:** Fully parse and validate the JSON first. Restore into a temp directory and Isar instance. Swap directories only on success. Always copy the current DB to `Checkpoints/pre_restore_*.isar` before swapping.

### C4. "Restore from checkpoint" never restores anything
- **Where:** `core/services/checkpoint_service.dart:125-158`, `settings/.../settings_controller.dart:466-499`
- **What:** The checkpoint is copied to `RestoreStaging/database/default.isar`, but **no code anywhere reads `stagingPath` at startup** (grep shows only the definition). After the "restart", the old DB loads and the user believes they rolled back.
- **Also:**
  - The live Isar is closed at step 1. If a later step throws, the app keeps running with a closed DB, so every screen crashes.
  - The restart calls `Process.start(Platform.resolvedExecutable)` and then `exit(0)`. The new process can hit `WindowsSingleInstance` while the old one is still alive and exit immediately, which leaves no app running.
- **Fix:** In `FileService.init()` / `IsarService.init()`, if `RestoreStaging/database/default.isar` exists, move it over `Database/default.isar` before `Isar.open`, then delete the staging folder. Restart through a helper or a delayed relaunch.

### C5. Witness CNIC photos are never saved into app storage
- **Where:** `sales/.../new_sale_controller.dart:865-866, 885-886`. `FileService.saveWitnessImage` (`file_service.dart:209`) is **never called**.
- **What:** `Witness.cnicFrontFilename/BackFilename` store the **original file-picker path** (for example `C:\Users\…\Downloads\IMG_1234.jpg`). Display works only while that file still exists.
- **Scenario:** The user cleans up Downloads, restores on another PC, or exports a backup. All witness CNIC images are lost, because they are not inside `Media/` and so are not in backups either.
- **Fix:** Call `saveWitnessImage` for front and back with distinct names (`witness{n}_front.jpg`, `witness{n}_back.jpg`; the current helper uses one name per witness). Store only the filename. Migrate existing absolute paths.

### C6. Absolute file paths get written into the database
- **Where:**
  - `inventory/.../inventory_controller.dart:111-121` rewrites `imageFilename` and `purchaserCnicFront/BackFilename` to full paths **on the live Isar objects**.
  - These same objects are then `put()` by `updateBikePrice` (`:296`), `markDealerPapersCollected` (`:398`), `markCustomerPapersDelivered` (`:417`), `updateBikePaperStatus` (`:437`) and `updateBikeDetails` (`:314`).
  - `new_sale_controller.dart:469-473` does the same. The New Sale picker also uses `InventoryController.bikes`, and `_executeSale` puts `selectedBike` (`:764-770`).
  - `AppSettings.showroomLogoPath` and `ownerProfilePicPath` are absolute by design (`file_service.dart:242-306`, `dashboard_controller.dart:224-275`).
- **Why critical:** `FileService._resolveRootPath` (`file_service.dart:50-71`) **renames `Documents/TahirShowroom` → `Documents/ShowroomPulse`** on the first run after the rebrand. Every absolute path already stored still points at `TahirShowroom\…`, so images, the logo and the profile picture break immediately after the upgrade. They break the same way after restoring a backup on a different Windows user or PC.
- **Fix:** Never mutate model objects for display. Use a view model or resolve paths in the widget. Add a one-time migration that strips any stored absolute path down to `p.basename`. Store the logo and profile picture as relative names.

### C7. The "legacy repair" runs on every Installments load and corrupts contracts
- **Where:** `installments/.../installments_controller.dart:108-111` (called from `loadContracts`, which `updateSearch` triggers on **every keystroke** at `:231-234`). The repair itself is `installment_repository.dart:409-495`.
- **What:**
  1. `fixOverpaymentAndRounding` ceils the EMI to a multiple of 50 and sets `totalAmount = downPayment + EMI × months`. `applyDiscount` (`installments_controller.dart:325-328`) stores an **unrounded** EMI (`remaining / monthsRemaining`), so the next load rewrites `totalAmount` with the *original* months. That **erases or distorts the discount** and can even raise the total.
     *Example:* total 210,000, down 30,000, 12 months, 4 paid. The user discounts the remaining balance to 100,000 with 8 months left, so the EMI becomes 12,500 and the result is fine. The user discounts to 100,000 with 7 months left: EMI 14,285.71 → 14,300, so the total becomes 30,000 + 14,300 × 12 = **201,600** instead of 180,000.
  2. Contract creation sets `paymentsMade = 1` for the down payment (`new_sale_controller.dart:832`), but the repair sets `paymentsMade` = the count of non-down payments, which is 0. The meaning flips after the first visit. `paymentsRemaining`, `months` on completion, and the discount months all depend on it.
  3. It runs one write transaction per contract list load, plus N+1 queries per contract, on every search keystroke.
- **Fix:** Run each repair **once**, behind a versioned flag stored in the DB rather than prefs. Pick one definition of `paymentsMade` (installments excluding the down payment). Round the discounted EMI consistently and store a `scheduleTotal`, or never recompute `totalAmount` from EMI × months.

### C8. Due dates follow the payment date, not the schedule
- **Where:** `installment_repository.dart:277-285`, `new_sale_controller.dart:809-830`
- **What:** `nextDueDate = DateTime(lastPayment.year, lastPayment.month + 1, dayOfMonth)`.
  - Paying **late** (the March EMI paid on April 5) makes the next due date May, so a whole installment silently disappears from overdue tracking.
  - A **partial** payment pushes the due date forward a full month.
  - Paying **two** EMIs at once advances only one month.
  - `dayOfMonth` comes from `now + 30 days`, so it can be 29–31. `DateTime(2026, 2, 31)` overflows to **March 3**, and the dates drift from then on.
- **Fix:** Derive the schedule from `firstDueDate + n months`, clamped to the month's last day. Compute `installmentsCovered = floor((totalPaid − downPayment) / EMI)`, then set `nextDueDate = schedule[installmentsCovered]`.

### C9. EMI is rounded but the contract total is not, so contracts never close or are overpaid
- **Where:** `core/utils/installment_calculator.dart:52-56`, `new_sale_controller.dart:824-827`
- **What:** `monthlyEMI = round(loan/months, 100)` while `totalAmount = grandTotal` stays unrounded.
  *Example:* loan 100,000 over 12 months gives EMI 8,333 → 8,300, and 12 × 8,300 = 99,600. After all 12 EMIs, **Rs 400 is still outstanding**. The contract stays `partiallyPaid` or `overdue` and keeps raising alerts. Rounding up gives the opposite case, where the customer overpays on the last EMI.
- **Also:** The Settings value "EMI rounding" (`AppSettings.emiRounding`) is ignored (comment at `:53-55`).
- **Fix:** Either make the last installment `total − EMI × (months − 1)`, or set `totalAmount = down + EMI × months` at creation and show the rounding difference as markup.

### C10. Sold and installment bikes can be deleted, which orphans sales and contracts
- **Where:**
  - The delete button is shown for **every** bike: `inventory/presentation/views/inventory_view.dart:315`. `InventoryController.deleteBike` (`:466`) does not check status.
  - Batch delete deletes all bikes in the batch, sold ones included: `procurement/domain/supplier_service.dart:198-227`.
  - Batch edit deletes bikes that were removed from the grid: `:271-273`.
  - `deleteSupplier` cascades into all of the above: `:71-88`.
- **Effects:**
  - The sale **vanishes** from the Sales list, because `sales_service.dart:72-73` skips the row when the bike is null.
  - The contract **vanishes** from the Installments list (`installments_controller.dart:131`), but it is still counted in Dashboard pending, Investment future payments and notifications.
  - The bike's `fundedBy*` disappears, so **Available Capital jumps up** by the purchase cost even though the money was spent and the sale revenue was already returned.
- **Fix:** Block deletion when `status != available`, or route it through a full cascade that reverses the sale first.

### C11. Deleting a sale leaves its revenue and profit in the Investment ledger
- **Where:** `sales/domain/sales_service.dart:441-450`
- **What:** Investment rows are matched with `descriptionContains("Sale ID: …")` OR `descriptionContains(chassis)`. But `recordBikeSaleRevenue` writes the description `"Cash Sale Revenue — <bike>"` and stores `saleId` in a field, so **neither pattern ever matches**. Installment revenue rows (`type == installmentPayment`) are never deleted at all. Without `.group()` the and/or precedence is also wrong.
- **Also:** `bike.dateSold` and the customer-paper fields are not reset.
- **Effect:** After deleting a sale, profit, ROI and available cash stay inflated permanently.
- **Fix:** Delete with `saleIdEqualTo(sale.id)` for cash sales, and with `installmentContractIdEqualTo(id)` for installment sales.

### C12. Inventory "brand/model swap migration" mutates the DB on every load and can flip-flop
- **Where:** `inventory/.../inventory_controller.dart:72-101`
- **What:** On **every** `loadBikes()`, any bike whose `brand` (the horse-power field) contains a maker name is swapped with `model`. The list includes `'other'`, `'ravi'` and `'metro'`, but **not** `'hi speed'` or `'pak hero'` (both are defaults in Settings). A second heuristic swaps when the model contains "70", "110", "125" or "150".
- **Scenarios:**
  - HP = "Other": the bike swaps → brand becomes "Honda" → it swaps back next load, and so on forever.
  - Maker "Hi Speed" with HP "SR 70": never fixed.
  - A maker field typed as "Road Prince 70": wrongly swapped.
- **Fix:** Turn this into a one-time, flagged migration with an explicit maker list taken from `AppSettings.bikeBrands`, or delete it.

### C13. Adding a supplier with an empty or duplicate CNIC silently deletes another supplier
- **Where:** `data/models/supplier.dart` has `@Index(unique: true, replace: true) cnic`. `supplier_service.dart:24` `createSupplier` does no duplicate check. Supplier CNIC is only an "optional" field (`supplier_controller.dart:328`).
- **What:** With `replace: true`, Isar **deletes the existing supplier** that has the same CNIC. Two suppliers saved without a CNIC both have `""`, so the second one wipes the first.
- **Effects:** The first supplier disappears from Procurement. Its batches lose the supplier link, and editing such a batch crashes at `supplier_service.dart:238` (`batch.supplier.value!.name`).
- **Fix:** Remove `replace: true`, treat an empty CNIC as `null` (make the field nullable), and check for duplicates with a clear error.

---

## 🟠 High

| # | Problem | Where | Effect / scenario |
|---|---|---|---|
| H1 | Batch "papers received" is saved into the **customer** paper fields instead of the dealer paper fields | `supplier_controller.dart:507-508, 578-579` | The dealer-papers filter is wrong for all batch bikes. The dashboard warns "Customer Papers Overdue" for bikes nobody has bought yet. The values are then overwritten at sale time. |
| H2 | Reports compute profit from the **current listed** `bike.cashSalePrice`, not from the amount actually received | `reports_repository.dart` (`getTotalRevenue`, `getProfitByBrand`, `getDailyRevenueTrend`) | Batch bikes have `cashSalePrice = 0` (`supplier_controller.dart:504`). Selling one for cash gives profit = **−purchasePrice**. Selling above the list price ignores the premium. Editing a price after the sale rewrites history. |
| H3 | Three different "profit" and "revenue" definitions | Reports `reports_controller.dart:82-84`: the "Revenue" card = `getAvailableBalance()`, "Expenses" = withdrawals. Investment = cost-recovery. Dashboard = `receivedAmount` sums | The numbers on different screens contradict each other. The `Expense` collection (Reports → Expense tracker) is **never subtracted** from any profit or cash figure. |
| H4 | Waived contracts count the full markup as profit | `reports_repository.dart` (installment branch uses `totalMarkupAmount` for any `completed`) | Profit is overstated by the waived balance. |
| H5 | The Dashboard "Upcoming installments" list shows only `status == active` | `dashboard_controller.dart:309-312` | After the first EMI a contract becomes `partiallyPaid`, and overdue ones become `overdue`. Both disappear, which hides exactly the customers who need follow-up. |
| H6 | The Dashboard "overdue" count is wrong | `sales_service.dart:266-272` | Every contract whose **first** due date has passed counts as overdue, which after month 1 is nearly all of them. |
| H7 | Dashboard stock allocation ignores the `condition` field | `sales_service.dart:349-369` | "Pre-owned" is always 0%, even though `BikeConditionEnum.usedBike` exists. |
| H8 | Isar and/or precedence in "Due this week" | `installment_repository.dart:54-61` | `dateBetween AND active OR partiallyPaid` returns **every** partially-paid contract regardless of date and excludes overdue ones. Wrap the or-chain in `.group()`. |
| H9 | "Delete customer with history" leaves ghost bikes and revenue | `customer_repository.dart:382-416` | Bikes stay `sold` or `installment` with no sale attached, so they can never be sold again. Investment rows remain. The media folder remains. |
| H10 | Editing a customer's CNIC orphans their photos and can overwrite another customer's photos | `customers_controller.dart:331-382` | Images live in `Media/Customers/<CNIC>/`, and the folder is not renamed. New images are written to the **new** CNIC folder *before* the duplicate check, so a typo matching an existing CNIC overwrites that customer's photos. The in-memory object is mutated before validation. |
| H11 | Batch save writes images before the duplicate check | `supplier_controller.dart:510-512` | A duplicate engine number **overwrites the existing bike's photo** (`bike_<engine>.jpg`) and then the save fails. |
| H12 | Supplier invoices are saved under *today's* date folder but looked up by `purchaseDate` | `file_service.dart:388-414` vs `:428-432` | A backdated batch never finds its invoice. Separately, `deleteBatchDirectory` / `renameBatchDirectory` act on the whole date folder, so deleting one batch also deletes **other batches' invoices** from the same day. |
| H13 | Zip-slip in restore | `backup_service.dart:956-967, 289-298` | Archive names are joined without normalization, so a crafted backup with `media/../../…` writes files anywhere the user can write. Reject entries whose normalized path escapes the target directory. |
| H14 | Slow file I/O inside the Isar write transaction | `new_sale_controller.dart:734-759` | Image decode and compression hold the DB write lock for seconds. Customer photos are overwritten even if the transaction later fails. |
| H15 | Sale and investment writes are not atomic | `new_sale_controller.dart:912-946`, `inventory_controller.dart:246-260`, `supplier_controller.dart:521-539` | If the revenue or purchase record fails, the error is only logged, so the sale exists but the ledger is wrong. |
| H16 | Two capital ledgers that disagree | `investment_service.dart:365-376` (`getTotalAllocated` uses Investment rows) vs `:434-543` (`getCategoryFinancials` uses `bike.fundedBy*`) | Editing a bike's purchase price (`inventory_controller.dart:325`) does not reallocate `fundedBy*` or the Investment row. A single-bike add blocks on insufficient capital, but a batch add allows a deficit. |
| H17 | The New Sale bike picker inherits Inventory screen filters | `new_sale_controller.dart:206-213` (uses `InventoryController.filteredBikes`) | If Inventory was left on "Cash Sold", a brand, or a price filter, New Sale shows "No available bikes". |
| H18 | The restore dialog can crash | `settings_controller.dart:377` | `backupDate.substring(0, 10)` throws a RangeError when the manifest has no date (`'Unknown'` is 7 characters). `(v as int)` at `:355` throws on a malformed manifest. Cancelling the picker leaves the "Reading backup file…" text on screen (`:338-341`). |
| H19 | After a restore nothing reloads | `settings_controller.dart:416-423` | Every controller keeps stale lists, and `AuthService.currentUser` points at an object from the old DB. The user is only told "please restart". Force a restart or call `DataRefresher.refreshAll()` and re-login. |
| H20 | License check is weak and intrusive | `core/license/device_license.dart`, `main.dart:120-128` | The authorization is a plain bool in SharedPreferences (an editable JSON file), so it is easy to bypass. A PowerShell failure returns the shared id `UNKNOWN_DEVICE_ID`. Every window focus (throttled to 10 s) runs PowerShell plus a network call. A transient `false` from Firestore swaps the whole app to the Unauthorized screen mid-form and **discards unsaved work**. |
| H21 | Authentication weaknesses | `features/auth/data/auth_service.dart` | Default `admin / admin123` with no forced change. Unsalted SHA-256. Different messages for "User not found" and "Invalid password" (username enumeration). No lockout. `updateCredentials` needs neither the old password nor a duplicate-username check, so the unique index throws an unhandled exception. |
| H22 | Notifications are noisy and wrong for arrears | `core/services/notification_service.dart` | The amount shown is always one EMI, even when several months are overdue. Up to 3 OS toasts plus an in-app toast fire on every launch and every 6 h. Clicking a toast navigates but does not show or focus a window hidden in the tray. `localNotifier.setup` is called twice (`main.dart:49` and `:23`). |
| H23 | Settings and Dashboard keep separate copies of owner state | `dashboard_controller.dart:29-33, 188-300` vs `settings_controller.dart:76-140` | Changing the owner name or photo in Settings does not update the Dashboard greeting until it reloads. There are two separate upload implementations. |

---

## 🟡 Medium / Low

| # | Problem | Where |
|---|---|---|
| M1 | `TahirShowroomApp.build()` re-runs `Get.config`, `InitialBinding().dependencies()` and `Get.addPages` on every rebuild, for example on each theme change | `main.dart:255-331` |
| M2 | `onWindowClose` → `exit(0)` instantly: no Isar close and no last checkpoint. Tray "Exit" uses `destroy()` instead | `main.dart:223-226, 245` |
| M3 | Checkpoint change-detection compares DB **file size**. Isar files grow in pages, so edits often leave the size unchanged and weekly checkpoints get skipped indefinitely. Dates come from the file mtime | `checkpoint_service.dart:58-67, 94-99` |
| M4 | Backup builds the whole ZIP in memory (`readAsBytes`, `ZipEncoder().encode`). A large `Media/` folder risks OOM, and the build happens before the save dialog (wasted work on cancel) | `backup_service.dart:75-113` |
| M5 | `compressHistoricalMedia` re-encodes already-compressed JPEGs on each run (generation loss), and writes JPEG bytes into `.png` files such as the logo, which loses transparency | `file_service.dart:505-541` |
| M6 | `formatLakhWords(199600)` → `"1 LAC 100K"`. `_decimalPart(0.999)` → `"100"` | `core/utils/price_formatter.dart:52-74, 45-48` |
| M7 | Maker/HP labels inverted: `bikeMaker: bike.brand` (`sales_service.dart:170`); `"Horse Power: ${bike.model}"` shows the maker (`installments_view.dart:628`); `getLowStockAlert` groups by maker | see AGENTS.md §7 |
| M8 | `Bike.dateSold` is never set, so any "sold on" logic falls back to the sale record | model field unused |
| M9 | Bike price 0 or missing is only an "optional" warning, so an installment sale can be created at price 0 | `new_sale_controller.dart:550-558` |
| M10 | Witness 1 is saved if a name exists; witness 2 only if name **and** CNIC exist. Inconsistent | `new_sale_controller.dart:855, 874-875` |
| M11 | Hard-coded monthly revenue target of Rs 8,400,000 for "on track" | `sales_service.dart:297` |
| M12 | `recordPayment` does not validate `amount > 0` or `amount ≤ remaining`, so overpayment is silently accepted | `installment_repository.dart:118-188` |
| M13 | `_refreshInvestmentKPIs()` launches un-awaited reads from **inside** `writeTxn` | `installment_repository.dart:185, 250, 272` |
| M14 | `SettingsRepository.getSettings` creates a default row if none exists. Concurrent first calls can create two `AppSettings` rows, and many callers use `.first` | `settings_repository.dart` |
| M15 | Overdue-paper "Don't show again" is in memory only and resets on restart | `dashboard_controller.dart` (`dismissOverduePapers`) |
| M16 | `getCategoryFinancials` filters investments by date but **not** bikes, so date-filtered views can show a negative or meaningless "available" | `investment_service.dart:434-543` |
| M17 | Duplicate class name `StatusBadge` (`core/widgets/status_badge.dart` and `installments/widgets/progress_ring.dart`) | import collisions |
| M18 | `Get.put(InventoryController())` inside `BikeSelector.build`, and `Get.put(SupplierService())` in a field initializer: ad-hoc DI and lifecycle | `bike_selector.dart:18`, `supplier_controller.dart:63` |
| M19 | One-time migration flags live in SharedPreferences, not the DB. After a restore, uninstall or reinstall they may run or be skipped incorrectly | `investment_service.dart:1099-1120` |
| M20 | A stale comment says "TEMPORARY: changed 3 → 30 for testing" while the code uses 3 | `notification_service.dart:79` |

---

## Recommended fix order

1. **C1** (build). Fixing it is a one-line change.
2. **Data-safety pass:** C3, C2, C4, C13, H13, plus a backup round-trip test.
3. **Installment engine rewrite:** C7, C8, C9, H8, M12. Write unit tests first, covering schedule, late, partial and discount cases.
4. **Delete cascade service:** C10, C11, H9 (one place that reverses a sale correctly).
5. **Path hygiene:** C5, C6, H10, H11, H12, with a one-time DB migration to filenames.
6. **One profit definition** shared by Dashboard, Reports and Investment: H2, H3, H4, H5, H6.
7. Then security (H20, H21), notifications (H22) and the Medium list.
