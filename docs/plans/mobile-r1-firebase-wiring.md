# Mobile R1: Firebase Wiring, Screen by Screen — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: **superpowers:executing-plans** (the owner chose Native execution on 2026-12-07: one agent implements every task in its session, then one fresh reviewer checks the whole branch at the end). Steps use checkbox (`- [ ]`) syntax for tracking. **One task at a time:** finish a task, ask the owner to check it by hand (its "Owner check"), fix what they report test-first, commit only after their OK, then start the next task.

**Goal:** Replace every piece of sample data in the Android R1 owner app (`mobile/`) with the real showroom data the Windows PC publishes to Firestore, one screen at a time, down to each chip, count, date and button, and render its PDFs with the same document code the Windows app uses.

**Architecture:** The phone joins a workspace with the PC's pairing code (anonymous Firebase login + `workspaces/<ws>/members/<uid>`, already allowed by the rules). It pulls `workspaces/<ws>/records` with the existing `SyncClient` over `FirestoreSyncStore` (REST with the phone's ID token), keeps a local JSON cache and maps the records into the app's existing `WorkspaceDataset`. One `SyncStatus` value, worked out from real conditions (§B), drives every "Synced / Offline / Needs attention" chip, banner and empty state. Screens keep their widgets; only their data source changes. Demo keeps the fixtures. The Windows PDF builders move into a shared pure-Dart package `packages/showroom_pdf`, used by both apps.

**Tech Stack:** Flutter (Android), `firebase_core`, `firebase_auth` (anonymous), `http`, `packages/showroom_sync`, `packages/showroom_firestore`, `packages/showroom_domain`, `shared_preferences`, `path_provider`, `flutter_secure_storage` (PIN), `device_info_plus`, `package_info_plus`, `connectivity_plus`, `url_launcher`, `pdf` + `printing` (preview, save, share), `flutter_local_notifications` (EMI reminders).

**Spec:** [multi-branch-sync-mobile.md](multi-branch-sync-mobile.md) §7 and §9 R1.6–R1.7, [mobile-r1-ui-master-prompt.md](../design/mobile-r1-ui-master-prompt.md), [mobile-r1-ui-tasks.md](mobile-r1-ui-tasks.md), Windows record format [cloud_records.dart](../../lib/app/features/sync/domain/cloud_records.dart), rules [firestore.rules](../../firebase/firestore.rules).

## Global Constraints

- Repo rules in [AGENTS.md](../../AGENTS.md): test first (failing test, watch it fail, then code); every Dart file ends with `// Authored by: Moazzam Samoo`; commits end with the `Co-Authored-By` line; branch `feature/multi-branch-sync`; never push unless asked.
- The phone is **read only** in R1. It never writes `records/`, `commands/` or `workspaces/<ws>`. Its only write is its own pairing request (`pairings/<code>`).
- Money stays integer paisa from the record (`…Paisa` fields) to the screen; format with `SpFormatters.formatPkr` (`Rs` with lakh grouping).
- `maker`/`variant` in the record are `Bike.model`/`brand` on the PC. Never swap them back.
- Business rules (installment schedule, status, remaining balance, pools, tax) come from `packages/showroom_domain`. When a phone figure must equal a Windows figure and the rule is not there yet, move it there (test-first, `dart test`) and use it from both apps.
- **No sample value may reach an owner screen.** After Task 11, `grep -rn "FixtureClock\|SampleFixtures\|Sample Motors\|Saddar\|2026'" mobile/lib --include=*.dart | grep -v data/fixtures` lists only Demo code (`demo_mode_sheet.dart` and the Demo branch of `MockAppController`). Task 13 checks this.
- Demo mode keeps the fixtures and never touches Firebase.
- No photos in R1: placeholders stay.
- No prices, Pay buttons or purchase links on the phone (plan §14). Renewal text stays "Renew on your Windows PC: Settings → Cloud".
- Firebase console changes and rules publishing are done by the owner; the agent prepares the file and the exact steps.
- Live checks use the owner's PC with their OK, or a test workspace; never change the real showroom's data.

## Owner decisions (decided 2026-12-07)

The owner accepted every recommendation below, with two additions:
- **M1:** the Sign In button is removed from Welcome entirely, and so is every other way into the email login (03 "Sign in instead", 09 "Switch account", Choose Workspace "Sign In with Another Account" / "Sign In Again"). **Enter Pairing Code / Scan QR** takes the filled primary style that Sign In had.
- **M4:** see "Deleting data (M4)" below the table.

