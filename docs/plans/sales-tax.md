# Sales tax: implementation and test plan

**Status:** planned, not started · **Updated:** 2026-12-03 · **Branch base:** `appBugsFixes` after `29265c3`

This plan replaces the first draft. It was checked against the code after the 2026-12-03 review fixes ([PROJECT_REVIEW_2026-12-03.md](../audit/PROJECT_REVIEW_2026-12-03.md)), split into four releases, and changed in the places listed in §9.

---

## 0. Before any code: questions for the accountant

These are legal questions, not code questions. The answers can change the rule model, so **R2 does not start until they are answered and written into §10.**

1. Does the FBR **electronic invoicing** order apply to this showroom? If yes, an offline-only release is not enough and "FBR submission happens outside the app" is not an acceptable boundary.
2. What rate and basis apply to new motorcycles (is the 18% template right, or does a retail-price or other basis apply)?
3. Is tax charged on **used** bikes, and when may the margin method be used?
4. Must the buyer's **CNIC** (or NTN) be printed on the receipt?
5. On an installment sale, is it correct to collect **all** tax upfront, or must it follow each installment?
6. What must a tax receipt show (STRN, receipt number format, buyer details, per-line tax)?

The 18% rule shipped in the app is an **inactive template** only. The app does not decide what is legally due.

---

## 1. Feature behaviour

**Settings → Financials → Taxes.** The owner turns `Apply Taxes` on or off and adds, edits, enables, disables or removes tax rules.

- **Default Off.** Existing installs and old backups open with taxes Off and behave exactly as today.
- **On:** every *new* sale is evaluated against the active rules. **Off:** new sales get zero tax. Saved receipts never change.
- **Enabling requires** a pricing mode, at least one active rule and, if a federal sales tax rule is active, a 13-digit STRN.
- **Unlock once.** Opening the Taxes section asks for the current account password once (`AuthService.verifyPasswordAsync`). The section stays unlocked until the user leaves Settings. Not on every edit.
- **Last active rule.** To disable or remove it, `Apply Taxes` must be switched off first.

**Rule fields:** name (unique, not blank), classification (federal sales tax / other), percentage or fixed PKR amount, bike scope (new / used / both), sale scope (cash / installment / both), and for percentages a basis of `Sale Price` or `Verified Taxable Value`. Two active federal sales tax rules may not overlap in bike scope × sale scope. Different taxes may apply to the same sale.

**Pricing mode:**
- `Add Tax on Top`: the bike price is **net**; tax is added at checkout.
- `Tax Included`: the bike price is **gross**; tax is taken out of it.

Changing the mode shows a preview of how existing list prices will be read for future sales before it is saved.

**Verified taxable value.** For rules with that basis (e.g. used bikes or installments, as the accountant decides), checkout asks for the accountant-confirmed value and a reference. A verified value of 0 also needs a reference. Bike condition alone never selects the margin method.

**Release boundary.** Offline calculation, recording collections, receipts, tax history, CSV, liability tracking. FBR submission, statutory credit notes, input-tax credit and remittance happen outside the app (subject to §0 question 1).

---

## 2. Money rules (the part that must never be wrong)

1. **Existing money fields stay tax-exclusive.** `Sale.totalAmount`, `Sale.receivedAmount`, contract totals, `Payment` rows and every `Investment` ledger row keep their current meaning. Profit, ROI, capital pools, Available Cash, dashboard revenue and reports do not change when tax is added.
2. **Tax is not showroom cash.** It is never added to the ledger, so it can never fund an expense, withdrawal or purchase (the existing cash rule, `InvestmentService.getAvailableBalance`, already guarantees this once tax stays out of the ledger).
3. **Tax liability is visible.** Reports and Investment show `Tax liability = collected − cancelled − paid to FBR`. The owner records payments to FBR manually (`TaxRemittance`, §4). Without this line the drawer holds more cash than the app shows and the owner cannot tell why.
4. **What the entered amount means** (today a cash discount is `cashSalePrice − received`):

   | Mode | Entered cash amount | Discount | Customer pays |
   |---|---|---|---|
   | Add on top | net | list − net | net + tax |
   | Tax included | gross | list − entered gross | entered gross |

   Installments: cash price = list price − entered discount, read as net (add-on) or gross (included). Markup and EMI are calculated on the **net** amount with the existing `InstallmentCalculator` (EMI rounded up to 100).
