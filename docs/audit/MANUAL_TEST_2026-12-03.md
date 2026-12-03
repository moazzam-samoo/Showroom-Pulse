# Manual test run, 2026-12-03 (fresh install)

The whole app was tested by hand, one screen at a time, starting from empty data.
Bugs are only written down during the run. They are all fixed together at the end, test-first.

## Steps

| # | Area | Status |
|---|---|---|
| 0 | Clean data (fresh install) | done (old data moved to `Documents\ShowroomPulse_old_2026-12-03`) |
| 1 | Launch: license, splash, walkthrough, first login (admin / admin123) | OK (license, walkthrough, login, empty dashboard) |
| 2 | Settings: profile, showroom info and logo, financial defaults, inventory lists, change password | OK |
| 3 | Investment: capital injection (each pool), withdrawal, history and filters | OK |
| 4 | Procurement: add supplier (photos, CNIC), purchase batch, cash guard, edit batch, bill image | in progress: supplier, batch (19,60,000 → 15,10,000), price edit (→ 15,00,000), duplicate engine/chassis message OK; bike removal pending |
| 5 | Inventory: set sale prices, add single bike (new and used), edit, filters, details, delete | pending |
| 6 | Sales: cash sale, installment sale, witnesses, papers, invoice PDF, sale details, delete sale | pending |
| 7 | Installments: payment, partial and late payment, discount, admin complete, statements PDF | pending |
| 8 | Customers: history, edit, PDF/ZIP export, delete | pending |
| 9 | Sales tax: enable, taxed cash and installment sales, receipt, cancel, remittance, CSV | pending |
| 10 | Reports: profit, charts, expenses (cash guard), PDF | pending |
| 11 | Dashboard: KPIs, quick actions, upcoming installments, alerts | pending |
| 12 | Database: backup export/import, checkpoints, restart, logout, tray, exit | pending |

## Bugs found

| ID | Step | Screen | What happened | Expected | Severity | Status |
|---|---|---|---|---|---|---|
| M1 | 3 | Investment → Withdraw dialog (`add_investment_dialog.dart:287-312`) | Debug log: "ListTile background color or ink splashes may be invisible" (5 times). The withdrawal-source `CheckboxListTile`s sit in a coloured `Container` with no `Material` in between, so hover and click highlights do not show. Found in the log, not seen by the tester. | Checkboxes show a hover/click highlight; no framework assertion | Low | fixed: the checkbox column sits on a transparent `Material` (`test/widgets/dialog_framework_errors_test.dart`) |
| M2 | 4 | Every `AppDialog` (`core/widgets/app_dialog.dart:122-130`), e.g. Add Supplier | Debug log: "The Scrollbar's ScrollController has no ScrollPosition attached." The `Scrollbar` has `thumbVisibility: true` but no `controller`, and on Windows the `SingleChildScrollView` inside is not the primary scroll view, so the always-visible thumb cannot attach. Found in the log on run 2. Check the other bare `Scrollbar`s too (`customer_history_panel.dart:139`, `customer_list_sidebar.dart:112`, `inventory_view.dart:299`). | One shared `ScrollController` for the Scrollbar and the scroll view; the thumb shows on long dialogs | Low | fixed: `AppDialog` content is `_DialogScrollBody`, which owns one controller for both (test reproduces the error on the Windows platform). The other three `Scrollbar`s have no `thumbVisibility`, only follow scroll notifications and never logged the error; left as they are |
| M3 | 4 | Probably `AppDialog` closing (same moment as M2) | Debug log: "Failed assertion: framework.dart line 5340: `_lifecycleState != _ElementLifecycle.defunct`". No stack trace (Flutter prints only the first error in full). It appeared between M2 scrollbar errors, so it is most likely the scrollbar's post-frame check running on a dialog that was already closed. Seen again with the same pattern every time: two scrollbar errors when a dialog opens, then one defunct assertion. Re-check after M2 is fixed; if it remains, find the widget that updates after dispose. | No assertion when a dialog closes | Low (until shown otherwise) | fixed with M2 (test: a long dialog opens, scrolls and closes with no framework error). The test could not reproduce M3 on its own, so confirm in the app that the log stays clean when a dialog closes |
| M4 | 4 | Procurement → Add/Edit Supplier dialog (`supplier_history_view.dart:809-832`) | Saving a supplier with a CNIC that another supplier already has: nothing visible happens and the dialog stays open. The log shows `Unhandled Exception: Invalid argument(s): Supplier "Abbas Khan" already has CNIC 41949-2939293-2` (3 times, once per Save click). `executeSave` is a `void async` function with no try/catch around `createSupplier` / `updateSupplier`, so any save error (duplicate CNIC, file or DB error) is swallowed. | An error dialog: "Supplier Abbas Khan already has this CNIC"; dialog stays open so the user can fix it | Medium | fixed early on request: save wrapped in try/catch, "Supplier Not Saved" dialog with `SupplierController.saveErrorMessage` (`test/features/procurement/supplier_save_error_test.dart`); confirmed in the app by the tester |

Severity: **High** = wrong money or lost data, **Medium** = a feature does not work, **Low** = looks wrong or confusing text.