| # | Decision | Decided | Why |
|---|---|---|---|
| M1 | How a phone joins in R1 | **Pairing code / QR only.** Welcome's **Sign In**, 05 Sign In and 06 Password Recovery stay in the code but cannot be reached. | An owner email/password login on the phone gets the PC's token (`role: authority`), which the rules let write `records/`. A paired phone (anonymous + `members/<uid>`) can only read, and the PC can Revoke it. |
| M2 | "Updated from PC" time and "Cloud off on PC" | **PC heartbeat:** at every publish run (every 5 min while online) the Windows publisher writes `pcSeenAt` (server time) on `workspaces/<ws>`; **Turn off Cloud** writes `pcCloudOn: false` before signing out, and the next publish writes `pcCloudOn: true`. The rules allow these two extra fields. | Records carry no time. Without a heartbeat a quiet but online PC looks stale, and the phone cannot tell "PC turned Cloud off" from "PC offline". Needs a small Windows change and a rules publish by the owner (Task 4). |
| M3 | "Phones used" in Settings | Show **"Phones on your plan: 5"** (limit only). | The rules let a phone read only its own member document, so it cannot count the others. |
| M4 | Account deletion (16) | **Opens the public deletion web page** in the browser; the screen explains what is deleted. **Remove this phone** works in the app at once (see below). | No server code in R1; Play accepts a web page plus an in-app entry. |
| M5 | Biometrics | **PIN only in R1**; the fingerprint switch and keypad button stay hidden. | Fewer permissions for the store review. |
| M6 | Contract and invoice numbers | **Windows adds `number` (the PC's local id) to contract and sale records**; the phone shows "Contract #12" / "Invoice #34" exactly like the PC. | The PC shows `Contract #<id>` and `Invoice #<id>`; ids are not synced today, so the phone would show different numbers. Small change in `CloudRecords` (Task 1). |
| M7 | Branch name under the showroom name | **"Main branch"** in R1 (one branch per workspace); R2 sends real branch names. | Records carry `branchId` only; no branch name exists yet. |

### Deleting data (M4)

There are two different things, and neither of them deletes anything straight from the phone:

| What the owner wants | How it works | Why |
|---|---|---|
| **Remove this phone** (phone sold, lost or no longer used) | 16 **Remove this phone** → confirm with the PIN. The phone marks its own member doc `revoked` (the only write the rules allow it there). It then deletes its anonymous Firebase login (`User.delete()`), wipes the cache, PIN, session, read marks, reminders and saved PDFs, and goes to Welcome. On the PC the phone shows as removed. Offline → "Connect to the internet to remove this phone." | It is immediate and touches nothing of the showroom. The showroom's records stay on the PC and online. |
| **Delete the showroom's online data / account** | 16 **Request account deletion** → opens the public deletion page in the browser. That page explains: (1) on the PC, Settings → Cloud → **Turn off Cloud** stops syncing; (2) to delete the online copy, the owner sends a request from that page (email/form), and the developer deletes it from the License Manager (the existing delete-online-copy flow). It is done within 30 days, and the PC's own data is never touched. | A read-only phone must not be able to wipe the showroom's cloud copy: one wrong tap or a stolen phone would lose everything. Play accepts a web page plus an in-app entry for this. |

The website page itself (text and form) is part of the store/legal work, outside this plan. Task 11 only links to its URL (a constant, `kDeletionPageUrl`).

## Review Focus

1. **A record the phone does not know** (a new type, a missing field, a `null` reference such as a contract whose bike was deleted): the screen still opens; the record is skipped or shown with "—". Test in Task 1 (`mapper skips unknown types and tolerates nulls`).
2. **Revoked phone or deleted workspace while the app is open** (403 / not-found on pull): the app clears the cache and shows 09 "Removed on the PC" or the "Online copy deleted" state on every tab, never a crash or an endless spinner. Tests in Task 3 and Task 4.
3. **Offline start with a cache** and **first start with no cache**: cached data with the real "Offline · <time>" chip / the "Offline · No saved snapshot" state on every tab. Test in Task 3 and in each screen task (`offline states`).
4. **Tombstones** (`deleted: true`): a deleted sale or bike disappears from every list, count and total after the next pull. Test in Task 1.
5. **A large showroom** (thousands of records): the first pull pages through `changesAfter` (500 per page); later pulls fetch only `seq > lastSeq`. Test in Task 1.

---

## A. What the phone reads and when

| Read | Path | When | Cost |
|---|---|---|---|
| Records | `workspaces/<ws>/records` where `seq > lastSeq`, 500 per page | first open (all), then each refresh (only changes) | 1 read per changed record |
| Workspace doc | `workspaces/<ws>` (`changeSeq`, `pcSeenAt`, `pcCloudOn`) | each refresh | 1 read |
| Member doc | `workspaces/<ws>/members/<uid>` | each refresh and at start | 1 read |
| Subscription | `subscriptions/<ws>` | each refresh | 1 read |
| Pairing | `pairings/<code>` | every 3 s on 09 while waiting; stops on a decision, on leaving 09, or after 10 min | 1 read each |

**Refresh triggers** (one at a time; a second request while one runs is dropped, not queued):
- the app is opened and unlocked;
- the app comes back after more than 1 minute away;
- pull-to-refresh on Home, Stock, Installments, Customers, Investment, Reports or Alerts;
- the **Retry** / **Check Again** buttons;
- a 5-minute timer while the app is in the foreground.

There is no refresh in the background in R1.

**Order inside one refresh:**
1. Read the member doc. If it is revoked or missing, stop (§B row 1).
2. Read the workspace doc. If it is missing, stop (`onlineCopyDeleted`).
3. If `changeSeq == lastSeq`, skip the records read. Otherwise read the record pages.
4. Read the subscription.
5. Save the cache, map it, and notify the screens.

## B. Sync status: every chip, banner and empty state from one value

`SyncStatus` (new, `mobile/lib/data/sync_status.dart`) replaces the test-only `SyncScenario` setter for owner sessions. The `SyncScenario` enum stays as the UI's input, so the screens do not change. `SyncStatusResolver.resolve(...)` picks the first row that matches, top to bottom:

| # | Condition (real) | `SyncScenario` | Home subtitle chip | Other screens |
|---|---|---|---|---|
| 1 | Refresh says member `revoked` / `missing` | (session ends) | — | Cache and PIN cleared → 09 "Removed on the PC" |
| 2 | Workspace doc missing, or subscription status `deleted` | `onlineCopyDeleted` | red "Needs attention · Copy deleted" | every tab: "Online copy deleted" state with **Check Again** |
| 3 | No cache and the first pull is running | `loading` | grey "Refreshing snapshot..." | tabs: loading view |
| 4 | No cache and no network (or the pull failed offline) | `offlineNoCache` | red "Needs attention · No snapshot" | tabs: "Offline · No saved snapshot" with **Retry** |
| 5 | Cache, last pull failed for network | `offlineCached` | amber "Offline · <pcSeenAt>" | data from cache; Contract Detail chip "Offline cached" |
| 6 | Cache, last pull failed for another reason (5xx, bad data) | `errorRetry` | red "Needs attention · Sync failed" | Home banner "Could not refresh snapshot" with **Retry**; data from cache |
| 7 | Pull OK, `pcCloudOn == false` | `cloudTurnedOff` | amber "Offline · Cloud off on PC" | Contract Detail chip "Cloud off"; Alerts has a sync alert |
| 8 | Pull OK, `pcSeenAt` older than 24 h | `staleOverOneDay` | amber "Offline · <pcSeenAt>" | Contract Detail chip "Update needed"; Alerts has a sync alert |
| 9 | Pull OK, subscription `expired` or `unpaid` | `synced` + plan attention | red "Needs attention · <pcSeenAt>" | Settings plan card red; Alerts has a plan alert |
| 10 | Pull OK | `synced` | green "Synced · <pcSeenAt>" | Contract Detail chip "Synced" |

- The time on every chip and on PDFs ("As of …") is **`pcSeenAt`** (when the PC last sent data), not the phone's pull time. Without `pcSeenAt` (an old PC build) it falls back to the phone's last successful pull.
- Network failure = `SocketException`, `TimeoutException` or `ClientException`, or `connectivity_plus` reports no network. A 401 refreshes the token once, then counts as row 6.
- `isRefreshing` drives only the pull-to-refresh spinner; the chip keeps its last value until the refresh ends.

## C. Record → screen field map

The mapper (`RecordMapper`) fills the existing mobile models. **Bold** fields are not in the record today; the second column says how they are made.

| Mobile field | From | Notes |
|---|---|---|
| `WorkspaceDataset.workspaceUid` | saved workspace | |
| `.showroomName`, `.ownerName` | `settings` record `showroomName`, `ownerName` | empty → "Showroom" / "" |
| **`.branchName`, `.branchCode`, `.branchUid`** | M7: "Main branch", "", `settings.branchId` | |
| **`.lastSyncedAt`** | `pcSeenAt` (§B) | |
| `BikeRecord.*` | `bike`: `maker`, `variant`, `modelYear`, `color`, `engineNumber`, `chassisNumber`, `registrationNumber`, `status`, `condition`, `purchasePricePaisa`, `cashSalePricePaisa`; `fundedBy*Paisa` → the `fundedBy` map | unknown `status`/`condition` → skip the bike |
| **`BikeRecord.papersSummary`** | from `isDealerPapersCollected`, `dealerPapersPromisedDate`, `isCustomerPapersDelivered`, `customerPapersPromisedDate`, `status` | text rule in Task 5 |
| `CustomerRecord.fullName` | `customer.fullName` | |
| **`.initials`** | first letters of the first two words of `fullName`, upper case | |
| **`.maskedPhone`, `.maskedCnic`** | `phoneNumber` → `0300-•••4567`; `cnicNumber` → `35202-•••••••-1` | models never hold the full numbers; only the cache file has them |
| `ContractRecord.*` | `contract`: `bikeUid`, `customerUid`, `contractDate`, `firstDueDate`, `cashPricePaisa`, `markupType`, `totalMarkupAmountPaisa`, `totalAmountPaisa`, `downPaymentPaisa`, `months`, `monthlyEmiPaisa`, `totalPaidPaisa`, `status` | `totalAmountPaisa` is already net of discounts (the PC lowers it when it gives a discount) |
| **`.contractNumber`** | M6: `contract.number` → `#12`; missing → first 6 characters of the uid | |
| **`.lastInstallmentPaisa`** | `InstallmentCalculator` last installment, from total − down payment, months and EMI | showroom_domain |
| **`.taxPaisa`** | the live (not cancelled) `taxRecord` whose `saleUid` is the contract's sale: its `taxPaisa` | 0 when none |
| **remaining balance** | `totalAmountPaisa − totalPaidPaisa`; 0 when status is `completed` or `isWaived` | fix `ContractRecord.remainingPaisa` (Task 6) |
| `PaymentRecord.*` | `payment`: `contractUid`, `amountPaisa`, `paymentDate`, `method`, `isDownPayment` | payments of a missing contract are skipped |
| `SaleRecord.*` | `sale`: `saleType`, `saleDate`, `bikeUid`, `customerUid`, `contractUid`; `totalAmountPaisa` → `netAmountPaisa`; `receivedAmountPaisa` → `receivedPaisa` | |
| **`.invoiceNumber`** | M6: `sale.number` → `#34` | |
| **`.taxPaisa`** | the sale's live `taxRecord` | |
| **`.profitPaisa`** | cash: `received − bike.purchasePrice`; installment: if completed `totalPaid − purchasePrice`, else 0 | same rule as Windows Reports (Task 9) |
| `ExpenseRecord.*` | `expense`: `category`, `description`, `amountPaisa`, `date` | |
| **`.withdrawnFrom`** | the `investment` row whose `expenseUid` is this expense, split by its `category` | |
| `PoolSummary` (4 pools) | `investment` rows (capital injections, withdrawals, returns) + the bikes' `fundedBy*` | `CapitalPools` / same formula as `InvestmentService.getCategoryFinancials` |
| `TaxReceiptRecord` | `taxRecord`: `receiptNumber`, `saleUid`, net/tax/gross paisa, `cancelledAt`, `cancelReason` | |
| `TaxRemittanceRecord` | `taxRemittance` | |
| `AlertRecord` | built on the phone (Task 10) | not a record |
| `SubscriptionInfo` | `subscriptions/<ws>` through the shared `CloudSubscription.statusOn` (Task 11) | |

Record types the phone ignores in R1: `batch`, `supplier`, `witness`, `taxConfig`. They stay in the cache for R2.

## D. Sample values to replace (checklist)

| Where | Now | Becomes | Task |
|---|---|---|---|
| `FixtureClock.now/today` in the `fixture_ledger_builder.dart` getters, `customers_screen.dart:76`, `owner_home_screen.dart:274`, `contract_detail_screen.dart:152`, `installments_screen.dart:210`, `reports_calculator.dart:91-92` | fixed at 10 Dec 2026 | `AppClock.now()` (device local time; tests pass a fixed clock) | 1 |
| `owner_home_screen.dart` stale text `'08 Dec, 4:12 pm'` | fixed | `pcSeenAt` | 4 |
| `app_lock_screen.dart:97` `'Sample Motors · Saddar'` | fixed | saved showroom · branch | 3 |
| `device_access_screen.dart:129, 217, 236` | fixed showroom and date | from the pairing: showroom and decision date | 2 |
| `choose_workspace_screen.dart:101-229` | fixed names and dates | saved workspace: name, branch, "Synced · <pcSeenAt>" / "Cached snapshot · <pcSeenAt>" | 3 |
| `pairing_code_screen.dart:30, 169` default phone name | `SampleFixtures.defaultPhoneName` | the device model (`device_info_plus`) | 2 |
| `pairing_code_screen.dart:83, 267` simulated QR | fixed code | a pasted `showroompulse://pair?code=` link; camera scanning later | 2 |
| `alerts_screen.dart:115` `'Today · 10 Dec 2026'` | fixed | `Today · <today>` | 10 |
| `reports_calculator.dart:207-210` `'Sep 2026'`…`'Dec 2026'` | fixed months | the last 4 months from `AppClock` | 9 |
| `installments_screen.dart:133-134` `'Sample Customer'`, `'Motorcycle'` | fallback names | "—" when the customer or bike is missing | 6 |
| `owner_home_screen.dart:479-481` `'Walk-in Customer'`, `'Motorcycle'` | fallback names | "Walk-in Customer" only when `customerUid` is null; a missing bike → "—" | 4 |
| `sp_state_view.dart:18` `'Loading sample snapshot...'` | sample wording | "Loading showroom data..." | 4 |
| `settings_screen.dart:220` "Phones used `x / y`" | sample | M3: "Phones on your plan: y" | 11 |
| `pdf_preview_screen.dart` "Save PDF (Simulated)", "(Preview)" share targets, "Local UI preview" | simulated | real save and share for the owner; Demo keeps the simulated sheet | 12 |
| `account_privacy_screen.dart` "Cached documents cleared (preview)", cached MB | sample | the real size of the PDF folder; clear deletes it | 11 |
| `app_lock_setup_screen.dart:140, 272` "(preview)" texts | sample | real wording; fingerprint hidden (M5) | 3 |
| `MockAppController._ownerSession` built from `SampleFixtures.buildOwnerWorkspace()` | fixtures | `WorkspaceSource` | 1 |

---

## File Structure

```
packages/showroom_firestore/lib/src/firestore_docs.dart      NEW  get / update-with-precondition of one document (REST)
packages/showroom_pdf/                                       NEW  pure-Dart PDF builders shared by Windows and mobile
  lib/showroom_pdf.dart, lib/src/pdf_kit.dart (colors, fonts, header, footer, table), lib/src/<document>_pdf.dart
lib/app/features/sync/domain/cloud_records.dart              MODIFY  M6 `number` on contract and sale
lib/app/features/sync/domain/publisher.dart                  MODIFY  M2 heartbeat
firebase/firestore.rules                                     MODIFY  M2 fields
mobile/lib/firebase_options.dart                             NEW
mobile/lib/data/app_clock.dart                               NEW  AppClock (now / fixed for tests)
mobile/lib/data/sync_status.dart                             NEW  SyncStatus + SyncStatusResolver (§B)
mobile/lib/data/workspace_source.dart                        NEW  interface; FixtureWorkspaceSource for Demo/tests
mobile/lib/data/cloud/cloud_session.dart                     NEW  anonymous sign-in, uid, ID token, sign out
mobile/lib/data/cloud/pairing_client.dart                    NEW  pairing request, decision, member status
mobile/lib/data/cloud/record_cache.dart                      NEW  records + lastSeq + pcSeenAt per workspace (JSON file)
mobile/lib/data/cloud/record_mapper.dart                     NEW  §C
mobile/lib/data/cloud/cloud_workspace_source.dart            NEW  §A refresh order
mobile/lib/data/session_store.dart                           NEW  saved workspace, showroom, branch, phone name (prefs)
mobile/lib/data/pin_store.dart                               NEW  PIN hash in secure storage
mobile/lib/data/refresh_scheduler.dart                       NEW  §A triggers (resume, 5-min timer, single flight)
mobile/lib/data/alert_builder.dart                           NEW  alerts from the dataset (Task 10)
mobile/lib/data/emi_reminders.dart                           NEW  local notifications
mobile/lib/state/mock_app_controller.dart                    MODIFY  owner session from WorkspaceSource; scenario setters stay for tests
mobile/lib/features/**                                       MODIFY  per task, data only
```

Interfaces used across tasks:

```dart
// mobile/lib/data/app_clock.dart
abstract interface class AppClock { DateTime now(); }      // SystemClock, FixedClock(DateTime)

// mobile/lib/data/workspace_source.dart
abstract interface class WorkspaceSource {
  Future<WorkspaceDataset?> cached();                       // null: nothing cached yet
  Future<WorkspaceLoad> refresh();                          // §A order
  Future<void> clear();                                     // sign out / revoked / deleted
}
sealed class WorkspaceLoad {}  // Loaded(dataset, pcSeenAt, pcCloudOn, subscription) | Offline(cached?) | Failed(message, cached?) | Revoked | Deleted

// mobile/lib/data/sync_status.dart
class SyncStatusResolver {
  static (SyncScenario scenario, bool planAttention) resolve({
    required WorkspaceLoad? last, required bool hasCache, required bool refreshing,
    required DateTime now, DateTime? pcSeenAt, bool? pcCloudOn, CloudPlanKind? plan,
  });
}

// mobile/lib/data/cloud/cloud_session.dart
class CloudSession {
  Future<String> ensureSignedIn();                          // anonymous; returns uid
  Future<String?> idToken({bool refresh = false});          // matches showroom_firestore IdTokenSource
  String? get uid;
  Future<void> signOut();
}

// mobile/lib/data/cloud/pairing_client.dart
class PairingClient {
  Future<PairingAsk> ask(String code, String phoneName);    // asked | unknownCode | usedOrExpired | offline
  Future<PairingDecision> decision(String code);            // waiting | paired(ws, showroom, at) | denied(at) | expired
  Future<MemberState> member(String ws);                    // active | revoked | missing | offline
}
```

`MockAppController` keeps its name and public API, so the 81 existing tests keep compiling. It gains a constructor `MockAppController({WorkspaceSource? owner, PairingClient? pairing, PinStore? pin, SessionStore? session, AppClock? clock})`; with no arguments it behaves as today (tests, previews). `syncScenario`, `cloudPlanKind` and `pairingStatus` become values set from the real sources; their setters stay for tests.

---

### Task 0: Firebase on Android (setup, no screen change)

**Files:** Modify `mobile/pubspec.yaml`, `mobile/android/app/build.gradle.kts`, `mobile/android/settings.gradle.kts`, `mobile/lib/main.dart`, `mobile/.gitignore` (add `flutter_*.png`); Create `mobile/lib/firebase_options.dart`, `mobile/android/app/google-services.json`.

- [ ] **Step 1 (owner, console):** Project settings → Add app → Android, package `com.showroompulse.mobile` → download `google-services.json`. Authentication → Sign-in method → enable **Anonymous**. Give the file to the agent.
- [ ] **Step 2: Failing test** `test/app_start_test.dart` → `app starts at Welcome with Firebase faked` (a fake `FirebaseInitializer`; expects Welcome).
- [ ] **Step 3:** Add the dependencies from the Tech Stack line; add the Google services Gradle plugin; set `minSdk` 23; `main.dart` awaits `FirebaseInitializer.init()` before `runApp`. If init fails, the app still opens (Demo works) and the owner flows show "Unable to verify access" (01).
- [ ] **Step 4:** `flutter analyze` and `flutter test` are clean; `flutter build apk --debug` succeeds; remove the stray `mobile/flutter_01.png`.
- [ ] **Owner check:** install the debug APK → Welcome looks the same → View Demo works → Exit Demo.
- [ ] **Step 5: Commit** `feat(mobile): Firebase on Android (no screen change)`.

### Task 1: Data core — clock, pull, cache, map (no screen change)

**Files:**
- Create: `packages/showroom_firestore/lib/src/firestore_docs.dart` (+ export, test); `mobile/lib/data/{app_clock,sync_status,workspace_source,session_store}.dart`; `mobile/lib/data/cloud/{cloud_session,record_cache,record_mapper,cloud_workspace_source}.dart`.
- Modify: Windows `cloud_records.dart` (M6); `fixture_ledger_builder.dart` and the 6 screen files in §D row 1 (clock only).
- Tests: `mobile/test/data/*_test.dart`, Windows `test/features/sync/cloud_records_test.dart`.

**Interfaces:** Produces everything in the Interfaces block above, plus:
- `RecordMapper.toDataset(List<SyncRecord> records, {required String workspace, required DateTime? pcSeenAt}) → WorkspaceDataset`
- `FirestoreDocs.get(String path) → Future<({Map<String, Object?> data, String updateTime})?>`
- `FirestoreDocs.update(String path, Map<String, Object?> fields, {List<String> serverTime = const [], bool mustExist = true})`

- [ ] **Step 1: Failing tests.** Records are built in the Windows `CloudRecords` shapes; the store is `MemorySyncStore` from `showroom_sync`.
  - Windows `cloud_records_test`: `contract and sale records carry number = the local id`.
  - `record_mapper_test`, one test per row of §C:
    - `maps bike maker and variant`
    - `masks phone as 0300-•••4567`
    - `masks CNIC as 35202-•••••••-1`
    - `initials from the first two words`
    - `contract number from number`
    - `last installment from showroom_domain`
    - `contract tax from its live tax record`
    - `cash sale profit = received − purchase`
    - `expense withdrawnFrom from its ledger row`
    - `pools equal CapitalPools`

    Plus: `a tombstone removes the row`; `mapper skips unknown types and tolerates nulls`; `batch, supplier and witness are ignored`.
  - `cloud_workspace_source_test`:
    - `first pull fills the cache`
    - `pulls in pages and resumes after lastSeq` (1,200 records → 3 pages; the next pull asks for `seq > 1200`)
    - `same changeSeq skips the records read`
    - `offline returns Offline with the cache`
    - `member revoked gives Revoked and clears the cache`
    - `missing workspace gives Deleted`
  - `sync_status_test`: one test per row of §B (10 tests), each asserting the `SyncScenario` and `planAttention`.
  - `firestore_docs_test` (in the package, with a fake `http.Client`):
    - `get returns data and updateTime`
    - `update sends updateMask, exists precondition and server-time transforms in one commit`
    - `404 returns null`
    - `403 throws PermissionDenied`
  - `app_clock_test`: `screens use the injected clock` (pump Home with `FixedClock(2027-01-05)` → "05 Jan 2027" under Today's Sales).
- [ ] **Step 2:** Run them; all fail.
- [ ] **Step 3:** Implement. The cache file is `records_<ws>.json` in the app's documents folder: `{lastSeq, pcSeenAt, pcCloudOn, subscription, records: {key: record}}`. Write it to a temp file and rename it, so a cut mid-write keeps the old cache.
- [ ] **Step 4:** `dart test` in `packages/showroom_firestore`; `flutter test` in `mobile/` and the Windows sync tests — all pass.
- [ ] **Owner check:** nothing on screen; the agent shows the test run. The phone app still runs on fixtures.
- [ ] **Step 5: Commit** `feat(mobile): pull, cache and map the PC's records`.

### Task 2: 03 Enter Pairing Code + 09 Device Access + Welcome (real pairing)

**Files:** Create `mobile/lib/data/cloud/pairing_client.dart`; Modify `features/entry/{welcome_screen,pairing_code_screen,device_access_screen}.dart`, `state/mock_app_controller.dart`; Tests `test/features/entry/pairing_real_test.dart`, `test/data/pairing_client_test.dart`.

**Protocol (fixed by the rules):**
- `ask` = `FirestoreDocs.update('pairings/<code>', {status: 'requested', phoneUid, phoneName}, serverTime: ['requestedAt'])`.
  - Not found → `unknownCode`.
  - Permission denied → `usedOrExpired` (the rules refuse a code that is not `waiting` or is older than 10 minutes).
- `decision` reads `pairings/<code>` every 3 s. On `paired` it takes `ws` and `showroom`; then `member(ws)` must be `active`.

Elements to wire:

| Screen element | Wired to |
|---|---|
| Welcome **Sign In** button | removed (M1) |
| Welcome **Enter Pairing Code** | becomes `SpPrimaryButton` (the filled style Sign In had), with the QR icon; **View Demo** stays a text action below it |
| Every other path to 05/06 | removed: 03 "Sign in instead", 09 "Switch account", Choose Workspace "Sign In with Another Account" / "Sign In Again" (replaced by **Enter Pairing Code**); routes `signIn` and `passwordRecovery` stay registered but nothing opens them |
| 03 Phone name field | prefilled with the device model; 1–60 characters (rules) |
| 03 Six-digit field + **Verify Pairing Code** / "Verifying..." | `PairingClient.ask` |
| 03 errors | unknown → "Enter a valid 6-digit pairing code from your branch PC."; used/expired → "This code was already used or has expired. Generate a new code on the PC."; offline → "No internet connection. Connect to pair this phone." |
| 03 **Scan QR** tab | accepts a pasted `showroompulse://pair?code=` link; the "Simulate Scan" button is removed |
| 03 "Sign in instead" | removed (M1) |
| 09 status badge Pending / Approved / Denied / Revoked | `PairingDecision` / `MemberState` |
| 09 "Allowed by Windows PC · <date>" | the decision time from `pairings/<code>` |
| 09 Showroom row | `showroom` from the pairing |
| 09 **Check status** / "Checking status..." | one `decision` read now (the 3 s poll keeps running) |
| 09 **Continue to App Lock** | saves workspace, showroom and phone name (`SessionStore`) → 10 setup |
| 09 **Enter New Pairing Code** (denied/expired) | back to 03 with the fields cleared |
| 09 "Switch account" | removed (M1) |

- [ ] **Step 1: Failing tests.**
  - `pairing_client_test`:
    - `ask writes only status, phoneUid, phoneName and requestedAt`
    - `not found is unknownCode`
    - `permission denied is usedOrExpired`
    - `offline is offline`
    - `paired gives ws, showroom and time`
  - `pairing_real_test` (fake client):
    - `Welcome has no Sign In button and Enter Pairing Code is the primary button`
    - `no screen offers a way to the email sign in` (pump 03, 09 and 08 in every state; no "Sign in" text)
    - `phone name is prefilled with the device model`
    - `valid code goes to 09 Pending`
    - `paired and active shows Approved with the PC's date and showroom`
    - `Continue saves the session and opens PIN setup`
    - `denied shows "The PC denied this phone" and Enter New Pairing Code`
    - `used or expired code shows the PC message`
    - `polling stops after 10 minutes with the expired message`
    - `leaving 09 stops polling`
- [ ] **Steps 2–4:** fail → implement → analyze + tests clean.
- [ ] **Owner check:**
  1. On the PC: Settings → Cloud → Pair a phone.
  2. On the phone: Enter Pairing Code. The phone name shows your phone model. Type the 6 digits → 09 Pending.
  3. The PC shows the phone's name with Allow/Deny. Press **Allow**. The phone shows Approved, your showroom name and today's date. Continue → PIN setup.
  4. Repeat with **Deny** → "The PC denied this phone".
  5. A wrong code → the error text. A code older than 10 minutes → the expired text.
  6. On the PC, Settings → Cloud lists the phone under Phones.
- [ ] **Step 5: Commit** `feat(mobile): 03 and 09 pair with the PC for real`.

### Task 3: 01 Splash + 10 App Lock + 08 Choose Workspace (PIN, session, revoke)

**Files:** Create `mobile/lib/data/pin_store.dart`; Modify `features/entry/{splash_screen,app_lock_screen,app_lock_setup_screen,choose_workspace_screen}.dart`, `state/mock_app_controller.dart`; Tests `test/features/entry/lock_real_test.dart`, `test/data/pin_store_test.dart`.

**Interfaces:** `PinStore.save(String pin)`, `PinStore.verify(String pin) → Future<bool>`, `PinStore.isSet → Future<bool>`, `PinStore.clear()`. The store keeps a PBKDF2-SHA256 hash with a random salt in `flutter_secure_storage`, never the PIN itself. After 5 wrong PINs in a row the keypad waits 30 s.

| Screen element | Wired to |
|---|---|
| 01 "Checking showroom access..." | saved session? → `member(ws)` (skipped offline) |
| 01 routes | no session → Welcome; session + PIN → 10 lock; session without PIN → 10 setup; revoked → 09 Removed; Firebase init failed → "Startup check failed" with Retry |
| 10 setup **Set / Confirm PIN**, "PINs do not match", **Enable App Lock** | `PinStore.save`; "Step 1 of 2 / 2 of 2" unchanged |
| 10 setup **Skip** | hidden: owner data needs a PIN |
| 10 setup "Fingerprint unlock" switch | hidden (M5) |
| 10 setup "Auto-lock after 1 minute" switch | saved in prefs; `handleAppResumed` locks only after 60 s away |
| 10 lock title line (showroom · branch) | `SessionStore` showroom · "Main branch" |
| 10 lock wrong-PIN text | `PinStore.verify` false → "Incorrect PIN. Try again."; after 5 → "Too many tries. Wait 30 seconds." |
| 10 lock "Forgot PIN? Sign in again" | becomes "Forgot PIN? Pair this phone again" → confirm → clears PIN, cache and session → Welcome |
| 08 Choose Workspace | shown only while the saved workspace's first pull has not finished. Card: showroom name, "Main branch · Owner", "Synced · <pcSeenAt>" or "Cached snapshot · <pcSeenAt>", and **Open <showroom>**. The offline/no-cache and revoked states use the saved name |

- [ ] **Step 1: Failing tests.**
  - `pin_store_test`: `stores a salted hash, not the PIN`; `verify true/false`; `clear removes it`.
  - `lock_real_test`:
    - `no session opens Welcome`
    - `a saved session with PIN opens the lock`
    - `lock shows the saved showroom name`
    - `right PIN opens Home with the cached data`
    - `wrong PIN shows the error and keeps the lock`
    - `5 wrong PINs wait 30 seconds`
    - `resume after 60 s locks, after 10 s does not`
    - `Forgot PIN clears PIN, cache and session`
    - `revoked member at start shows 09 Removed on the PC`
    - `offline start with cache opens with cached data`
    - `offline first start without cache shows the no-snapshot state`
    - `Skip and fingerprint are hidden`
- [ ] **Steps 2–4:** fail → implement → clean.
- [ ] **Owner check:**
  1. Close and reopen the app. The lock shows your showroom name. The right PIN opens it; a wrong PIN shows the error; 5 wrong PINs make it wait.
  2. Leave the app for 2 minutes → it locks. Leave it for 10 seconds → it does not.
  3. Turn on airplane mode and reopen → it opens with data.
  4. On the PC, **Revoke** the phone, then reopen the phone app → "Removed on the PC".
  5. Pair again → it works.
- [ ] **Step 5: Commit** `feat(mobile): 01, 08 and 10 real PIN lock and session`.

### Task 4: 11 Owner Home + sync chip + PC heartbeat

**Files:**
- Mobile: `features/home/owner_home_screen.dart`, `core/widgets/{sp_sync_subtitle,sp_state_view,sp_bottom_nav_shell}.dart`, `data/refresh_scheduler.dart`, `state/mock_app_controller.dart`.
- Windows: `lib/app/features/sync/domain/publisher.dart`; `lib/app/features/cloud/presentation/views/cloud_settings_view.dart` (Turn off writes `pcCloudOn: false`); `packages/showroom_firestore/lib/src/firestore_sync_store.dart` (`touchPcSeen(String ws, {required bool cloudOn})`); `firebase/firestore.rules`.
- Tests: `mobile/test/features/home/home_live_test.dart`, `mobile/test/data/refresh_scheduler_test.dart`, Windows `test/features/sync/publisher_heartbeat_test.dart`, `test/features/cloud/turn_off_heartbeat_test.dart`.

| Screen element | Wired to |
|---|---|
| App bar title | `showroomName` |
| Subtitle chip (icon, colour, "Synced / Offline / Needs attention", time) | §B |
| Bell + unread count badge | `unreadAlertCount` (real alerts come in Task 10; until then the count is 0) |
| Bottom nav Alerts badge | the same count |
| **Today's Sales** amount + "n bikes · <today>" | `todaySalesPaisa`, `todaySalesCount`, `AppClock` |
| **Available Cash** | `availableCashPaisa` = the sum of the pools' available (same as the PC Investment "Available Balance") |
| **Due EMIs** amount + count | `dueTodayAndOverduePaisa`, `dueTodayAndOverdueCount` |
| Showroom shortcut counts for **Stock** / **Installments** | `availableBikes.length`, `activeContracts.length` |
| **Recent Activity** (last 10) | sales and payments by date, newest first: "Cash Sale · <bike>", "Installment sale · Invoice #<n> · Posted", "EMI received · <customer>" |
| Banners: copy deleted (**Check Again**), no snapshot (**Retry**), could not refresh (**Retry**) | §B rows 2, 4, 6 → `refresh()` |
| Pull-to-refresh + "Refreshing <showroom> snapshot..." | `RefreshScheduler.now()` |
| Loading view text | "Loading showroom data..." |

**Rules** (in `match /workspaces/{wid}`): `update` is also allowed when all of these hold:
- `affectedKeys().hasOnly(['changeSeq', 'pcSeenAt', 'pcCloudOn'])`;
- `pcSeenAt == request.time` when present;
- `pcCloudOn is bool` when present;
- `changeSeq` is unchanged or higher.

Turn off Cloud's write happens before the sign-out, while `canSync` is still true.

The same rules file also lets a phone remove itself (used in Task 11, published now so the owner publishes rules once): in `match /members/{uid}`, `update` is also allowed when `request.auth.uid == uid`, `resource.data.status == 'active'`, `request.resource.data.status == 'revoked'`, `affectedKeys().hasOnly(['status', 'revokedAt', 'revokedBy'])`, `revokedAt == request.time` and `revokedBy == 'phone'`.

- [ ] **Step 1: Failing tests.**
  - Windows:
    - `a publish run writes pcSeenAt and pcCloudOn true even with nothing to send`
    - `Turn off writes pcCloudOn false before signing out`
    - `a failed heartbeat does not fail the publish`
  - Mobile:
    - `KPIs equal the dataset getters` (one test per KPI row)
    - `recent activity lists sales and payments newest first, max 10`
    - `chip shows Synced and pcSeenAt`, plus one test per §B row 2–10 for the chip text and colour
    - `pull-to-refresh calls refresh once even when pulled twice`
    - `refresh_scheduler`: resume after 61 s refreshes and after 30 s does not; the 5-minute foreground timer runs; it stops in the background
    - `deleted workspace shows Online copy deleted with Check Again`
- [ ] **Steps 2–4:** fail → implement → clean (mobile tests and the Windows sync/cloud tests).
- [ ] **Step 5 (owner):** publish the new `firebase/firestore.rules` in the console.
- [ ] **Owner check:**
  1. Phone Home shows your showroom name, a green **Synced** chip and a time within the last 5 minutes.
  2. Today's Sales, Available Cash and Due EMIs equal the PC Dashboard.
  3. On the PC, add a capital injection. Pull down on the phone → Available Cash changes.
  4. Put the phone in airplane mode and pull down → amber **Offline** with the same time.
  5. On the PC, Settings → Cloud → Turn off Cloud. Pull down on the phone → "Cloud off on PC". Turn Cloud on again → back to Synced.
- [ ] **Step 6: Commit** `feat(mobile): 11 Owner Home on live data; PC heartbeat`.

### Task 5: 19 Stock + 20 Bike Detail

| Screen element | Wired to |
|---|---|
| Status pills **All (n) / Available (n) / Installment (n) / Sold (n)** | counts over `bikes` |
| Condition pills **All / New / Used** | `condition` |
| Search "Maker, variant, engine or chassis" | case-insensitive contains on those four |
| Bike card: name, year · colour, status badge, asking price, condition | `BikeRecord` |
| Empty "No matching bikes" + **Reset Filters** | `clearStockFilters` |
| Offline / deleted / loading states | §B |
| **Download PDF** | Task 12e; until then it opens the current sample preview |
| 20: Asking Price, Purchase cost (owner), Maker & Variant, Year & Color, Engine, Chassis | `BikeRecord` |
| 20: Registration / Papers | `registrationNumber` · `papersSummary` (rule below) |
| 20: "Bike not found" | the bike was deleted since the last pull |

**`papersSummary` rule:**
- Dealer papers: "Dealer papers collected" / "Dealer papers due <date>" / "Dealer papers pending".
- When the bike is sold, also: "Customer papers delivered" / "Customer papers due <date>" / "Customer papers pending".
- A promised date in the past says "overdue since <date>".

- [ ] **Tests first** (`test/features/stock/stock_live_test.dart`):
  - `counts on the pills match the dataset`
  - `status and condition filters combine`
  - `search by engine, chassis, maker, variant`
  - `papers summary` (one test per text in the rule)
  - `detail shows purchase and asking price`
  - `deleted bike shows Bike not found`
  - `offline states`
- [ ] Implement (data only); analyze + tests clean.
- [ ] **Owner check:**
  1. The Stock pill counts equal the PC Inventory (Available, Installment, Sold).
  2. Search an engine number from the PC.
  3. Open a used bike and a sold bike: the prices and papers text match the PC.
  4. Sell a bike on the PC, pull down → it moves from Available to Sold.
- [ ] **Commit** `feat(mobile): 19 and 20 on live data`.

### Task 6: 27 Installments + 28 Contract Detail

| Screen element | Wired to |
|---|---|
| Filter pills **Today (n) / Overdue (n) / This Week (n) / All (n)** | `contractsDueToday`, `contractsOverdue`, `contractsDueThisWeek`, `activeContracts` with `AppClock` |
| Card: customer, bike, EMI, next due date, badge "Overdue nd" / "Due today" / "Partial" / "Completed" / "Active" | `InstallmentSchedule` (`statusFor`, `nextDueDate`) |
| Card fallbacks | "—" for a missing customer or bike |
| Empty "No contracts in this filter" + **Show All** | filter |
| 28 title "Contract #<n>" | M6 |
| 28 status chip Synced / Offline cached / Update needed / Cloud off | §B |
| 28 contract status label Overdue / Partially paid / Completed / Active | `derivedStatus` |
| 28 **Verified Remaining Balance** | `totalAmount − totalPaid`, 0 when completed or waived (fix `remainingPaisa`) |
| 28 Down + upfront tax paid, Next due date | `downPaymentPaisa + taxPaisa`, `nextDueDate` |
| 28 Contract Terms (cash price, markup, total, sales tax, monthly EMI, total paid) | `ContractRecord` |
| 28 Schedule rows Paid / Overdue / Due today / Upcoming | `buildSchedule(now)` |
| 28 Payment History (Down Payment / Installment Payment, date, method, amount) | the contract's payments, newest first |
| 28 Customer / Bike links | open 31 / 20 |

- [ ] **Tests first:**
  - `pill counts`
  - `overdue badge counts days`
  - `remaining is totalAmount − totalPaid`
  - `waived or completed remaining is 0`
  - `a discounted contract (PC lowered totalAmount) shows the lower remaining`
  - `schedule slots from showroom_domain`
  - `payment history newest first`
  - `contract number from the PC`
  - `offline states`
- [ ] **Owner check:**
  1. Pick 3 contracts: one overdue, one with a discount, one completed. For each, the next due date, remaining balance, status and contract number equal the PC Installments screen.
  2. On the PC, record a payment. Pull down → the balance and history change.
- [ ] **Commit** `feat(mobile): 27 and 28 on live data`.

### Task 7: 30 Customers + 31 Customer Profile

| Screen element | Wired to |
|---|---|
| Header count; search "Name, phone or masked CNIC" | `customers`; the search runs on the full name and the digits of phone and CNIC (from the cache), but shows masked values only |
| Card: initials, name, masked phone, bike count, active EMI amount or "Cash buyer" | dataset links by `customerUid` |
| Sort | newest customer first (`dateRegistered`) |
| Empty "No customers yet" / "No matching customers" + **Clear Search** | |
| 31 header: name, masked CNIC, **Call** | `tel:` with the full phone number |
| 31 Total business value, Active EMI remaining | sales total + the contracts' remaining |
| 31 Contracts & Bikes list ("Cash Purchase · <bike>", contracts with status) | by `customerUid` |
| 31 Documents "CNIC & Sale Agreement · PC only" | unchanged |
| 31 "Customer not found" | deleted since the last pull |

- [ ] **Tests first:**
  - `search by name, phone digits and CNIC digits`
  - `cards show masked values only`
  - `Cash buyer when no contract`
  - `profile totals`
  - `Call opens tel: with the full number`
  - `offline states`
- [ ] **Owner check:** the customer count and one customer's history match the PC Customers screen; the CNIC is masked; Call opens the dialer with the right number.
- [ ] **Commit** `feat(mobile): 30 and 31 on live data`.

### Task 8: 44 Investment & Capital

| Screen element | Wired to |
|---|---|
| Total Invested Capital, Allocated, Returned, Available | sums of `PoolSummary` |
| Capital Pools: Personal, Partnership, Other, Loan rows (injected, allocated, returned, available) | §C pools |
| Tax Liability: Net, Tax collected (active), Remitted | `netTaxLiabilityPaisa`, `activeTaxCollectedPaisa`, `totalRemittancesPaisa`; the card is hidden when tax is off and there are no receipts |

- [ ] **Tests first:**
  - `each pool equals InvestmentService.getCategoryFinancials on the same data` (golden values from a Windows test fixture exported as records)
  - `available sum equals Home Available Cash`
  - `tax liability = collections − cancellations − remittances`
  - `tax card hidden when tax off and empty`
  - `offline states`
- [ ] **Owner check:** each pool and the totals equal the PC Investment screen; the tax figures equal Reports → Tax on the PC.
- [ ] **Commit** `feat(mobile): 44 on live data`.

### Task 9: 13 Reports

| Screen element | Wired to |
|---|---|
| Range pills Today / This Week / This Month / All Time + "Select Report Period" sheet | `ReportsCalculator` with `AppClock` |
| Sales & Profit card: Total sales (n bikes), Gross profit, Expenses, Net profit | the §C profit rule; expenses in range |
| Chart / Table toggle and period labels | buckets from `AppClock` (the last 4 months for All Time, not the fixed "Sep–Dec 2026") |
| Outstanding EMIs, Stock Valuation, Tax Collected cards | dataset getters |

- [ ] **Tests first:**
  - `cash sale profit = received − purchase price`
  - `completed installment profit = total paid − purchase price; running ones not counted`
  - `ranges by AppClock`
  - `month labels follow the clock`
  - `net profit = profit − expenses of the range`

  If the Windows `ReportsRepository` rule differs, move it into `showroom_domain` first (with its own test) and use it from both apps.
- [ ] **Owner check:** for This Month and All Time, sales, profit, expenses and net profit equal the PC Reports screen.
- [ ] **Commit** `feat(mobile): 13 Reports on live data`.

### Task 10: 12 Alerts + EMI reminders

**Files:** Create `mobile/lib/data/alert_builder.dart`, `mobile/lib/data/emi_reminders.dart`; Modify `features/alerts/alerts_screen.dart`, `features/settings/settings_screen.dart`, `state/workspace_session_state.dart`.

Alerts are built on each refresh (`AlertBuilder.build(dataset, syncStatus, subscription, now)`), with the same thresholds as the Windows `NotificationService`:

| Alert | When | Text | Tap |
|---|---|---|---|
| Overdue EMI | next due date before today | "<customer> · EMI overdue <n> days · Rs x" | 28 |
| Due today | next due date today | "<customer> · EMI due today · Rs x" | 28 |
| Due soon | in 1–3 days | "<customer> · EMI due in <n> days" | 28 |
| PC not seen | §B row 8 | "Your PC has not sent data since <time>" | Home |
| Cloud off | §B row 7 | "Cloud is off on your PC" | Home |
| Plan | trialEnding, grace, unpaid, expired | the shared banner text (Task 11) | Settings |

- Alert ids are stable (`emi_<contractUid>_<dueDate>`, `sync_stale_<date>`), so read marks survive refreshes. Read marks are saved per workspace in prefs.
- Groups are "Today · <today>" and "Earlier"; **Mark all read** and Mark read / unread work as now; "All caught up" shows when the list is empty.
- Reminders: while **Due EMI Alerts** is on, one notification at 9:00 local each day, built from the cache: "<n> EMIs due today, <m> overdue". On Android 13+ the app asks for notification permission when the toggle is turned on.

- [ ] **Tests first:**
  - one test per alert row
  - `ids are stable across refreshes`
  - `read marks persist per workspace`
  - `group header uses today`
  - `mark all read clears the badge`
  - `reminder text from cache`
  - `reminders scheduled only when the toggle is on`
  - `turning the toggle off cancels them`
- [ ] **Owner check:** a contract due today shows in Alerts and opens 28; the bell badge count is right; next morning at 9 the phone shows the reminder; with the toggle off, no reminder.
- [ ] **Commit** `feat(mobile): 12 Alerts and EMI reminders on live data`.

### Task 11: 15 Settings + 16 Account & Privacy + More

**Files:** Move `CloudSubscription` and its status kinds (pure Dart) from `lib/app/features/cloud/domain/cloud_subscription.dart` into `packages/showroom_domain` (Windows re-exports it; its tests move along); Modify mobile `features/settings/*`, `features/more/more_screen.dart`, `data/models/subscription_info.dart`.

| Screen element | Wired to |
|---|---|
| Owner name, "Owner" badge, showroom · branch | `settings` record + M7 |
| CLOUD PLAN title "Max · 6 Months" | `CloudSubscription` plan + period |
| Days-left pill and card colour | `statusOn(today)`. Pill: "n days left", "In review" for paymentPending, else "0 days left". Colour: red for expired/unpaid/deleted, cyan for active/trial, white for the others |
| Valid until | the shared until text |
| Phones | M3 "Phones on your plan: n" |
| "Renew on your Windows PC: Settings → Cloud" | unchanged |
| App Lock & Biometrics row subtitle | "PIN required on launch" / "No PIN configured" from `PinStore` |
| Due EMI Alerts switch | Task 10 |
| **Sign Out** → confirm | clears PIN, cache, session, read marks and reminders; anonymous sign-out → Welcome |
| 16 Cached documents size + **Clear cached documents** | size of the generated-PDF folder; clear deletes it (the records cache stays) |
| 16 **Remove this phone** (new row above deletion) | M4: PIN confirm → member `revoked` by the phone → `User.delete()` → wipe everything local → Welcome; offline message when there is no network |
| 16 **Request account deletion** | M4: opens `kDeletionPageUrl`; the text above it says: "Deletes your showroom's online copy. Your Windows PC keeps all its data. Done within 30 days." |
| 16 old in-app "Submitting request..." / "Retry Request" states | removed (the request is made on the web page) |
| 16 policy links | the public privacy page |
| More: "Owner · R1" | the app version from `package_info_plus` ("Owner · 1.0.0") |

- [ ] **Tests first:**
  - domain: the moved `cloud_subscription_test` cases pass in the package, and Windows still passes
  - mobile:
    - `plan card title, pill and colour for each of the 8 kinds`
    - `Phones on your plan`
    - `no prices or Pay words` (the existing store-safe test stays green)
    - `Sign out clears everything and returns to Welcome`
    - `cached size and clear`
    - `deletion opens the page`
    - `Remove this phone asks for the PIN, marks the member revoked, deletes the login and wipes local data`
    - `Remove this phone offline shows the message and keeps the session`
    - `More shows the app version`
- [ ] **Owner check:** Settings shows the same plan name, period, until date and days left as PC Settings → Cloud. Sign out → Welcome; pairing again works. Account & Privacy → **Remove this phone** → PIN → Welcome; the PC shows the phone as removed; pair again works. **Request account deletion** opens the web page.
- [ ] **Commit** `feat(mobile): 15, 16 and More on live data`.

### Task 12: PDFs with the Windows document code (one document per step, each owner-checked)

**Files:**
- Create `packages/showroom_pdf` (deps: `pdf`, `intl`). Inputs are plain classes and the output is `Future<Uint8List>`. Logo bytes and font bytes are passed in, so each app loads them its own way.
- Windows services (`StatementService`, `ReportPdfService`) keep their public methods and their file saving, but build through the package.
- Mobile `features/pdf/pdf_preview_screen.dart` shows the bytes with `printing`'s `PdfPreview` (pinch zoom, page count from the PDF).

Each sub-task moves the builder code from the Windows service **as is** (no redesign); Windows calls it, and mobile maps its dataset to the same input class.

| Preview element | Wired to |
|---|---|
| Pages | the real PDF pages; "Page x of y" from the document |
| **Save PDF** | Android save dialog (`printing.sharePdf` with a file name / `FilePicker.saveFile`); "Saved to <folder>" toast. Cancel → "Save cancelled. No file was written."; failure → "Could not save the PDF." with **Retry** |
| **Share** | the system share sheet (WhatsApp, email … chosen by Android) |
| File name | the same pattern as Windows `PdfOutput` (`ShowroomPulse_<doc>_<name>_<date>.pdf`) |
| "As of" line | `pcSeenAt` |
| Logo | the showroom logo is a PC file (not synced in R1), so the app logo is used — the same fallback Windows uses when there is no logo |
| Demo | keeps the simulated Save/Share sheet |

- [ ] **12a Contract statement (28)** ← `StatementService.generateSingleStatement`. Tests: `package builds a statement with the contract's rows and totals` (bytes start with `%PDF`, page count ≥ 1, text contains the contract number and remaining balance); Windows `statement_service_test` still passes.
- [ ] **12b Customer statement (31)** ← `ReportPdfService.generateCustomerStatement`.
- [ ] **12c Investment report (44)** ← `ReportPdfService.generateInvestmentReport`.
- [ ] **12d Reports (13)** ← `generateProfitReport` and `generateRevenueStatement`.
- [ ] **12e Stock list (19)** — Windows has no stock PDF, so build it in the package from the same `pdf_kit` header, table and footer to match the others.
- [ ] **Owner check (each):**
  1. Make the same document on the PC and the phone for the same contract / customer / period: same layout, same figures.
  2. The PC PDF still looks exactly as before.
  3. Save on the phone → the file is in the chosen folder. Share → WhatsApp opens with the file.
- [ ] **Commit after each** `feat(pdf): <document> shared by Windows and mobile`.

### Task 13: R1 gate — end to end

- [ ] Rules with a phone token (`tools/sync_spike`, live, test workspace):
  - `a paired phone reads records, subscription and workspace`
  - `it cannot write records, commands or the workspace`
  - `it cannot write pcSeenAt`
  - `a revoked phone reads nothing`
  - `a phone can revoke only its own member doc, only from active, only with revokedBy phone`
  - `a phone cannot set its member back to active`
  - `another workspace is closed`
- [ ] Totals: a script compares stock count, outstanding EMIs, cash per pool and tax due between the PC (`CloudTotals`) and the phone mapper on the same records — exact match.
- [ ] Sample sweep: the grep from Global Constraints lists Demo code only.
- [ ] `flutter build apk --release` (signed with the owner's upload key, kept outside the repo); install it; the first start offline shows Welcome; Demo works with no network.
- [ ] **Owner check:** the whole flow once on a real phone: pair → PIN → every screen (check each chip, count and date against the PC) → PDFs → airplane mode → Turn off Cloud on the PC → revoke.
- [ ] Update [mobile-r1-ui-tasks.md](mobile-r1-ui-tasks.md) and the plan's R1.7 status; **Commit** `docs(mobile): R1 wiring done`.

---

## Order and gates

`0 → 1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9 → 10 → 11 → 12a…e → 13`. Each task ends with its **Owner check**; the next task starts only after the owner's OK and the commit. Tasks 5–9 only change where data comes from; if a figure differs from the PC, stop and fix the shared rule before going on.