5. **Installment tax is collected once, upfront** (pending §0 question 5): due today = down payment + all tax. Tax is excluded from `totalPaid`, progress, arrears, outstanding balance, due alerts and statements' balance.
6. **Calculation in integer paisa.** Each tax line is rounded to the nearest paisa. `net + Σtax = gross` must hold exactly. Values are converted to the existing `double` rupee fields only at the end, and a value that does not round-trip exactly is rejected.
   - Add on top: net = entered amount; each percentage uses its own base; gross = net + all lines.
   - Tax included: subtract fixed and verified-value taxes first, reverse-calculate the sale-price percentages together, give any rounding remainder to net. A quote that leaves net ≤ 0 is blocked.
   - Non-finite, negative and over-limit inputs are blocked.

---

## 3. Screens

| Screen | Change | Acceptance check |
|---|---|---|
| **Settings → Financials → Taxes** | Toggle, pricing mode with preview, STRN, rule list, add/edit/remove dialogs, unlock | Inline errors; wrong password; cancel keeps data; survives restart; keyboard only; last-active-rule rule |
| **New Sale → Bike picker / Payment plan** | Price labelled "incl. tax" or "+ tax"; quote shows each tax line, net, gross. Installments also show markup, down payment, tax due upfront, **total due today**, EMI, outstanding | Changing bike, sale type or any price input refreshes the quote and clears verified values that no longer apply. Test from both Sales and Dashboard entry points |
| **New Sale → Review / confirm / success** | Same figures as the payment plan. A changed quote needs a fresh confirmation. Double click / Enter cannot finalize twice | Success screen and immediate invoice are built from the **saved** sale and tax record, not the form |
| **Sales** (cards, details, PDF, reprint) | Details show net, tax, gross from the snapshot. Installment details separate down payment, tax, later payments, balance. Sorting uses the gross shown. Sales PDF separates net/tax/gross. Reprint uses the snapshot. Cancellation with password + reason for taxed sales | Reprint identical after rate change, rule deleted, STRN changed, mode switched, taxes Off, list price edited |
| **Installments** (contract, payments, statements) | Upfront tax shown as an informational line. Payment dialog, progress, arrears, timeline, admin completion and balance use the financed amount only | Single statement, combined PDF and bulk ZIP show tax separately |
| **Customers** | Gross billed, tax collected, gross paid, unpaid balance. Original invoice figures kept apart from later payments/discounts/waivers | Deleting a customer whose history contains taxed sales is refused **in the repository** until those sales are cancelled in Sales |
| **Reports → Taxes** | Filter by date and rule; collections, cancellations, net, remittances, **liability**; CSV export | Totals equal the receipts to the paisa; existing charts unchanged |
| **Dashboard / Investment** | No change in figures (tax-exclusive). Investment shows the tax liability line | Taxed vs untaxed sale with the same net: identical revenue, profit, ROI, pools |
| **Inventory / Procurement** | Where a selling price is entered or shown, label it "incl. tax" / "tax added at checkout" | Purchase costs, batch invoices and procurement cash checks unchanged; test a manual bike and a batch bike priced later in Inventory |
| **Settings → Database** | Backups and checkpoints carry all tax collections | Old backups open with taxes Off |

Legacy sales (no tax record) keep their current receipt layout and amounts on every screen.

---

## 4. Data model

New `@collection`s. Tax config is **not** stored in `AppSettings`: `SettingsController.saveSettings` writes the whole row, so a theme or profile save could undo a tax change. Separate collections remove that problem instead of working around it.

| Collection | Fields |
|---|---|
| `TaxConfig` (singleton) | `applyTaxes`, `pricingMode` (addOnTop / included), `strn`, `updatedAt`, `nextReceiptNumber` |
| `TaxRule` | `name` (unique), `classification`, `kind` (percentage / fixed), `rate`, `fixedAmountPaisa`, `bikeScope`, `saleScope`, `basis`, `isActive`, `createdAt`, `updatedAt` |
| `SaleTaxRecord` | `saleId` (unique index), `receiptNumber` (unique), `saleDate`, `saleType`, bike display ids (maker, horse power, engine, chassis), customer name/CNIC, `pricingMode`, `strn`, list price, discount, `netPaisa`, `taxPaisa`, `grossPaisa`, `upfrontPaisa`, tax lines (embedded: rule id, rule name, classification, kind, rate/fixed, base, verified value, reference, amount), `cancelledAt?`, `cancelReason?`, `cancelledBy?` |
| `TaxRemittance` | `date`, `amountPaisa`, `reference`, `notes` |

