# Spike S2: the shared domain package

Date: 2026-12-04. Branch: `feature/multi-branch-sync`. Plan reference: [multi-branch-sync-mobile.md](multi-branch-sync-mobile.md), task A4.

## Question

Can the business rules be moved into a plain Dart package (no Flutter, GetX or Isar) that the Windows app, the mobile app and the server all use? How much work is the rest of that move in R0?

## Result: yes, without changing the database

`packages/showroom_domain` now holds:

| Area | In the package | What the app keeps |
|---|---|---|
| Installment plan | `InstallmentCalculator`, `InstallmentCalculationResult`, `MarkupType` | `core/utils/installment_calculator.dart` re-exports them |
| Schedule | `InstallmentSchedule` (due dates, remaining installments, amount due, status), `ContractStatusEnum`, the `ContractTerms` interface and the `ContractSnapshot` value class | `InstallmentContract implements ContractTerms`; `core/utils/installment_schedule.dart` re-exports |
| Capital pools | `InvestmentCategoryEnum`, `PoolSplit`, `CapitalPools.split` | `InvestmentService.splitAcrossPools` forwards to it |
| Sales tax | `TaxCalculator` (quote, validate, applicable rules, verified-base rule, paisa parsing), `TaxPriceMode`, `TaxScope`, `TaxRuleSpec` / `TaxSetup` interfaces with `TaxRuleData` / `TaxSetupData`, `TaxLine`, `TaxBreakdown`, `TaxValidationException`, `VerifiedTaxBase` | `TaxRule implements TaxRuleSpec`, `TaxConfig implements TaxSetup`; `SalesTaxService` forwards and turns `TaxBreakdown` into receipt lines (`SaleTaxLine`) |

How it was done:

- The Isar models implement small read-only interfaces from the package. Domain code reads app objects directly and never imports Isar.
- The stored enums moved into the package with the same values and order. The model files re-export them, so no import in the app changed.
- `build_runner` produced **identical** `*.g.dart` files: the schema, and so the database file, is unchanged.
- The app depends on the package by path (`showroom_domain: path: packages/showroom_domain`).

## Checks

- Package: `cd packages/showroom_domain && dart test` → 48 tests. These include the app's calculator and schedule cases ported to the package, the tax quote, validation and paisa cases, and the pool split. `test/purity_test.dart` fails if `lib/` imports any package other than itself or `dart:io`/`dart:ui`/`dart:ffi`/`dart:html`/`dart:isolate`, or if the pubspec gains runtime dependencies.
- App: `flutter analyze` shows no errors or warnings, with the same issue count as before (322 infos). `flutter test` → 361 pass, unchanged; the app's own tax, schedule and pool tests now run through the package.

## What is left for R0 (size estimate)

The pure formulas were small (about 600 lines in the package). The larger part is logic that is mixed with Isar queries and transactions:

| Code | Lines | What to extract |
|---|---|---|
| `InvestmentService` | ~1470 | Pool balances, profit by cost recovery, ROI, revenue split back to pools by `fundedBy*`. Move the math to the package; the service keeps the queries |
| `InstallmentRepository` | ~470 | `recordPayment` checks (≤ 0, over-payment) and `reconcileContracts` → a pure `applyPayment(terms, amount)` |
| `SaleService.commit` + `sale_reversal.dart` | ~390 | The sale and its undo as commands (`CommitSale`, `ReverseSale`) with pure validation; the transaction stays in the app |
| `NewSaleController` | ~1335 | `installmentBlockingError` and the price/discount rules move out; the UI stays |
| `SupplierService`, `InventoryService`, `ExpenseService` | ~790 | Cash-guard and funding decisions become pure functions over pool balances |
| `ReportsRepository` | ~260 | Profit formulas (cash sale, completed installment) |

Estimate: **5 to 8 working days** in R0, done test-first one area at a time, with the app green after each step. This is also the work that defines the sync commands (`RecordPayment`, `CommitSale`, ...) for the server.

## Rules for the package

1. No Flutter, GetX, Isar, `dart:io` or `dart:ui`. `purity_test.dart` enforces it.
2. Never reorder or remove values of a stored enum (`ContractStatusEnum`, `MarkupType`, `InvestmentCategoryEnum`, `TaxScope`). `TaxPriceMode` is stored by name.
3. Money in new code is integer paisa. The installment and pool math still uses `double`, as the app does today; moving them to paisa is an R0 item that needs a data migration.
4. A rule change goes into the package with a package test first. The app test that covers the same rule must stay green.