Rules:
- A snapshot is written whenever a rule applies, even if it calculates 0.
- **Receipt numbers** are sequential, issued inside the sale transaction from `TaxConfig.nextReceiptNumber`, and never reused, including after cancellation.
- A cancelled sale's `SaleTaxRecord` is **kept** (with the cancellation fields) after `reverseSaleInTxn` deletes the `Sale`, so the tax report still has the original collection and the reversal.
- Receipts, statements, PDFs and reports read one shared `TaxReceiptData` built from the snapshot, so they always show the same totals.

---

## 5. Commit, cancellation, backup

**Sale commit** (extends the existing transaction, see R1):
In one `writeTxn`: `claimBikeForSaleInTxn` (already exists) → re-read `TaxConfig` and active rules → recalculate the quote and compare with the confirmed one (different → `StaleQuoteException`, back to confirmation) → customer, bike, sale, contract, witnesses, down payment, revenue (existing) → receipt number → `SaleTaxRecord`.
Photos are copied before the transaction (as today) and removed if it fails. Cash sales still write **no** `Payment` row (since `44ad3b7`); do not reintroduce one.

**Cancellation:** password + reason. In one transaction: mark the `SaleTaxRecord` cancelled, then `reverseSaleInTxn`. A second request finds it already cancelled and does nothing. The report shows the collection on the sale date and the reversal on the cancellation date.

**Backup:** register the four collections in the schema list (§R1), add `_xToMap` + deserializer for each in `BackupService`, run `build_runner`. Restore validation rejects inconsistent tax data (a `SaleTaxRecord` whose `net + tax ≠ gross`, or a non-cancelled record without a sale) before the live database is replaced. The database/media restore rollback is already fixed (`43138ba`); keep its tests green.

---

## 6. Releases

Each release is usable on its own. **With taxes Off the app behaves exactly as before**, and that is a regression test in every release.

| Release | Contents | Done when |
|---|---|---|
| **R1: groundwork (no feature)** | (a) One shared `allSchemas` list used by `IsarService` and both lists in `BackupService` (today the list is copied in three places; a missed one breaks restore validation). (b) Move `NewSaleController._executeSale` into a `SaleService` that takes a plain `SaleRequest`, behaviour unchanged | All existing tests pass unchanged; new `SaleService` tests cover cash and installment commit, stale bike, rollback |
| **R2: cash sales** | `TaxConfig`, `TaxRule`, Settings → Taxes, calculator, quote on New Sale for **cash**, `SaleTaxRecord`, receipt number, invoice/reprint from snapshot, backup | Calculator, rules, checkout and backup tests of §7 for cash |
| **R3: installments** | Upfront tax on installment sales, contract/payment/statement screens, Sales and Customers details | Installment lifecycle tests of §7 |
| **R4: reporting** | Reports → Taxes, CSV, cancellation flow, `TaxRemittance`, liability line, customer-delete protection | Report, cancellation and liability tests of §7 |

---

## 7. Tests

Follow [TESTING_GUIDE.md](../testing/TESTING_GUIDE.md): failing test first, real Isar via `TestEnv`, widget tests via `pumpWidgetInApp`, simultaneous actions with `Future.wait`.

| Area | Cases |
|---|---|
| **Rules & settings** | Fresh install Off; create, edit, disable, re-enable, remove; Off keeps rules; blank/duplicate name, rate < 0 or > 100, negative/non-finite fixed amount, overlapping federal rules, bad STRN rejected; wrong password; a theme save at the same moment does not undo a tax change |
| **Calculator** | 100,000 + 18% = 118,000; 18,000 out of 118,000 inclusive; several percentages; fixed + percentage; verified base; 0% and 100%; no matching rule; every scope combination; missing reference; verified 0; many rounding lines; zero, tiny and huge values; tax ≥ inclusive price (blocked); full discount; cash above list price. **Always assert `net + tax = gross` in paisa** |
| **Entered amount** | Both modes × cash/installment: discount, net, gross and `Sale.receivedAmount` match the table in §2.4 |
| **Checkout** | Cash and installment, taxes On/Off, both modes, two taxes: quote = review = saved rows. Settings changed after confirmation → `StaleQuoteException`. Bike sold meanwhile → refused. **Two sales at the same moment** → one sale and receipt numbers not duplicated. Failure injected after stock, contract, ledger and tax writes → nothing saved, staged photos removed. Double submit → one sale. CNIC-less customer and witness regressions |
| **Installments** | Net 100,000, markup 10,000, down 20,000, tax 18,000 → due today 38,000, outstanding 90,000. Zero down, down too high, 1 and 36 months, late/partial, two payments at once, short last EMI, month-end, discount, repair, admin completion, waiver. Tax counted once and never in `totalPaid` |
| **Money stays tax-exclusive** | Same net sale with and without tax: equal revenue, Available Cash, pools, profit, ROI (cash, running installment, completed, waived). Expense/withdrawal/purchase above Available Cash refused even when gross receipts would cover it. Investment repair/migrations do not double revenue |
| **Receipts & reprint** | Reprint identical after rate change, rule deleted, STRN changed, mode switched, taxes Off, list price edited. **Legacy sale reprint keeps the old layout with no tax lines** |
| **Cancellation** | Cash and installment (one with later payments): bike, payments, witnesses, revenue reversed; only that sale affected; exactly one dated reversal; retry does nothing; wrong password; missing reason; receipt number still in the report and never reused; customer delete with taxed history refused |
| **Liability** | collected − cancelled − remitted; remittance above liability is a warning, not silent |
| **Reports, PDF, CSV** | Mixed legacy/taxed data, several rules, rate changes, zero tax, empty period, month/year edges, cancellation in a later month. Report = CSV = receipts to the paisa. Every PDF starts with `%PDF-`, goes through `PdfOutput`, repeated export gets a new file name |
| **Backup** | Round-trip of config, rules (on and off), STRN, snapshots with lines and references, cancellations, remittances, receipt counter. **Old backup without tax collections imports with taxes Off.** Inconsistent tax data rejected before the live DB is replaced. Existing restore-failure tests stay green |
| **Release** | Full suite, `flutter analyze` (0 errors/warnings in app code), Windows release build, and a manual run in a throwaway Windows profile: Settings → cash sale → invoice/reprint → installment sale → payment → report → cancellation → backup/restore |

---

## 8. Acceptance

One saved quote is used by checkout, receipt, reprint, statements and reports. Net, tax and gross reconcile to the paisa everywhere. Tax never appears in spendable showroom cash, and the outstanding tax liability is visible.

---

## 9. Changes from the first draft

| First draft | This plan | Why |
|---|---|---|
| Tax fields patched onto the `AppSettings` row | Separate `TaxConfig` / `TaxRule` collections | `saveSettings` writes the whole row; separate collections remove the overwrite risk |
| "Link new cash payment records to their sale" | Cash sales keep writing **no** `Payment` row | Removed in `44ad3b7`; `reverseSaleInTxn` already cleans legacy rows |
| Restore failure as a release dependency | Already fixed (`43138ba`); keep the tests green | Fixed in the review pass |
| Bike re-read to be built | Reuse `claimBikeForSaleInTxn` | Exists since `44ad3b7` |
| Password on every tax change | Unlock once per Settings visit; password on every cancellation | Same protection with less friction |
| No receipt number | Sequential, never reused, issued in the sale transaction | Needed for a tax receipt and the report |
| Tax kept out of cash, nothing else | Liability line + manual `TaxRemittance` | The owner must see that part of the drawer belongs to FBR |
| Entered cash amount net or gross not defined | Table in §2.4 | Discount and profit depend on it |
| One release | R1–R4 | Smaller, testable steps; refactor separated from the feature |
| Legal points stated as facts | §0 questions for the accountant | The app must not decide what is legally due |

## 10. Accountant answers

_To be filled in before R2._

| # | Answer | Date | Effect on the plan |
|---|---|---|---|
| 1 | | | |
| 2 | | | |
| 3 | | | |
| 4 | | | |
| 5 | | | |
| 6 | | | |
