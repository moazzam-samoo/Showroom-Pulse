# Mobile R1: Firebase Wiring, Screen by Screen — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: **superpowers:executing-plans** (the owner chose Native execution on 2026-12-07: one agent implements every task in its session, then one fresh reviewer checks the whole branch at the end). Steps use checkbox (`- [ ]`) syntax for tracking. **One task at a time:** finish a task, ask the owner to check it by hand (its "Owner check"), fix what they report test-first, commit only after their OK, then start the next task.

**Goal:** Replace every piece of sample data in the Android R1 owner app (`mobile/`) with the real showroom data the Windows PC publishes to Firestore, one screen at a time, down to each chip, count, date and button, and render its PDFs with the same document code the Windows app uses.

**Architecture:** The phone joins a workspace with the PC's pairing code (anonymous Firebase login + `workspaces/<ws>/members/<uid>`, already allowed by the rules). It pulls `workspaces/<ws>/records` with the existing `SyncClient` over `FirestoreSyncStore` (REST with the phone's ID token). It keeps only the fields it needs (§E) in an encrypted local cache, and shows only **complete copies** of the PC's data (§A). It maps the records into the app's existing `WorkspaceDataset`. One sync status, worked out from real conditions (§B), drives every "Synced / Offline / Needs attention" chip, banner and empty state. Screens keep their widgets; only their data source changes. Demo keeps the fixtures. The Windows PDF builders move into a shared pure-Dart package `packages/showroom_pdf`, used by both apps.

**Tech Stack:** Flutter (Android), `firebase_core`, `firebase_auth` (anonymous), `http`, `packages/showroom_sync`, `packages/showroom_firestore`, `packages/showroom_domain`, `shared_preferences`, `path_provider`, `flutter_secure_storage` (PIN, cache key), `cryptography` (AES-GCM cache), `device_info_plus`, `connectivity_plus`, `url_launcher`, `mobile_scanner` (QR), `pdf` + `printing` (preview), `file_picker` (Save, Android Storage Access Framework), `share_plus` (Share), `flutter_local_notifications` + `timezone` (EMI reminders).

**Spec:** [multi-branch-sync-mobile.md](multi-branch-sync-mobile.md) §7 and §9 R1.6–R1.7, [mobile-r1-ui-master-prompt.md](../design/mobile-r1-ui-master-prompt.md), [mobile-r1-ui-tasks.md](mobile-r1-ui-tasks.md), Windows record format [cloud_records.dart](../../lib/app/features/sync/domain/cloud_records.dart), publisher [publisher.dart](../../lib/app/features/sync/domain/publisher.dart), pairing [cloud_connection.dart](../../lib/app/features/cloud/data/cloud_connection.dart) and [pair_phone_controller.dart](../../lib/app/features/cloud/presentation/controllers/pair_phone_controller.dart), rules [firestore.rules](../../firebase/firestore.rules).

**Review history:** written 2026-12-07; decisions M1–M12 made by the owner the same day; revised the same day after an external review (sign-out slot, pairing protocol, privacy, complete copies, figure parity, settings parity, PDF save, reminders, deletion, release gate, wording) and a second self-review (release INTERNET permission, Android backup, reinstall slots, status order). Revised again after a second external review: no fallback for old PCs, rules written field by field and tested on the emulator before publishing (new Task 1b), payment status written apart from uploads, pairing and sign-out survive an app kill, one immediate wipe, last saved copy kept on errors, paid deletion that resumes and keeps Windows' "deleted" signal, business time zone, server-corrected clock, target API / 16 KB / tester rule in the release gate.

## Implementation status

The baseline tasks below are implemented. Commit references identify where each feature landed. Use the [A–Z test checklist](../testing/mobile-r1-release-checklist.md) to record device and release results.

| Task | Status and evidence |
| --- | --- |
| 0 · Firebase bootstrap and Android manifest | Complete in `465d08f`. Startup, Demo and manifest tests passed. Current release signing is tracked under Task 13. |
| 1 · Sync data core and encrypted cache | Complete in `5f7fec9`. Pull, cache, mapping and PC/mobile fixture parity are covered by automated tests. |
| 1b · Windows heartbeat and rules | Complete in `2e4902b` + follow-up `WorkspaceStatus.turnOn` and `GoOnlineController.onConnected` reconnect fix. 314 Windows cloud tests and Firestore emulator rules/sync suites passed. |
| 2 · QR and code pairing | Complete in `f7c1cbd`. Reinstall and full-plan same-phone replacement are covered in `d058970` and `4dff80e`. |
| 3 · PIN, session and revoke | Complete in `1e22a85`. Offline startup, App Lock, revoke and local cleanup have automated coverage. |
| 4 · Home and sync status | Complete in `24b0bcc` + follow-up parity fix. Draggable KPI cards, full showroom Recent Activity + View All sheet, and Net Profit expense-deduction parity are tested. |
| 5 · Stock and Bike Detail | Complete in `64518d3`. Owner authorized commit after the screen and debug launch checks. |
| 6 · Installments and Contract Detail | Complete in `a031cfd`. Owner accepted the screen and darker status chips. |
| 7 · Customers and Customer Profile | Complete in `7b5346b`. Owner accepted the screen. |
| 8 · Investment & Capital | Complete in `870e106`. Owner accepted the screen. |
| 9 · Reports | Complete in `f117e96` + follow-up Expenses breakdown sheet and Windows Net Profit/refresh alignment. Automated parity and UI checks pass. |
| 10 · Alerts and reminders | Complete in `c86c4d8`. Automated checks passed. The Android notification permission and morning delivery checks are in the A–Z checklist. |
| 11 · Settings, More and privacy | Complete in `c86c4d8` and `9422f3e` + default live HTTPS `showroompulse.web.app` policy/deletion URLs and Android `https` `<queries>`. Offline privacy copy, external browser links and the About Us page are verified. |
| 11b · Owner-request deletion | Complete in `96431d0`. Admin and interrupted deletion tests passed. The disposable live workspace check remains. |
| 12a–e · PDFs | Complete in `c86c4d8` + `ReportPdfKit.safeText` ASCII normalization and `Profit By Maker` per-row `Total Profit` fix (`packages/showroom_pdf`: 9/9 passed). Native file picker, viewer and share-sheet verification is in the A–Z checklist. |
| 13 · Release gate | Mobile (428 tests, `flutter analyze` 0 issues) and Windows suites (314 cloud tests, 3 login flow tests), encrypted cache checks, Firestore emulator suites, debug build, 16 KB static verification, live Firebase Hosting (`https://showroompulse.web.app/` with `moazzamsamoo819@gmail.com`), and manual checklist `A–X` + `Y` live pages/in-app link are complete. Remaining: Admin disposable live deletion test (`Y` part 2), Android upload keystore (`mobile/android/key.properties`), signed release APK/AAB, and `Z · Final release smoke`. |

## Global Constraints

- Repo rules in [AGENTS.md](../../AGENTS.md): test first (failing test, watch it fail, then code); every Dart file ends with `// Authored by: Moazzam Samoo`; commits end with the `Co-Authored-By` line; branch `feature/multi-branch-sync`; never push unless asked.
- The phone is **read only** for showroom data in R1. It never writes `records/`, `commands/` or `workspaces/<ws>`. It writes only: its own pairing request (`pairings/<code>`), and its own member doc when it removes itself (Task 1b rules).
- Money stays integer paisa from the record (`…Paisa` fields) to the screen; format with `SpFormatters.formatPkr` (`Rs` with lakh grouping).
- **Business time zone is `Asia/Karachi`.** The PC writes local Pakistan dates without a zone. The phone reads them as Pakistan wall time and works out "today", "this week" and "this month" in Pakistan time (`timezone` package), whatever zone the phone is set to. So a phone abroad shows the same Today's Sales as the PC.
- **The phone's "now" is corrected by the server clock.** `AppClock` keeps the offset from the `Date` header of the last Firestore reply. A phone with a wrong clock still gets the right "PC not seen for 24 h", due today and overdue.
- `maker`/`variant` in the record are `Bike.model`/`brand` on the PC. Never swap them back.
- **Every figure the phone shows that the PC also shows is computed by the same rule.** The rule lives in `packages/showroom_domain` and both apps call it. If it is not there yet, move it there first (test-first, `dart test`). The parity fixture (Task 1) proves it paisa by paisa.
- **Privacy (§E):** the phone keeps only whitelisted fields; the cache is encrypted; Android backup is off; all local data is wiped on sign-out, removal, revoke and online-copy delete.
- **No sample value may reach a production owner screen.** Review fixture references in `mobile/lib`. Demo uses its own dataset. The production entry point starts with an empty owner dataset, loads the paired copy and disables the fixture sign-in. Widget fixtures stay available to regression tests.
- **Keep the current UI wording.** Labels that stay as they are now: "Choose Showroom" (08), "App Lock" (10 and the Settings row), the "Owner" / "Demo" badge (More, Settings), "Settings", "Account & Privacy". Only texts listed in this plan change.
- Demo mode keeps the fixtures and never touches Firebase.
- No photos in R1: placeholders stay.
- No prices, Pay buttons or purchase links on the phone (plan §14). Renewal text stays "Renew on your Windows PC: Settings → Cloud".
- Firebase console changes and rules publishing are done by the owner; the agent prepares the file and the exact steps.
- Live checks use the owner's PC with their OK, or a test workspace; never change the real showroom's data.

## Owner decisions

### Decided 2026-12-07

The owner accepted every recommendation in this table, with two additions:
- **M1:** the Sign In button is removed from Welcome entirely, and so is every other way into the email login (03 "Sign in instead", 09 "Switch account", Choose Showroom "Sign In with Another Account" / "Sign In Again"). **Enter Pairing Code / Scan QR** takes the filled primary style that Sign In had.
- **M4:** see "Deleting data" below.

| # | Decision | Decided | Why |
|---|---|---|---|
| M1 | How a phone joins in R1 | **Pairing code / QR only.** 05 Sign In and 06 Password Recovery stay in the code but nothing opens them. | An owner email/password login on the phone gets the PC's token (`role: authority`), which the rules let write `records/`. A paired phone (anonymous + `members/<uid>`) can only read, and the PC can Revoke it. |
| M2 | "Updated from PC", "Cloud off on PC" | **PC heartbeat** on `workspaces/<ws>` (Task 1b): `pcSeenAt`, `pcCloudOn`, plus `publishedSeq` and `proofState` (added after review, see §A and Task 11). | Records carry no time and no "complete" mark. |
| M3 | Phones in Settings | **"Phones on your plan: 5"** (limit only). | A phone can read only its own member doc. |
| M4 | Account deletion (16) | **Web page** for deleting the showroom's online data; **Remove this phone** in the app. | See below. |
| M5 | Biometrics | **PIN only in R1.** | Fewer permissions for the store review. |
| M6 | Contract and invoice numbers | **Windows adds `number` (its local id) to contract and sale records**; the phone shows "Contract #12" / "Invoice #34" like the PC. | Ids are not synced today. |
| M7 | Branch line | **"Main branch"** in R1. | No branch name exists yet. |

### Added after review (decided 2026-12-07)

The owner accepted every recommendation in this table.

| # | Decision | Decided | Why |
|---|---|---|---|
| M8 | What **Sign Out**, **Forgot PIN** and **Remove this phone** do to the phone's slot on the PC | **All three release the slot.** The phone marks its own member doc `revoked` (`revokedBy: 'phone'`), deletes its anonymous login and wipes local data. Coming back always means pairing again. If it is offline, the local data is wiped at once and the slot is released the next time the app is online (the login is kept until then, only for this). | An anonymous login cannot be restored after sign-out, so a kept slot would be useless and would block a new pairing on a 1-phone plan (the PC counts `active` members). Used by Tasks 3 and 11. |
| M9 | EMI reminders | **Local notifications only in R1**, as the main plan's R1 table already says ("FCM push later"). | No push server in R1. |
| M10 | Customer data on the phone | **Kept:** name, full phone (for Call), masked CNIC. **Dropped on arrival:** full CNIC, father's name, address, alternative phone, notes, all witness and supplier records, used-bike seller (`purchaser*`) details. | Masking on screen is not privacy; the phone should not hold what it does not show (§E). |
| M11 | Deleting a **paid** showroom's online data on request | A new License Manager action **Delete on owner's request** (Task 11b), for any plan state, after the request is verified through the owner's registered email. | `deleteNow` today is only for unpaid trials. |
| M12 | QR | **Real camera scan** (`mobile_scanner`). The camera is asked for only when Scan QR is tapped; typing the 6 digits always works. | The button says "Scan QR", so it must scan. |

### Deleting data (M4, M8, M11)

| What the owner wants | How it works | Why |
|---|---|---|
| **Remove this phone** (sold, lost or no longer used) | 16 **Remove this phone** → PIN → M8 (slot released, login deleted, everything local wiped) → Welcome. On the PC the phone shows as removed. | Immediate. Nothing of the showroom changes. |
| **Sign Out** / **Forgot PIN** | the same as Remove this phone (M8), with their own wording | |
| **A lost phone** | on the PC: Settings → Cloud → Phones → **Revoke**. At its next refresh the phone wipes itself at once (§E); until then it cannot read anything new. | |
| **Delete the showroom's online data / account** | 16 **Request account deletion** → opens the public deletion page. The page asks for the showroom name and the account email. The developer replies to the **registered** email (Firebase Auth) and waits for the owner's "yes" from that address. Then the License Manager's **Delete on owner's request** (Task 11b) runs; if it is cut off, it resumes. The online copy is gone within 30 days, and a confirmation goes to the same email. The PC's own data is never touched; the PC shows "online copy deleted" and the owner can Go Online again with a new account. | A read-only phone must not be able to wipe the showroom's cloud copy: one wrong tap or a stolen phone would lose everything. Play accepts a web page plus an in-app entry. |

The website pages (privacy policy, deletion request) are written in the store/legal work, outside this plan. The app links to them through two constants, `kPrivacyPageUrl` and `kDeletionPageUrl`. Task 13 refuses a release while they are placeholders.

## Review Focus

1. **A pull in the middle of a PC publish, or from a PC that stopped half way** (the PC sends 400 records at a time): the phone must never show a sale without its payment or tax record. It applies only copies the PC marked complete (`publishedSeq`), with no fallback (§A). Tests in Task 1 (`a pull during a publish keeps the last complete copy`, `a PC that stopped after chunk 1 is never applied`).
2. **Revoked phone or deleted online copy** while a screen, a detail or a PDF preview is open: everything closes, local data is wiped at once, and a refresh that was already running cannot save its data back. Never a crash or an endless spinner. Tests in Tasks 1 and 3.
3. **Offline start with a cache** and **first start with no cache**: cached data with the real "Offline · <time>" chip / the "Offline · No saved snapshot" state on every tab. Test in Task 3 and in each screen task (`offline states`).
4. **Tombstones** (`deleted: true`): a deleted sale or bike disappears from every list, count and total after the next pull. Test in Task 1.
5. **A large showroom** (thousands of records): the first pull pages through `changesAfter` (500 per page); later pulls fetch only newer records. Test in Task 1.

---

## A. What the phone reads, when, and the "complete copy" rule

| Read | Path | When | Cost |
|---|---|---|---|
| Member doc | `workspaces/<ws>/members/<uid>` | each refresh and at start | 1 read |
| Workspace doc | `workspaces/<ws>` (`changeSeq`, `publishedSeq`, `pcSeenAt`, `pcCloudOn`, `proofState`) | each refresh: before and after the records | 2 reads |
| Records | `workspaces/<ws>/records` with `seq > appliedSeq`, 500 per page | when `publishedSeq > appliedSeq` | 1 read per changed record |
| Subscription | `subscriptions/<ws>` | each refresh | 1 read |
| Pairing | `pairings/<code>` | on 09 only (Task 2) | 1 read each |

**Refresh triggers** (one at a time; a second request while one runs is dropped, not queued):
- the app is opened and unlocked;
- the app comes back after more than 1 minute away;
- pull-to-refresh on Home, Stock, Installments, Customers, Investment, Reports or Alerts;
- the **Retry** / **Check Again** buttons;
- a 5-minute timer while the app is in the foreground.

There is no refresh in the background in R1.

**Why a complete copy matters.** The PC publishes in chunks of 400 records, and every chunk raises `changeSeq` (`publisher.dart` `_round`). A phone that pulls between two chunks could get a sale without its payment or tax record. So the PC now writes `publishedSeq` = its `lastSeq` **only after a whole publish round has finished** (Task 1b). The phone applies data only when it can prove it has a complete copy.

**One refresh, in order:**
1. Read the member doc.
   - `revoked` → stop; the session ends (§B row 1).
   - Not found → stop; the online copy was deleted (§B row 2). Only the developer's workspace delete (`_deleteWorkspace` in `tools/license_admin`) removes member docs; Revoke only sets `revoked`. Task 1b adds a test that keeps it so.
2. Read the workspace doc → `changeSeq₁`, `publishedSeq`. If `publishedSeq == appliedSeq`, skip to step 5.
3. Pull every record with `seq > appliedSeq` into a **staging** copy (the cache on disk is not touched yet).
4. Read the workspace doc again → `changeSeq₂`. Apply the staging copy only if `changeSeq₁ == changeSeq₂ == publishedSeq`; then `appliedSeq = publishedSeq`. Otherwise drop the staging copy, keep showing the last complete copy, and try again in 30 s (at most 3 times per refresh; after that the chip stays as it was and the next trigger tries again).
5. Read the subscription.
6. Check the session generation (§E). If the session ended while this refresh ran, throw the result away. Otherwise save the cache (encrypted, §E), map it, and notify the screens.

**No fallback for an old PC.** A `changeSeq` that does not move proves nothing: a PC that sent chunk 1 of 3 and then closed also leaves it still. So the phone applies data **only** when `publishedSeq` exists:

| Workspace doc | Phone (no cache yet) | Phone (with a cache) |
|---|---|---|
| no `publishedSeq`, `pcSeenAt` also missing (Windows app too old) | "Update Showroom Pulse on your PC" screen: "Your PC needs the latest Showroom Pulse before this phone can show data." + **Check Again** | keeps the cache; chip "Needs attention · Update PC app" |
| `pcSeenAt` present but no `publishedSeq` yet (updated PC, first complete upload not finished) | "Waiting for your PC's first complete upload. Keep Showroom Pulse open on the PC." + **Check Again** | keeps the cache; chip unchanged |
| `publishedSeq < changeSeq` for more than 15 minutes (upload stuck half way) | the same waiting screen | keeps the cache; Alerts: "Your PC's last upload did not finish. Open Showroom Pulse on the PC." |

## B. Sync status: every chip, banner and empty state from one value

`SyncStatusResolver` (new, `mobile/lib/data/sync_status.dart`) gives the `SyncScenario` the screens already use, plus a `planAttention` flag. It picks the first row that matches, top to bottom:

| # | Condition (real) | `SyncScenario` | Home subtitle chip | Other screens |
|---|---|---|---|---|
| 1 | Member `revoked` | (session ends) | — | **immediate** wipe (§E) → 09 "Removed on the PC" |
| 2 | Member missing, or workspace doc missing, or subscription `deleting` / `deleted` | (session ends) | — | **immediate** wipe (§E) → Welcome with the banner "This showroom's online copy was deleted. Your PC still has all its data." |
| 3 | No cache and the first pull is running | `loading` | grey "Refreshing snapshot..." | tabs: loading view |
| 3a | No cache and the PC is too old, or its first complete upload has not finished (§A) | `loading` (blocked) | grey "Waiting for PC" | the §A screen with **Check Again** |
| 4 | No cache and no network (or the pull failed offline) | `offlineNoCache` | red "Needs attention · No snapshot" | tabs: "Offline · No saved snapshot" with **Retry** |
| 4a | No cache and the pull failed for another reason (5xx, bad data, 401 after one token refresh) | `errorRetry` | red "Needs attention · Sync failed" | tabs: "Could not load showroom data. Check your connection and try again." with **Retry** |
| 5 | Cache, last pull failed for network | `offlineCached` | amber "Offline · <pcSeenAt>" | **data from cache on every screen**; Contract Detail chip "Offline cached" |
| 6 | Cache, last pull failed for another reason | `errorRetry` | red "Needs attention · Sync failed" | **data from cache on every screen** + the banner "Could not refresh. Showing the last saved copy." with **Retry**. Today Customers, Customer Profile, Reports and the other tabs hide their data in `errorRetry`; they change to "blocked only when there is no cache" |
| 7 | Pull OK, subscription `expired` or `unpaid` | `synced` + plan attention | red "Needs attention · <pcSeenAt>" | Settings plan card red; Alerts has a plan alert |
| 8 | Pull OK, `pcCloudOn == false` | `cloudTurnedOff` | amber "Offline · Cloud off on PC" | Contract Detail chip "Cloud off"; Alerts has a sync alert |
| 9 | Pull OK, `pcSeenAt` older than 24 h | `staleOverOneDay` | amber "Offline · <pcSeenAt>" | Contract Detail chip "Update needed"; Alerts has a sync alert |
| 10 | Pull OK | `synced` | green "Synced · <pcSeenAt>" | Contract Detail chip "Synced" |

- Row 7 comes before 8 and 9: an expired plan stops the PC from syncing (the rules' `canSync`), so it also makes the PC look stale; the plan is the real reason.
- The time on every chip and on PDFs ("As of …") is **`pcSeenAt`**.
- Network failure = `SocketException`, `TimeoutException` or `ClientException`, or `connectivity_plus` reports no network. A 401 refreshes the token once, then counts as row 4a / 6.
- The screens' "Online copy deleted" states stay in the code for Demo and tests only; an owner session never reaches them, because rows 1–2 end the session.
- `isRefreshing` drives only the pull-to-refresh spinner; the chip keeps its last value until the refresh ends.

## C. Record → screen field map

The mapper (`RecordMapper`) fills the existing mobile models. **Bold** fields are not in the record today; the second column says how they are made. Every figure marked *parity* is checked against the Windows result in the Task 1 parity test.

| Mobile field | From | Notes |
|---|---|---|
| `WorkspaceDataset.workspaceUid` | saved workspace | |
| `.showroomName`, `.ownerName` | `settings` record `showroomName`, `ownerName` | empty → "Showroom" / "" |
| **`.branchName`, `.branchCode`, `.branchUid`** | M7: "Main branch", "", `settings.branchId` | |
| **`.lastSyncedAt`** | `pcSeenAt` (§B) | |
| `BikeRecord.*` | `bike`: `maker`, `variant`, `modelYear`, `color`, `engineNumber`, `chassisNumber`, `registrationNumber`, `status`, `condition`, `purchasePricePaisa`, `cashSalePricePaisa`; `fundedBy*Paisa` → the `fundedBy` map | unknown `status`/`condition` → skip the bike |
| **`BikeRecord.papersSummary`** | from `isDealerPapersCollected`, `dealerPapersPromisedDate`, `isCustomerPapersDelivered`, `customerPapersPromisedDate`, `status` | text rule in Task 5 |
| `CustomerRecord.fullName`, **`.phone`** (new, full, for Call), **`.dateRegistered`** (new, for the sort) | `customer.fullName`, `phoneNumber`, `dateRegistered` | M10 |
| **`.initials`** | first letters of the first two words of `fullName`, upper case | |
| **`.maskedPhone`** | `0300-•••4567` from the phone | |
| **`.maskedCnic`** | `35202-•••••••-1`, made at mapping time; the full CNIC is dropped (M10) | |
| **`.searchKeys`** (new) | name in lower case + phone digits + the CNIC's first 5 and last digit | search without keeping the full CNIC |
| `ContractRecord.*` | `contract`: `bikeUid`, `customerUid`, `contractDate`, `firstDueDate`, `cashPricePaisa`, `markupType`, `totalMarkupAmountPaisa`, `totalAmountPaisa`, `downPaymentPaisa`, `months`, `monthlyEmiPaisa`, `totalPaidPaisa`, `status`, `isWaived` | `totalAmountPaisa` is already net of discounts (the PC lowers it when it gives a discount) |
| **`.contractNumber`** | M6: `contract.number` → `#12`; missing → first 6 characters of the uid | |
| **`.lastInstallmentPaisa`** | `InstallmentCalculator`, from total − down payment, months and EMI | showroom_domain |
| **`.taxPaisa`** | the live (not cancelled) `taxRecord` whose `saleUid` is the contract's sale | 0 when none or cancelled — *parity* |
| **remaining balance** | `totalAmountPaisa − totalPaidPaisa`; 0 when status is `completed` or `isWaived` | *parity*; fix `ContractRecord.remainingPaisa` |
| `PaymentRecord.*` | `payment`: `contractUid`, `amountPaisa`, `paymentDate`, `method`, `isDownPayment` | payments of a missing contract are skipped |
| `SaleRecord.*` | `sale`: `saleType`, `saleDate`, `bikeUid`, `customerUid`, `contractUid`; `totalAmountPaisa` → `netAmountPaisa`; `receivedAmountPaisa` → `receivedPaisa` | |
| **`.invoiceNumber`** | M6: `sale.number` → `#34` | |
| **`.taxPaisa`** | the sale's live `taxRecord` | *parity* |
| **`.profitPaisa`** | the Windows Reports rule (Task 9) | *parity* |
| **Today's Sales** (Home) | sum of `receivedAmountPaisa` over **all** sales dated today, cash and installment (installment = down payment), like `SalesService.calculateDashboardStats` | *parity*; the mobile getter `todayCashSales` changes to all sales |
| `ExpenseRecord.*` | `expense`: `category`, `description`, `amountPaisa`, `date` | |
| **`.withdrawnFrom`** | the `investment` row with `category == 'expense'` and `expenseUid` = this expense: `returnPersonalPaisa`, `returnPartnershipPaisa`, `returnOtherPaisa`, `returnLoanPaisa` (that is where `ExpenseService._fill` keeps the split) | *parity*; legacy expenses without a ledger row → an empty split |
| `PoolSummary` (4 pools) | `investment` rows + the bikes' `fundedBy*`, the same formula as `InvestmentService.getCategoryFinancials` (moved into `showroom_domain` if it is not there) | *parity* |
| `TaxReceiptRecord` | `taxRecord`: `receiptNumber`, `saleUid`, `issuedAt` → `date`, `netPaisa`, `taxPaisa`, `grossPaisa`, `cancelledAt`, `cancellationReason` → `cancelReason` (the exact Windows field names from `SaleTaxRecord.toJson`) | the period of a receipt is its `issuedAt` |
| **`WorkspaceDataset.taxEnabled`** (new) | `taxConfig.enabled`; the rest of `taxConfig` (mode, STRN, rules) is dropped | the Investment tax card rule (Task 8) |
| `TaxRemittanceRecord` | `taxRemittance` | |
| `AlertRecord` | built on the phone (Task 10) | not a record |
| `SubscriptionInfo` | `subscriptions/<ws>` + `proofState` through the shared status rule (Task 11) | |

## D. Sample values to replace (checklist)

| Where | Now | Becomes | Task |
|---|---|---|---|
| `FixtureClock.now/today` in the `fixture_ledger_builder.dart` getters, `customers_screen.dart:76`, `owner_home_screen.dart:274`, `contract_detail_screen.dart:152`, `installments_screen.dart:210`, `reports_calculator.dart:91-92` | fixed at 10 Dec 2026 | `AppClock.now()` (device local time; tests pass a fixed clock) | 1 |
| `owner_home_screen.dart` stale text `'08 Dec, 4:12 pm'` | fixed | `pcSeenAt` | 4 |
| `app_lock_screen.dart:97` `'Sample Motors · Saddar'` | fixed | saved showroom · branch | 3 |
| `device_access_screen.dart:129, 217, 236` | fixed showroom and date | from the pairing and the member doc (Task 2) | 2 |
| `choose_workspace_screen.dart:101-229` | fixed names and dates | the saved workspace (Task 3); title "Choose Showroom" stays | 3 |
| `pairing_code_screen.dart:30, 169` default phone name | `SampleFixtures.defaultPhoneName` | the device model (`device_info_plus`) | 2 |
| `pairing_code_screen.dart:83, 241-279` simulated QR scanner | fixed code | real camera scan (M12) | 2 |
| `alerts_screen.dart:115` `'Today · 10 Dec 2026'` | fixed | `Today · <today>` | 10 |
| `reports_calculator.dart:207-210` `'Sep 2026'`…`'Dec 2026'` | fixed months | the last 4 months from `AppClock` | 9 |
| `installments_screen.dart:133-134` `'Sample Customer'`, `'Motorcycle'` | fallback names | "—" when the customer or bike is missing | 6 |
| `owner_home_screen.dart:479-481` `'Walk-in Customer'`, `'Motorcycle'` | fallback names | "Walk-in Customer" only when `customerUid` is null; a missing bike → "—" | 4 |
| `sp_state_view.dart:18` `'Loading sample snapshot...'` | sample wording | "Loading showroom data..." | 4 |
| `settings_screen.dart:220` "Phones used `x / y`" | sample | M3: "Phones on your plan: y" | 11 |
| `pdf_preview_screen.dart` "Save PDF (Simulated)", "(Preview)" share targets, "Local UI preview" | simulated | real Save and Share for the owner; Demo keeps the simulated sheet | 12 |
| `account_privacy_screen.dart` "Cached documents cleared (preview)", cached MB | sample | the real size of the PDF folder; clear deletes it | 11 |
| `app_lock_setup_screen.dart:272` "Simulated preview toggle" | sample | fingerprint row hidden (M5) | 3 |
| `MockAppController._ownerSession` built from `SampleFixtures.buildOwnerWorkspace()` | fixtures | `WorkspaceSource` | 1 |

## E. Privacy on the phone

| Rule | How | Task |
|---|---|---|
| Keep only what is shown | `RecordMapper` builds a **slim record** per type from a whitelist (the §C fields). The cache stores slim records, never the downloaded document. Types `witness`, `supplier` and `batch` are dropped on arrival; `taxConfig` keeps only `enabled`. Full CNIC, father's name, address, alternative phone, notes and `purchaser*` are dropped (M10). | 1 |
| Encrypted at rest | The cache file is AES-GCM encrypted with a random 256-bit key kept in `flutter_secure_storage` (Android Keystore). A key that cannot be read → the cache is deleted and pulled again. | 1 |
| Not in Android backups | `android:allowBackup="false"` and `android:dataExtractionRules` that exclude everything; PIN and key live in secure storage, which is also not backed up. | 0 |
| Wiped when access ends — **at once, one behaviour everywhere** | sign-out, Forgot PIN, Remove this phone (M8), revoke (§B row 1), online copy deleted (§B row 2). One function, `LocalWipe.all()`, used by all five, in this order: (1) raise the **session generation**, so any refresh already running throws its result away instead of saving it back; (2) close every open route above the entry screen (details, PDF preview, sheets, dialogs) with `popUntil`; (3) delete the cache file, cache key, PIN, session, read marks, scheduled reminders and the saved-PDF folder; (4) show the end screen. No "tap OK first" step. | 3 |
| What still crosses the network | the full documents are downloaded over HTTPS before slimming (the rules allow a member to read whole records). Narrowing what the cloud holds is R2 work (a phone view of records), noted in the main plan. | — |

---

## File Structure

```
packages/showroom_firestore/lib/src/firestore_docs.dart      NEW  get / update-with-precondition of one document (REST)
packages/showroom_domain/lib/src/...                         MODIFY  shared rules moved here when needed (pools, today's sales, report profit, plan status)
packages/showroom_pdf/                                       NEW  pure-Dart PDF builders shared by Windows and mobile
  lib/showroom_pdf.dart, lib/src/pdf_kit.dart (colors, fonts, header, footer, table), lib/src/<document>_pdf.dart
lib/app/features/sync/domain/cloud_records.dart              MODIFY  M6 `number` on contract and sale
lib/app/features/sync/domain/publisher.dart                  MODIFY  heartbeat + publishedSeq after a complete round
lib/app/features/cloud/...                                   MODIFY  Turn off heartbeat; proofState in the heartbeat
firebase/firestore.rules                                     MODIFY  heartbeat fields; phone self-revoke
tools/license_admin/lib/subscription_repository.dart         MODIFY  Delete on owner's request (Task 11b)
tools/license_manager/lib/src/...                            MODIFY  its button and dialog (Task 11b)
firebase/rules_test/, firebase/firebase.emulator.json        NEW  emulator tests for the rules (Task 1b)
test/fixtures/parity/                                        NEW  Windows-made records + expected figures (Task 1)
mobile/lib/firebase_options.dart                             NEW
mobile/lib/data/app_clock.dart                               NEW  AppClock (now / fixed for tests)
mobile/lib/data/sync_status.dart                             NEW  SyncStatusResolver (§B)
mobile/lib/data/workspace_source.dart                        NEW  interface; FixtureWorkspaceSource for Demo/tests
mobile/lib/data/local_wipe.dart                              NEW  §E wipe
mobile/lib/data/cloud/cloud_session.dart                     NEW  anonymous sign-in, uid, ID token, delete login
mobile/lib/data/cloud/pairing_client.dart                    NEW  pairing request, decision, member status, self-revoke
mobile/lib/data/cloud/record_cache.dart                      NEW  slim records + appliedSeq + heartbeat, encrypted
mobile/lib/data/cloud/record_mapper.dart                     NEW  §C + §E whitelist
mobile/lib/data/cloud/cloud_workspace_source.dart            NEW  §A refresh with staging
mobile/lib/data/session_store.dart                           NEW  saved workspace, showroom, branch, phone name, pending release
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
abstract interface class AppClock {
  DateTime now();                                           // Asia/Karachi wall time, corrected by the server offset
  void serverDate(DateTime utc);                            // from each Firestore reply's Date header
}                                                           // SystemClock, FixedClock(DateTime)

// mobile/lib/data/workspace_source.dart
abstract interface class WorkspaceSource {
  Future<WorkspaceDataset?> cached();                       // null: nothing cached yet
  Future<WorkspaceLoad> refresh();                          // §A order
}
sealed class WorkspaceLoad {}
// Loaded(dataset, heartbeat, subscription) | Incomplete(cached) | NeedsPcUpdate(cached?) | WaitingFirstUpload(cached?)
// | Offline(cached?) | Failed(message, cached?) | Revoked | Deleted
class Heartbeat { DateTime? pcSeenAt; bool? pcCloudOn; int? publishedSeq; String? proofState; DateTime? proofAt; }

// mobile/lib/data/sync_status.dart
class SyncStatusResolver {
  static (SyncScenario scenario, bool planAttention) resolve({
    required WorkspaceLoad? last, required bool hasCache, required bool refreshing,
    required DateTime now, Heartbeat? heartbeat, CloudPlanKind? plan,
  });
}

// mobile/lib/data/cloud/cloud_session.dart
class CloudSession {
  Future<String> ensureSignedIn();                          // anonymous; returns uid
  Future<String?> idToken({bool refresh = false});          // matches showroom_firestore IdTokenSource
  String? get uid;
  Future<void> deleteLogin();                               // User.delete(); falls back to signOut
}

// mobile/lib/data/cloud/pairing_client.dart
class PairingClient {
  Future<PairingAsk> ask(String code, String phoneName);    // asked | unknownCode | usedOrExpired | offline
  Future<PairingDecision> decision(String code);            // waiting | paired(ws, showroom) | denied | closed (404 after asking)
  Future<MemberState> member(String ws);                    // active(pairedAt) | revoked | missing | offline
  Future<bool> removeSelf(String ws);                       // member → revoked by phone; false when offline
}

// mobile/lib/data/local_wipe.dart
abstract final class LocalWipe {
  static int get generation;                                // raised by all(); a refresh checks it before saving
  static Future<void> all({required WipeEnd end});          // §E order; end = removed | deleted | signedOut
}

// mobile/lib/data/session_store.dart — survives an app kill (prefs), cleared by LocalWipe except where noted
class SessionStore {
  PendingPairing? pendingPairing;                           // {code, phoneName, askedAt}, saved BEFORE ask()
  String? pendingRelease;                                   // ws whose slot must still be released; saved BEFORE the wipe, NOT cleared by it
  SavedSession? session;                                    // {ws, showroom, phoneName}
}
```

`MockAppController` keeps its name and public API, so the existing tests keep compiling. It gains a constructor `MockAppController({WorkspaceSource? owner, PairingClient? pairing, PinStore? pin, SessionStore? session, AppClock? clock})`; with no arguments it behaves as today (tests, previews). `syncScenario`, `cloudPlanKind` and `pairingStatus` become values set from the real sources; their setters stay for tests.

---

### Task 0: Firebase on Android and the release manifest (no screen change)

**Files:** Modify `mobile/pubspec.yaml`, `mobile/android/app/build.gradle.kts`, `mobile/android/settings.gradle.kts`, `mobile/android/app/src/main/AndroidManifest.xml`, `mobile/lib/main.dart`, `mobile/.gitignore`; Create `mobile/lib/firebase_options.dart`, `mobile/android/app/src/main/res/xml/data_extraction_rules.xml`, `mobile/android/app/src/main/res/xml/backup_rules.xml`. `mobile/android/app/google-services.json` is already in place (owner, 2026-12-07; checked: package `com.showroompulse.mobile`, project `showroom-management-syst-6a941`).

- [ ] **Step 1: Failing tests.**
  - `test/app_start_test.dart`: `app starts at Welcome with Firebase faked` (a fake `FirebaseInitializer`; expects Welcome).
  - `test/android_manifest_test.dart` (reads the XML file):
    - `main manifest asks for INTERNET` — today only the debug and profile manifests have it, so a release build could not reach Firebase.
    - `allowBackup is false and dataExtractionRules exclude everything`.
- [ ] **Step 2:** Add the dependencies from the Tech Stack line, the Google services Gradle plugin, `minSdk` 23, and the manifest entries. `main.dart` awaits `FirebaseInitializer.init()` before `runApp`. If init fails, the app still opens (Demo works) and the owner flows show "Unable to verify access" (01).
- [ ] **Step 3:** Add `android/app/google-services.json` and `flutter_*.png` to `mobile/.gitignore`; delete the stray `mobile/flutter_01.png`.
- [ ] **Step 4:** `flutter analyze` and `flutter test` are clean; `flutter build apk --debug` **and** `flutter build apk --release` both succeed. Print the debug SHA-1 (`gradlew signingReport`) for the owner's optional API-key restriction.
- [ ] **Owner check:** install the debug APK → Welcome looks the same → View Demo works → Exit Demo.
- [x] Committed in `465d08f`.

### Task 1: Data core — clock, parity fixture, pull, complete copies, encrypted cache, map (no screen change)

**Files:**
- Create: `packages/showroom_firestore/lib/src/firestore_docs.dart` (+ export, test); `mobile/lib/data/{app_clock,sync_status,workspace_source,session_store,local_wipe}.dart`; `mobile/lib/data/cloud/{cloud_session,record_cache,record_mapper,cloud_workspace_source}.dart`; Windows `test/fixtures/parity/parity_fixture_test.dart` (writes the fixture).
- Modify: Windows `cloud_records.dart` (M6); `fixture_ledger_builder.dart` and the 6 screen files in §D row 1 (clock only); `fixture_ledger_builder.dart` `todayCashSales` → all sales (§C).
- Tests: `mobile/test/data/*_test.dart`, Windows `test/features/sync/cloud_records_test.dart`.

**Interfaces:** Produces everything in the Interfaces block, plus:
- `RecordMapper.toDataset(List<SyncRecord> records, {required String workspace, required Heartbeat heartbeat}) → WorkspaceDataset`
- `RecordMapper.slim(SyncRecord r) → Map<String, Object?>?` (null = dropped type)
- `FirestoreDocs.get(String path) → Future<({Map<String, Object?> data, String updateTime})?>`
- `FirestoreDocs.update(String path, Map<String, Object?> fields, {List<String> serverTime = const [], bool mustExist = true})`

**The parity fixture.** A Windows test builds a real showroom in `TestEnv` with the real services:
- 3 bikes;
- a cash sale with received less than the price;
- an installment sale with a down payment and 2 EMIs;
- a contract with a discount;
- a completed contract and a waived contract;
- an expense split across two pools;
- a taxed sale and a cancelled tax receipt;
- a capital injection and a withdrawal.

It writes `test/fixtures/parity/records.json` (`CloudRecords.snapshot`) and `test/fixtures/parity/expected.json` (in paisa: Dashboard today's sales, available cash, due EMIs, each pool's injected/allocated/returned/available, each contract's remaining and next due date, Reports month and all-time sales/profit/expenses/net, tax collected/cancelled/remitted/liability). The fixture date is fixed. The mobile test loads both files and must match every number exactly. When a Windows rule changes, re-running the Windows test refreshes the fixture, and the mobile test catches the difference.

- [ ] **Step 1: Failing tests.**
  - Windows `cloud_records_test`: `contract and sale records carry number = the local id`.
  - Windows `parity_fixture_test`: `writes records.json and expected.json` (also asserts they changed only when a rule changed: the run compares with the committed files and fails if they differ, printing the diff).
  - `parity_test` (mobile): `every figure in expected.json equals the mapper's dataset` — one `expect` per figure, named after it.
  - `record_mapper_test`, one test per row of §C:
    - `maps bike maker and variant`
    - `masks phone as 0300-•••4567 and keeps the full phone for Call`
    - `masks CNIC as 35202-•••••••-1 and drops the full CNIC`
    - `initials from the first two words`
    - `contract number from number`
    - `last installment from showroom_domain`
    - `contract tax from its live tax record; a cancelled one gives 0`
    - `expense withdrawnFrom from the return*Paisa fields of its ledger row`
    - `today's sales counts installment down payments`

    Plus: `a tombstone removes the row`; `mapper skips unknown types and tolerates nulls`; `slim drops witness, supplier and batch, keeps only enabled from taxConfig, and drops every non-whitelisted field` (assert the cached JSON has no `cnicNumber`, `address`, `fatherName`, `purchaserCnic`, `strn`); `tax receipt reads issuedAt and cancellationReason`; `customer keeps dateRegistered`.
  - `business_time_test`: `today and this month are Pakistan dates on a phone set to another zone` (a sale at 23:30 PKT on the 31st counts in that month on a phone set to UTC); `AppClock uses the server Date offset` (phone clock 2 days behind → due today still right).
  - `cloud_workspace_source_test`:
    - `first pull fills the cache`
    - `pulls in pages and resumes after appliedSeq` (1,200 records → 3 pages; the next pull asks for `seq > 1200`)
    - `publishedSeq == appliedSeq skips the records read`
    - `a pull during a publish keeps the last complete copy` (a fake store that raises `changeSeq` between the two workspace reads → nothing applied, `Incomplete`, retried after 30 s)
    - `changeSeq ahead of publishedSeq is not applied`
    - `a PC that stopped after chunk 1 is never applied` (`changeSeq` moved, `publishedSeq` stayed: nothing applied, even when `changeSeq` is stable on both reads)
    - `no publishedSeq and no pcSeenAt gives NeedsPcUpdate`; `pcSeenAt without publishedSeq gives WaitingFirstUpload`
    - `publishedSeq behind changeSeq for 15 minutes raises the stuck-upload alert`
    - `offline returns Offline with the cache`
    - `5xx with no cache gives Failed without cache; with a cache, Failed with the cache`
    - `member revoked gives Revoked`
    - `member missing gives Deleted`; `subscription deleting gives Deleted`
    - `a refresh that finishes after the session ended saves nothing` (raise the generation mid-refresh → cache file unchanged)
  - `record_cache_test`: `the file on disk is not readable JSON` (encrypted); `a lost key deletes the cache`; `a cut mid-write keeps the old cache` (temp file + rename).
  - `sync_status_test`: one test per row of §B (rows 1–10 with 3a and 4a), each asserting the `SyncScenario` and `planAttention`, plus `expired plan wins over stale PC`.
  - `firestore_docs_test` (in the package, with a fake `http.Client`):
    - `get returns data and updateTime`
    - `update sends updateMask, exists precondition and server-time transforms in one commit`
    - `404 returns null`
    - `403 throws PermissionDenied`
  - `app_clock_test`: `screens use the injected clock` (pump Home with `FixedClock(2027-01-05)` → "05 Jan 2027" under Today's Sales).
- [ ] **Step 2:** Run them; all fail.
- [x] **Step 3:** Implement. Where a parity figure differs, move that Windows rule into `showroom_domain` and call it from both apps (Windows tests must stay green).
- [ ] **Step 4:** `dart test` in `packages/showroom_firestore` and `packages/showroom_domain`; `flutter test` in `mobile/` and the Windows sync tests — all pass.
- [ ] **Owner check:** nothing on screen; the agent shows the test run and the parity table (each figure, Windows vs phone). The phone app still runs on fixtures.
- [x] Committed in `5f7fec9`.

### Task 1b: PC heartbeat, payment status and Firestore rules (rules tested on the emulator, published before Task 2)

**Why before Task 2:**
- From Task 3 on, the phone loads data, and it accepts only copies the PC marked complete (`publishedSeq`). So the PC must write the heartbeat first.
- Task 3 (Forgot PIN) needs the self-removal rule live.

Testing the rules on the Firebase emulator before the owner publishes means the live rules are never the first test.

**Files:**
- Rules: Modify `firebase/firestore.rules`; Create `firebase/rules_test/` (`package.json` with `@firebase/rules-unit-testing` and `firebase-tools` as dev dependencies, `rules.test.js`, `README.md` with the one command), `firebase/firebase.emulator.json` (Firestore emulator only).
- Windows:
  - `lib/app/features/sync/domain/publisher.dart` (heartbeat after each run; `publishedSeq` only after a complete round);
  - `lib/app/features/cloud/presentation/views/cloud_settings_view.dart` (Turn off writes `pcCloudOn: false`);
  - `lib/app/features/cloud/presentation/controllers/pay_controller.dart` and `lib/app/features/cloud/domain/cloud_status_service.dart` (payment status write);
  - `packages/showroom_firestore/lib/src/firestore_sync_store.dart` (`writeHeartbeat(String ws, {required int? publishedSeq})`, `writeStatus(String ws, {bool? cloudOn, String? proofState})`).
- Tests: Windows `test/features/sync/publisher_heartbeat_test.dart`, `test/features/cloud/turn_off_heartbeat_test.dart`, `test/features/cloud/proof_state_write_test.dart`, `tools/license_admin/test/member_delete_test.dart`.

**Two separate writes from the PC:**

| Write | Fields | When | Rule |
|---|---|---|---|
| Heartbeat (sync) | `pcSeenAt` (server time), `pcCloudOn: true`, `publishedSeq` | after every publish run that ended `synced` (nothing to send included); `publishedSeq` = the `lastSeq` of that **complete** round. A run that ended `offline`, `retryLater` or cut half way writes nothing | (a), needs `canSync` |
| Status | `pcCloudOn: false` | Turn off Cloud, before signing out | (b), works after sync stopped |
| Status | `proofState` (`waiting` / `rejected` / `none`) + `proofAt` | **at once** when Pay sends a proof (`waiting`); when `CloudStatusService` sees the proof rejected (`rejected`) or accepted / gone (`none`). Never the TID, amount or picture | (b), works after sync stopped — an expired trial still shows "Payment being checked" on the phone |

A failed heartbeat or status write never fails the publish or the payment; the next run writes it again.

**Rules.** In Firestore rules `request.resource.data` is the **whole document after the write**, old fields included. So every field check runs only when that field is in `affectedKeys()`; otherwise a `changeSeq`-only update would fail on an old `pcSeenAt`.

```
// in match /workspaces/{wid}
function changed()  { return request.resource.data.diff(resource.data).affectedKeys(); }
function newData()  { return request.resource.data; }
function oldData()  { return resource.data; }

// (a) Sync: a branch PC while sync is allowed. The old changeSeq-only update still matches,
//     so a PC on the old build keeps working.
allow update: if authority(wid) && canSync(wid)
  && changed().hasOnly(['changeSeq', 'pcSeenAt', 'pcCloudOn', 'publishedSeq'])
  && (!('changeSeq' in changed())    || newData().changeSeq > oldData().changeSeq)
  && (!('pcSeenAt' in changed())     || newData().pcSeenAt == request.time)
  && (!('pcCloudOn' in changed())    || newData().pcCloudOn is bool)
  && (!('publishedSeq' in changed()) || (newData().publishedSeq is int
                                         && newData().publishedSeq <= newData().changeSeq
                                         && newData().publishedSeq >= oldData().get('publishedSeq', 0)));

// (b) Status: the PC even after sync stopped (an expired trial must still say
//     "payment being checked" and "Cloud off"). No data fields.
allow update: if authority(wid)
  && changed().hasOnly(['pcCloudOn', 'proofState', 'proofAt'])
  && (!('pcCloudOn' in changed())  || newData().pcCloudOn is bool)
  && (!('proofState' in changed()) || newData().proofState in ['none', 'waiting', 'rejected'])
  && (!('proofAt' in changed())    || newData().proofAt == request.time);

// in match /members/{uid}: the phone removes itself (M8), also after sync stopped
allow update: if signedIn() && request.auth.uid == uid
  && resource.data.status == 'active'
  && request.resource.data.status == 'revoked'
  && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['status', 'revokedAt', 'revokedBy'])
  && request.resource.data.revokedAt == request.time
  && request.resource.data.revokedBy == 'phone';
```

`authority(wid)` is required explicitly in (a) and (b). `create` stays as today (`changeSeq` only); the heartbeat is always an update after the publisher created the document.

- [ ] **Step 1: Failing emulator tests** (`rules.test.js`; tokens made with `ws`, `role`, `branch`, `device` claims like the real ones):
  - workspace (a):
    - `PC on the old build: changeSeq-only update still allowed when pcSeenAt already exists`
    - `heartbeat with pcSeenAt = request.time allowed`; `pcSeenAt set to another time refused`
    - `changeSeq going down refused`
    - `publishedSeq above changeSeq refused`; `publishedSeq going down refused`
    - `sync fields refused when the subscription's syncUntil has passed`
    - `a phone (member) cannot write any field`; `an owner token of another workspace cannot write`
  - workspace (b):
    - `proofState waiting allowed after syncUntil has passed`
    - `pcCloudOn false allowed after syncUntil has passed`
    - `proofState with an unknown value refused`; `(b) cannot touch changeSeq or publishedSeq`
  - members:
    - `a phone revokes itself with revokedBy phone and revokedAt = request.time`
    - `a phone cannot revoke another phone`; `cannot set itself active again`; `cannot change its name or role`
    - `the PC's revoke still works`
  - Windows (Dart, fake store):
    - `a publish run writes pcSeenAt and pcCloudOn true even with nothing to send`
    - `publishedSeq is written only after a complete round` (a run cut after chunk 1 of 3 writes no heartbeat; `publishedSeq` stays at its old value)
    - `Pay writes proofState waiting at once, with no TID, amount or picture`
    - `a rejected proof writes rejected; an accepted one writes none`
    - `the status write works when sync has stopped` (the fake refuses heartbeat writes but accepts status writes)
    - `Turn off writes pcCloudOn false before signing out`
    - `a failed heartbeat or status write does not fail the publish or the payment`
  - license_admin `member_delete_test`: `revoke sets revoked and never deletes the member doc`; `only the workspace delete removes member docs` (the §A step 1 rule).
- [ ] **Step 2:** Run (`npm test` in `firebase/rules_test`, which runs `firebase emulators:exec`, and the Windows tests); they fail.
- [x] **Step 3:** Change `firebase/firestore.rules` and the Windows code; all pass. The existing live tests in `tools/sync_spike` still pass on the emulator when pointed at it. The full Windows suite stays green.
- [ ] **Step 4 (owner):** publish `firebase/firestore.rules` in the Firebase console (Firestore → Rules → paste → Publish). This is the only rules publish in this plan. Publish the rules **before** running the new Windows build: the old rules refuse the heartbeat (harmless, it is retried), but the new rules must be live before the phone needs it.
- [ ] **Owner check:**
  1. After publishing, run the new Windows build: the PC keeps syncing (indicator green), and Settings → Cloud still works (the Pair a phone screen opens, the Pay screen opens).
  2. The agent reads `workspaces/<ws>` (sync_spike tool) and shows `pcSeenAt`, `publishedSeq` and `pcCloudOn: true`; after a new sale on the PC, `publishedSeq` moves up within a minute.
- [x] Committed in `2e4902b`.

### Task 2: 03 Enter Pairing Code + 09 Device Access + Welcome (real pairing)

**Files:** Create `mobile/lib/data/cloud/pairing_client.dart`; Modify `features/entry/{welcome_screen,pairing_code_screen,device_access_screen,choose_workspace_screen}.dart`, `state/mock_app_controller.dart`, `android/app/src/main/AndroidManifest.xml` (CAMERA); Tests `test/features/entry/pairing_real_test.dart`, `test/data/pairing_client_test.dart`.

**Protocol (as the Windows app and the rules do it today):**
- The PC creates `pairings/<code>` `{ws, showroom, status: 'waiting', createdAt}` and shows a 10-minute countdown.
- `ask` = `FirestoreDocs.update('pairings/<code>', {status: 'requested', phoneUid, phoneName}, serverTime: ['requestedAt'])`.
  - Not found → `unknownCode`.
  - Permission denied → `usedOrExpired`: the rules refuse a code that is not `waiting` or older than 10 minutes. **The 10 minutes limit only the request.**
- After the request the PC **stops its countdown** and waits for Allow/Deny with no time limit (`PairPhoneController.pollNow`). So the phone also waits with no 10-minute cutoff.
- The PC's decision writes only `status` (`paired` / `denied`); there is **no decision time**. The phone shows:
  - for Approved: the member doc's `pairedAt` (server time, readable by the phone itself);
  - for Denied: no date.
- If the PC closes its pairing screen without deciding, it deletes the code (`_removeUnused`), so the phone gets 404 after asking → `closed`.
- `decision` reads `pairings/<code>` every 3 s for the first 2 minutes, then every 10 s. It stops on paired/denied/closed or when 09 is left; leaving 09 and coming back resumes it while the code is saved. On `paired`: `member(ws)` must be `active`.

**Surviving an app kill.** The PC uses up the slot the moment it presses Allow, before the phone saves anything. So:
1. Before `ask`, the phone saves `pendingPairing = {code, phoneName, askedAt}` (`SessionStore`). The anonymous login itself survives a kill (`firebase_auth` keeps it).
2. Right after a successful `ask`, the phone reads the pairing doc once (readable now: `phoneUid` is this login) and adds its `ws` and `showroom` to `pendingPairing`.
3. As soon as `decision` says `paired` and `member(ws)` is `active`, the phone saves the session (`ws`, showroom, phone name) at once, **before** showing Approved. Continue only moves on to App Lock setup.
4. On every start, 01 Splash checks first: a saved session without a PIN → 10 setup; a `pendingPairing` → `member(ws)`:
   - `active` → save the session → 09 Approved (the PC allowed it while the app was closed, even if the pairing doc has since been cleaned up);
   - missing → 09 resumes polling the code; a 404 there → "closed";
   - `revoked` → "Removed on the PC".
5. `pendingPairing` is cleared on paired (after the session is saved), denied, closed, and Enter New Pairing Code.

Elements to wire:

| Screen element | Wired to |
|---|---|
| Welcome **Sign In** button | removed (M1) |
| Welcome **Enter Pairing Code** | becomes `SpPrimaryButton` (the filled style Sign In had), with the QR icon; **View Demo** stays a text action below it |
| Every other path to 05/06 | removed: 03 "Sign in instead", 09 "Switch account", Choose Showroom "Sign In with Another Account" / "Sign In Again" (replaced by **Enter Pairing Code**). Routes `signIn` and `passwordRecovery` stay registered, but nothing opens them |
| 03 Phone name field | prefilled with the device model; 1–60 characters (rules) |
| 03 Six-digit field + **Verify Pairing Code** / "Verifying..." | `PairingClient.ask` |
| 03 errors | unknown → "Enter a valid 6-digit pairing code from your branch PC."; used/expired → "This code was already used or has expired. Make a new code on the PC."; offline → "No internet connection. Connect to pair this phone." |
| 03 **Scan QR** tab | real camera scan (M12) of `showroompulse://pair?code=…`; camera permission asked only on tap; denied permission → "Camera not allowed. Type the 6 digits instead." with the Type code tab; a QR that is not ours → "This is not a Showroom Pulse pairing code." |
| 09 status badge Pending / Approved / Denied / Removed | `PairingDecision` / `MemberState` |
| 09 Pending line | "Waiting for the PC to Allow" (no countdown) |
| 09 Approved line | "Allowed by Windows PC · <pairedAt>" |
| 09 Denied line | "Declined on Windows PC" (no date) |
| 09 closed (404 after asking) | "The PC closed pairing without a decision. Make a new code on the PC." + **Enter New Pairing Code** |
| 09 Showroom row | `showroom` from the pairing |
| 09 **Check status** / "Checking status..." | one `decision` read now |
| 09 **Continue to App Lock** | saves workspace, showroom and phone name (`SessionStore`) → 10 setup |
| 09 **Enter New Pairing Code** (denied/closed) | back to 03 with the fields cleared |

- [ ] **Step 1: Failing tests.**
  - `pairing_client_test`:
    - `ask writes only status, phoneUid, phoneName and requestedAt`
    - `not found is unknownCode`
    - `permission denied is usedOrExpired`
    - `offline is offline`
    - `paired gives ws and showroom`
    - `404 after asking is closed`
    - `member gives pairedAt`
  - `pairing_real_test` (fake client):
    - `Welcome has no Sign In button and Enter Pairing Code is the primary button`
    - `no screen offers a way to the email sign in` (pump 03, 09 and 08 in every state; no "Sign in" text)
    - `phone name is prefilled with the device model`
    - `valid code goes to 09 Pending without a countdown`
    - `waiting longer than 10 minutes still waits`
    - `paired and active shows Approved with pairedAt and the showroom`
    - `Continue saves the session and opens App Lock setup`
    - `denied shows "Declined on Windows PC" without a date`
    - `closed shows the closed message`
    - `polling slows to 10 s after 2 minutes and stops when 09 is left`
    - `QR scan fills the code`; `camera denied falls back to typing`; `a foreign QR is refused`
    - `pendingPairing is saved before ask and gets ws and showroom after it`
    - `app killed after Allow: the next start finds the active member and opens App Lock setup`
    - `app killed while waiting: the next start resumes polling`
    - `the session is saved before Approved is shown`
- [x] **Steps 2–4:** fail → implement → analyze + tests clean.
- [ ] **Owner check:**
  1. On the PC: Settings → Cloud → Pair a phone.
  2. On the phone: Welcome shows **Enter Pairing Code** as the main button and no Sign In. Tap it; the phone name shows your phone model.
  3. Tap **Scan QR**, allow the camera, scan the PC's QR → the code fills in → Verify → 09 Pending.
  4. The PC shows the phone's name with Allow/Deny; wait 2 minutes, then press **Allow**. The phone shows Approved, your showroom name and the time. Continue → App Lock setup.
  5. Repeat by typing the code, and press **Deny** → "Declined on Windows PC".
  6. Repeat and close the PC's pairing screen without deciding → the closed message.
  6a. Repeat; after Verify, swipe the phone app away (close it). Press **Allow** on the PC. Open the phone app → it goes straight to App Lock setup.
  7. A wrong code → the error text. A code older than 10 minutes → the expired text.
  8. On the PC, Settings → Cloud lists the phone under Phones.
- [x] Committed in `f7c1cbd`.

### Task 3: 01 Splash + 10 App Lock + 08 Choose Showroom (PIN, session, revoke, wipe)

**Files:** Create `mobile/lib/data/pin_store.dart`; Modify `mobile/lib/data/local_wipe.dart`, `features/entry/{splash_screen,app_lock_screen,app_lock_setup_screen,choose_workspace_screen}.dart`, `state/mock_app_controller.dart`; Tests `test/features/entry/lock_real_test.dart`, `test/data/pin_store_test.dart`, `test/data/local_wipe_test.dart`.

**Interfaces:**
- `PinStore.save(String pin)`, `PinStore.verify(String pin) → Future<bool>`, `PinStore.isSet → Future<bool>`, `PinStore.clear()`. The store keeps a PBKDF2-SHA256 hash with a random salt in `flutter_secure_storage`, never the PIN itself. After 5 wrong PINs in a row the keypad waits 30 s.
- `ReleaseSlot.run()` (in `session_store.dart`), M8, always in this order so an app kill at any point is safe:
  1. save `pendingRelease = ws` (prefs; `LocalWipe` does not clear it);
  2. `LocalWipe.all(end: signedOut)`: the data is gone at once, online or not;
  3. `ReleaseSlot.resume()`: `removeSelf(ws)`. It counts as done when the member becomes `revoked`, **or was already `revoked` or missing** (the PC removed it first, or the online copy was deleted). Then `deleteLogin()`. On `requires-recent-login` or any error, it falls back to `signOut()`; an orphan anonymous login is harmless because its member is revoked. Then clear `pendingRelease`.
  4. Offline at step 3: the login is kept only for this. `resume()` runs on the next start (01 Splash, before anything else) and whenever the network comes back while the app is open.

| Screen element | Wired to |
|---|---|
| 01 "Checking showroom access..." | `pendingRelease`? finish it → Welcome. Else a saved session? → `member(ws)` (skipped offline) |
| 01 routes (in this order) | `pendingRelease` → `ReleaseSlot.resume()` → Welcome; `pendingPairing` → Task 2 recovery; no session → Welcome; session + PIN → 10 lock; session without PIN → 10 setup; revoked → wipe → 09 Removed; member missing → wipe → Welcome with "This showroom's online copy was deleted. Your PC still has all its data."; Firebase init failed → "Startup check failed" with Retry |
| 10 setup **Set / Confirm PIN**, "PINs do not match", **Enable App Lock** | `PinStore.save`; title "App Lock" and "Step 1 of 2 / 2 of 2" unchanged |
| 10 setup **Skip** | hidden: owner data needs a PIN |
| 10 setup "Fingerprint unlock" row | hidden (M5) |
| 10 setup "Auto-lock after 1 minute" switch | saved in prefs; `handleAppResumed` locks only after 60 s away |
| 10 lock title line (showroom · branch) | `SessionStore` showroom · "Main branch" |
| 10 lock wrong-PIN text | `PinStore.verify` false → "Incorrect PIN. Try again."; after 5 → "Too many tries. Wait 30 seconds." |
| 10 lock "Forgot PIN? Sign in again" | becomes "Forgot PIN? Pair this phone again" → confirm ("This phone will be removed from your showroom. Pair it again from the PC.") → `ReleaseSlot.run()` → Welcome |
| 08 Choose Showroom | shown only while the saved workspace's first pull has not finished. Card: showroom name, "Main branch · Owner", "Synced · <pcSeenAt>" or "Cached snapshot · <pcSeenAt>", and **Open <showroom>**. The offline/no-cache and revoked states use the saved name |

- [ ] **Step 1: Failing tests.**
  - `pin_store_test`: `stores a salted hash, not the PIN`; `verify true/false`; `clear removes it`.
  - `local_wipe_test`: `removes cache file, cache key, PIN, session, read marks, reminders and the PDF folder`.
  - `lock_real_test`:
    - `no session opens Welcome`
    - `a saved session with PIN opens the lock`
    - `lock shows the saved showroom name`
    - `right PIN opens Home with the cached data`
    - `wrong PIN shows the error and keeps the lock`
    - `5 wrong PINs wait 30 seconds`
    - `resume after 60 s locks, after 10 s does not`
    - `Forgot PIN releases the slot, deletes the login and wipes`
    - `pendingRelease is saved before the wipe`
    - `Forgot PIN offline wipes now and releases at the next online start`
    - `app killed between the wipe and the release: the next start finishes the release`
    - `release finishes when the PC already revoked the phone or the member is missing`
    - `delete login failing falls back to sign out and still clears pendingRelease`
    - `revoked member at start wipes and shows 09 Removed on the PC`
    - `missing member at start wipes and says the online copy was deleted`
    - `revoke while a contract detail and a PDF preview are open: both close, data wiped, 09 shown`
    - `a refresh running during the wipe does not write the cache back`
    - `offline start with cache opens with cached data`
    - `offline first start without cache shows the no-snapshot state`
    - `Skip and fingerprint are hidden`
- [x] **Steps 2–4:** fail → implement → clean.
- [ ] **Owner check:**
  1. Close and reopen the app. The lock shows your showroom name. The right PIN opens it; a wrong PIN shows the error; 5 wrong PINs make it wait.
  2. Leave the app for 2 minutes → it locks. Leave it for 10 seconds → it does not.
  3. Turn on airplane mode and reopen → it opens with data.
  4. Open a contract on the phone. On the PC, **Revoke** the phone, then pull down on the phone → the contract closes and "Removed on the PC" shows at once. Pair again → it works.
  5. Forgot PIN → confirm → Welcome. On the PC the phone shows as removed and a new pairing is allowed even on a 1-phone plan.
  6. Airplane mode → Forgot PIN → Welcome at once. Turn airplane mode off and open the app → on the PC the phone now shows as removed.
- [x] Committed in `1e22a85`.

### Task 4: 11 Owner Home + sync chip

**Files:**
- Mobile: `features/home/owner_home_screen.dart`, `core/widgets/{sp_sync_subtitle,sp_state_view,sp_bottom_nav_shell}.dart`, `data/refresh_scheduler.dart`, `state/mock_app_controller.dart`; every tab screen's `isBlocked` (§B rows 5–6: show the cache).
- Tests: `mobile/test/features/home/home_live_test.dart`, `mobile/test/data/refresh_scheduler_test.dart`, `mobile/test/features/blocked_states_test.dart`.

| Screen element | Wired to |
|---|---|
| App bar title | `showroomName` |
| Subtitle chip (icon, colour, "Synced / Offline / Needs attention", time) | §B |
| Bell + unread count badge | `unreadAlertCount` (real alerts come in Task 10; until then the count is 0) |
| Bottom nav Alerts badge | the same count |
| **Today's Sales** amount + "n bikes · <today>" | §C Today's Sales (all sales, Windows rule); count of today's sales; `AppClock` |
| **Available Cash** | sum of the pools' available (same as the PC Investment "Available Balance") |
| **Due EMIs** amount + count | `dueTodayAndOverduePaisa`, `dueTodayAndOverdueCount` |
| Showroom shortcut counts for **Stock** / **Installments** | `availableBikes.length`, `activeContracts.length` |
| **Recent Activity** (last 10) | sales and payments by date, newest first: "Cash Sale · <bike>", "Installment sale · Invoice #<n> · Posted", "EMI received · <customer>" |
| Banners: no snapshot (**Retry**), could not load (**Retry**), "Could not refresh. Showing the last saved copy." (**Retry**), waiting for PC (**Check Again**) | §B rows 3a, 4, 4a, 6 → `refresh()` |
| Pull-to-refresh + "Refreshing <showroom> snapshot..." | `RefreshScheduler.now()` |
| Loading view text | "Loading showroom data..." |

- [ ] **Step 1: Failing tests.**
  - Mobile:
    - `KPIs equal the parity fixture` (one test per KPI row)
    - `recent activity lists sales and payments newest first, max 10`
    - `chip shows Synced and pcSeenAt`, plus one test per §B row 3–10 (with 3a and 4a) for the chip text and colour
    - `pull-to-refresh calls refresh once even when pulled twice`
    - `refresh_scheduler`: resume after 61 s refreshes and after 30 s does not; the 5-minute foreground timer runs; it stops in the background
    - `blocked_states_test`: for every tab (Home, Stock, Installments, Contract Detail, Customers, Customer Profile, Investment, Reports, Alerts), `errorRetry` and `offlineCached` with a cache show the data; `errorRetry`, `offlineNoCache` and `loading` without a cache show the blocked state
    - `waiting for the PC's first complete upload shows the waiting screen with Check Again`
- [x] **Steps 2–4:** fail → implement → clean.
- [ ] **Owner check:**
  1. Phone Home shows your showroom name, a green **Synced** chip and a time within the last 5 minutes.
  2. Today's Sales (including an installment sale's down payment), Available Cash and Due EMIs equal the PC Dashboard.
  3. On the PC, add a capital injection. Pull down on the phone → Available Cash changes.
  4. Put the phone in airplane mode and pull down → amber **Offline** with the same time.
  5. On the PC, Settings → Cloud → Turn off Cloud. Pull down on the phone → "Cloud off on PC". Turn Cloud on again → back to Synced.
- [x] Committed in `24b0bcc`.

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
- When the bike is sold or on installment, also: "Customer papers delivered" / "Customer papers due <date>" / "Customer papers pending".
- A promised date in the past says "overdue since <date>".

- [ ] **Tests first** (`test/features/stock/stock_live_test.dart`):
  - `counts on the pills match the parity fixture`
  - `status and condition filters combine`
  - `search by engine, chassis, maker, variant`
  - `papers summary` (one test per text in the rule)
  - `detail shows purchase and asking price`
  - `deleted bike shows Bike not found`
  - `offline states`
- [x] Implement (data only); analyze + tests clean.
- [ ] **Owner check:**
  1. The Stock pill counts equal the PC Inventory (Available, Installment, Sold).
  2. Search an engine number from the PC.
  3. Open a used bike and a sold bike: the prices and papers text match the PC.
  4. Sell a bike on the PC, pull down → it moves from Available to Sold.
- [x] Committed in `64518d3`.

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
| 28 **Verified Remaining Balance** | §C remaining (parity) |
| 28 Down + upfront tax paid, Next due date | `downPaymentPaisa + taxPaisa`, `nextDueDate` |
| 28 Contract Terms (cash price, markup, total, sales tax, monthly EMI, total paid) | `ContractRecord` |
| 28 Schedule rows Paid / Overdue / Due today / Upcoming | `buildSchedule(now)` |
| 28 Payment History (Down Payment / Installment Payment, date, method, amount) | the contract's payments, newest first |
| 28 Customer / Bike links | open 31 / 20 |

- [ ] **Tests first:**
  - `pill counts`
  - `overdue badge counts days`
  - `remaining and next due date equal the parity fixture for every contract` (covers discounted, completed and waived)
  - `schedule slots from showroom_domain`
  - `payment history newest first`
  - `contract number from the PC`
  - `offline states`
- [ ] **Owner check:**
  1. Pick 3 contracts: one overdue, one with a discount, one completed. For each, the next due date, remaining balance, status and contract number equal the PC Installments screen.
  2. On the PC, record a payment. Pull down → the balance and history change.
- [x] Committed in `a031cfd`.

### Task 7: 30 Customers + 31 Customer Profile

| Screen element | Wired to |
|---|---|
| Header count; search "Name, phone or masked CNIC" | `searchKeys` (§C); results show masked values only |
| Card: initials, name, masked phone, bike count, active EMI amount or "Cash buyer" | dataset links by `customerUid` |
| Sort | newest customer first (`dateRegistered`) |
| Empty "No customers yet" / "No matching customers" + **Clear Search** | |
| 31 header: name, masked CNIC, **Call** | `tel:` with the full phone (M10) |
| 31 Total business value, Active EMI remaining | sales total + the contracts' remaining |
| 31 Contracts & Bikes list ("Cash Purchase · <bike>", contracts with status) | by `customerUid` |
| 31 Documents "CNIC & Sale Agreement · PC only" | unchanged |
| 31 "Customer not found" | deleted since the last pull |

- [ ] **Tests first:**
  - `search by name, phone digits and the CNIC's first 5 digits`
  - `cards show masked values only`
  - `Cash buyer when no contract`
  - `profile totals`
  - `Call opens tel: with the full number`
  - `offline states`
- [ ] **Owner check:** the customer count and one customer's history match the PC Customers screen; the CNIC is masked; Call opens the dialer with the right number.
- [x] Committed in `7b5346b`.

### Task 8: 44 Investment & Capital

| Screen element | Wired to |
|---|---|
| Total Invested Capital, Allocated, Returned, Available | sums of `PoolSummary` |
| Capital Pools: Personal, Partnership, Other, Loan rows (injected, allocated, returned, available) | §C pools (parity) |
| Tax Liability: Net, Tax collected (active), Remitted | `netTaxLiabilityPaisa`, `activeTaxCollectedPaisa`, `totalRemittancesPaisa`; the card is hidden when `taxEnabled` is false **and** there are no receipts (tax switched off later still shows the old liability) |

- [ ] **Tests first:**
  - `each pool equals the parity fixture`
  - `available sum equals Home Available Cash`
  - `tax liability = collections − cancellations − remittances, equal to the parity fixture`
  - `tax card hidden when tax off and empty`
  - `offline states`
- [ ] **Owner check:** each pool and the totals equal the PC Investment screen; the tax figures equal Reports → Tax on the PC.
- [x] Committed in `870e106`.

### Task 9: 13 Reports

| Screen element | Wired to |
|---|---|
| Range pills Today / This Week / This Month / All Time + "Select Report Period" sheet | `ReportsCalculator` with `AppClock` |
| Sales & Profit card: Total sales (n bikes), Gross profit, Expenses, Net profit | the Windows Reports rules (cash sale profit = received − purchase price; completed installment = total paid − purchase price; running ones not counted; net = profit − expenses of the period), moved into `showroom_domain` if needed |
| Chart / Table toggle and period labels | buckets from `AppClock` (the last 4 months for All Time, not the fixed "Sep–Dec 2026") |
| Outstanding EMIs, Stock Valuation, Tax Collected cards | dataset getters |

- [ ] **Tests first:**
  - `month and all-time sales, profit, expenses and net equal the parity fixture`
  - `running installments add no profit`
  - `ranges by AppClock`
  - `month labels follow the clock`
- [ ] **Owner check:** for This Month and All Time, sales, profit, expenses and net profit equal the PC Reports screen.
- [x] Committed in `f117e96`.

### Task 10: 12 Alerts + EMI reminders (local only, M9)

**Files:** Create `mobile/lib/data/alert_builder.dart`, `mobile/lib/data/emi_reminders.dart`; Modify `features/alerts/alerts_screen.dart`, `features/settings/settings_screen.dart`, `state/workspace_session_state.dart`, `android/app/src/main/AndroidManifest.xml` (`POST_NOTIFICATIONS`, boot receiver of `flutter_local_notifications`).

Alerts are built on each refresh (`AlertBuilder.build(dataset, syncStatus, subscription, now)`), with the same thresholds as the Windows `NotificationService`:

| Alert | When | Text | Tap |
|---|---|---|---|
| Overdue EMI | next due date before today | "<customer> · EMI overdue <n> days · Rs x" | 28 |
| Due today | next due date today | "<customer> · EMI due today · Rs x" | 28 |
| Due soon | in 1–3 days | "<customer> · EMI due in <n> days" | 28 |
| PC not seen | §B row 9 | "Your PC has not sent data since <time>" | Home |
| Cloud off | §B row 8 | "Cloud is off on your PC" | Home |
| Plan | trialEnding, grace, unpaid, expired, paymentPending, proof rejected | the shared status text (Task 11) | Settings |

- Alert ids are stable (`emi_<contractUid>_<dueDate>`, `sync_stale_<date>`), so read marks survive refreshes. Read marks are saved per workspace in prefs.
- Groups are "Today · <today>" and "Earlier"; **Mark all read** and Mark read / unread work as now; "All caught up" shows when the list is empty.

**Reminders.** While **Due EMI Alerts** is on, the phone schedules one notification at 9:00 local time for each of the next 14 days. Each one says "<n> EMIs due today · Rs x" for that day, computed from the cache (contracts whose next due date is that day, plus overdue ones on the first day). A day with nothing due gets no notification.
- After every complete refresh: cancel all and schedule again, so a payment recorded on the PC removes its reminder after the next refresh.
- Wipe (sign-out, Forgot PIN, removal, revoke, deletion) cancels all.
- Turning the switch off cancels all.
- Turning it on asks for notification permission (Android 13+). If refused: the switch goes back off and shows "Notifications are off for Showroom Pulse in Android settings."
- A device restart keeps them (boot receiver).

- [ ] **Tests first:**
  - one test per alert row
  - `ids are stable across refreshes`
  - `read marks persist per workspace`
  - `group header uses today`
  - `mark all read clears the badge`
  - `reminders: 14 days scheduled from the cache, none for an empty day`
  - `a refresh after a payment reschedules without that EMI`
  - `wipe and switch off cancel all`
  - `permission refused turns the switch back off`
- [ ] **Owner check:**
  1. A contract due today shows in Alerts and opens 28; the bell badge count is right.
  2. Next morning at 9 the phone shows the reminder.
  3. Record that payment on the PC, open the phone → the next reminders no longer count it.
  4. Switch off → no reminder the next morning.
- [x] Committed in `c86c4d8`.

### Task 11: 15 Settings + 16 Account & Privacy + More

**Files:**
- Move only the **status calculation** into `packages/showroom_domain` (`CloudPlanState.on(day, fields)` → kind, days left, until date, banner severity), with plain fields as input (`planId`, `planName`, `period`, `trialEnds`, `paidUntil`, `status`, `proofState`), no `intl` and no `payment_proof.dart`. The texts stay in each app, built from the shared result, with a shared table test of expected texts. Windows `CloudSubscription.statusOn` calls the domain rule; its tests stay green.
- Modify mobile `features/settings/*`, `features/more/more_screen.dart` (data only), `data/models/subscription_info.dart`.

| Screen element | Wired to |
|---|---|
| Owner name, "Owner" badge, showroom · branch | `settings` record + M7 (badge text unchanged) |
| CLOUD PLAN title "Max · 6 Months" | plan + period |
| Days-left pill and card colour | the shared rule. Pill: "n days left", "In review" for paymentPending **or `proofState == waiting`**, else "0 days left". Colour: red for expired/unpaid/deleted, cyan for active/trial, white for the others |
| Payment line (new, under Valid until) | `proofState`: `waiting` → "Payment being checked"; `rejected` → "Payment not accepted. Check Settings → Cloud on your PC."; `none` → hidden |
| Valid until | the shared until date |
| Phones | M3 "Phones on your plan: n" |
| "Renew on your Windows PC: Settings → Cloud" | unchanged |
| App Lock row (title "App Lock") subtitle | "PIN required on launch" / "No PIN configured" from `PinStore` |
| Due EMI Alerts switch | Task 10 |
| **Sign Out** → confirm ("This phone will be removed from your showroom. Pair it again from the PC.") | `ReleaseSlot.run()` (M8) → Welcome |
| 16 Cached documents size + **Clear cached documents** | size of the generated-PDF folder; clear deletes it (the records cache stays) |
| 16 **Remove this phone** (new, above deletion) | PIN confirm → `ReleaseSlot.run()` → Welcome |
| 16 **Request account deletion** | opens `kDeletionPageUrl`; the text above it: "Deletes your showroom's online copy. Your Windows PC keeps all its data. Done within 30 days." |
| 16 old in-app "Submitting request..." / "Retry Request" states | removed (the request is made on the web page) |
| 16 policy link | `kPrivacyPageUrl` |
| More | unchanged ("Owner" / "Demo" badge stays as it is) |

- [ ] **Tests first:**
  - domain: `plan state for each of the 8 kinds on fixed days`; `proofState waiting gives In review`.
  - Windows: the existing `cloud_subscription_test` stays green through the domain rule.
  - mobile:
    - `plan card title, pill, colour and payment line for each kind and proof state`
    - `Phones on your plan`
    - `no prices, TID or Pay words` (the existing store-safe test stays green)
    - `Sign out releases the slot and returns to Welcome`
    - `Remove this phone asks for the PIN`
    - `cached size and clear`
    - `deletion and privacy open their pages`
    - `labels unchanged: App Lock, Owner, Demo, Account & Privacy`
- [ ] **Owner check:**
  1. Settings shows the same plan name, period, until date and days left as PC Settings → Cloud.
  2. On the PC, send a payment proof (Pay) → refresh the phone → "Payment being checked" / "In review". Reject it in the License Manager → refresh the PC, then the phone → "Payment not accepted".
  3. Sign out → Welcome; on the PC the phone shows as removed; pairing again works.
  4. Account & Privacy → **Remove this phone** → PIN → Welcome; on the PC the phone shows as removed. Pair again.
  5. **Request account deletion** opens the web page; the privacy link opens its page.
- [x] Committed in `c86c4d8`.

### Task 11b: License Manager — Delete on owner's request (M11)

**Files:**
- Modify `tools/license_admin/lib/subscription_repository.dart`:
  - `deleteOnRequest(String id, {required String requestRef, required String confirmedShowroomName})`;
  - `resumeRequestedDeletes()`, called by `cleanup()`.
- Modify `tools/license_manager/lib/src/` (Online tab: a **Delete on owner's request** button per showroom, with a dialog, and a "Deletion in progress — Resume" row for one that was cut off).
- Windows `lib/app/features/cloud/...` (the account step's text after `loginGone`).
- Tests in all three.

**Rules of the action:**
- Allowed for **any** state (trial, paid, grace, expired), unlike `deleteNow`.
- The dialog asks for the request reference (the email thread / form id) and the showroom name typed exactly. A payment proof waiting is shown as a warning, not a block.

**Progress is saved first, so any cut can be resumed.** Step 1 writes, in one version-checked commit with `deleting: true`, the field `deleteRequest: {ref, startedAt, done: []}` on the subscription. Each later step is idempotent (deleting what is already gone is fine) and adds its name to `done` when it finishes. The nightly cleanup (`cleanup()` → `resumeRequestedDeletes()`) and the Resume button finish any `deleteRequest` that is not complete, from the first step not in `done`. Today's cleanup only knows the workspace delete and the claims; it does not know these extra steps, which is why they get their own resume.

| # | Step (`done` name) | Notes |
|---|---|---|
| 1 | `start`: subscription `deleting: true` + `deleteRequest` | one commit; refused if it is already `deleted` |
| 2 | `closeRequest`: `trial_requests/<uid>` → `status: closed`, `workspace`, `deletedOn`, `deletedOnRequest: true` | **closed, not deleted yet**: while the owner's login still exists, the Windows app reads it on a 403 and shows "online copy deleted" (`subscriptionReaderWith` / `ownRequest`), as it does today |
| 3 | `workspace`: `_deleteWorkspace` (records, commands, members, the doc) | phones see member missing → wipe (§B row 2) |
| 4 | `pairings`: every `pairings/<code>` with this `ws` | |
| 5 | `proofs`: `payment_proofs/<ws>` and its receipt picture | |
| 6 | `claims`: `_takeClaims` | |
| 7 | `login`: delete the owner's Firebase Auth user | from now on the PC gets `loginGone` |
| 8 | `requestDoc`: delete `trial_requests/<uid>` (it holds the owner's email and phone) | after the login, so step 2's signal lasted as long as it was readable |
| 9 | `finish`: subscription `deleted`, `deletedOn`, `deletedOnRequest: ref`, `deleting: false`, `deleteRequest.done` complete + a `billing_log` line in the same commit | |

**What the Windows PC shows:**
- While its login still works (between steps 2 and 7): "online copy deleted", exactly as today.
- After step 7: today's `loginGone` path takes the PC back to the account step. That step gets a short text for this case: "Your online account was deleted. All data on this PC is safe. You can Go Online again with a new account." PC data is never touched.

Kept on purpose: `billing_log` payment lines (money records) and `trials/pc_…` / `trials/email_…` (one free trial per PC/email). The deletion page says so.

- [ ] **Tests first:**
  - license_admin:
    - `deletes a paid showroom's workspace, members, pairings, proofs, claims, login and request doc`
    - `keeps billing_log payments and trial markers`
    - `refuses a wrong showroom name`
    - `progress is saved in the first commit`
    - `cut after each step (1–8): resumeRequestedDeletes finishes it` (one test per step)
    - `cleanup() resumes requested deletes`
    - `trial_requests is closed before the workspace is deleted and removed after the login`
    - `writes the billing_log line with the request ref`
  - License Manager: `the button opens the dialog and needs the exact name`; `a cut-off delete shows Resume`.
  - Windows: `after loginGone following a requested delete, the account step shows the deleted-account text`.
- [ ] **Owner check:** on a test showroom (a `sim-…@example.com` owner on a paid plan, with a paired test phone):
  1. Delete on owner's request → the online copy, its phones and its login are gone. The phone wipes itself and shows the deleted message. The PC shows the deleted-account text, and its data is all there.
  2. Do it again on a second test showroom, and close the License Manager after the first steps (the agent adds a debug stop after step 3). Reopen → Resume → it finishes.
- [x] Committed in `96431d0`.

### Task 12: PDFs with the Windows document code (one document per step, each owner-checked)

**Files:**
- Create `packages/showroom_pdf` (deps: `pdf`, `intl`). Inputs are plain classes and the output is `Future<Uint8List>`. Logo bytes and font bytes are passed in, so each app loads them its own way.
- Windows services (`StatementService`, `ReportPdfService`) keep their public methods and their file saving, but build through the package.
- Mobile `features/pdf/pdf_preview_screen.dart` shows the bytes with `printing`'s `PdfPreview` (pinch zoom, page count from the PDF).

Each sub-task moves the builder code from the Windows service **as is** (no redesign); Windows calls it, and mobile maps its dataset to the same input class.

| Preview element | Wired to |
|---|---|
| Pages | the real PDF pages; "Page x of y" from the document |
| **Save PDF** | **only** Android's "Save to" screen (Storage Access Framework) through `file_picker` `saveFile(fileName:, bytes:)`: the owner picks the folder (Downloads, Drive …). No storage permission is needed. Saved → "Saved: <file name>" with **Open** (opens the saved file through `url_launcher`); cancel → "Save cancelled. No file was written."; failure → "Could not save the PDF." with **Retry** |
| **Share** | separate: the file is written to the app's cache folder and handed to `share_plus` (WhatsApp, email … chosen by Android); nothing is saved for the owner |
| File name | the same pattern as Windows `PdfOutput` (`ShowroomPulse_<doc>_<name>_<date>.pdf`) |
| "As of" line | `pcSeenAt` |
| Logo | the showroom logo is a PC file (not synced in R1), so the app logo is used — the same fallback Windows uses when there is no logo |
| Demo | keeps the simulated Save/Share sheet |

- [x] **12a Contract statement (28)** ← `StatementService.generateSingleStatement`. Tests: `package builds a statement with the contract's rows and totals` (bytes start with `%PDF`, page count ≥ 1, text contains the contract number and remaining balance); Windows `pdf_services_test.dart` still passes.
- [x] **12b Customer statement (31)** ← `ReportPdfService.generateCustomerStatement`.
- [x] **12c Investment report (44)** ← `ReportPdfService.generateInvestmentReport`.
- [x] **12d Reports (13), one PDF per report section**, all four required:
  - Sales & Profit ← `generateProfitReport` (and `generateRevenueStatement` for its table);
  - Outstanding Installments — new, built with `pdf_kit`, rows = active contracts with remaining and next due date (same figures as 27);
  - Stock Valuation — new, rows = available bikes with purchase cost and asking price, totals;
  - Sales Tax — new, collected / cancelled / remitted / liability for the range, like Reports → Tax on the PC.
- [x] **12e Stock list (19)** — Windows has no stock PDF: built in the package with `pdf_kit` to match the others; it follows the Stock filters on screen.
- [x] Tests for each: the package test (`%PDF`, pages, key figures in the text); a mobile widget test `Save uses saveFile with the right name`, `Share writes to cache and calls share`, `cancel and failure messages`.
- [ ] **Owner check (each):**
  1. Make the same document on the PC and the phone for the same contract / customer / period: same layout, same figures. (12d: each of the 4 sections; 12e: with a filter.)
  2. The PC PDF still looks exactly as before.
  3. Save on the phone into Downloads → tap **Open** → the PDF opens; open the Files app → the file is there and opens.
  4. Share → WhatsApp opens with the file.
- [x] Shared document builders and phone PDF actions committed together in `c86c4d8`.

### Task 13: R1 gate — end to end and Play Store readiness

The [R1 manual and release checklist](../testing/mobile-r1-release-checklist.md) tracks the device and production checks. Owner verification is grouped into one run after implementation. Firestore emulator results cover rules and sync regression tests. Live workspace parity and the signed Android run still need separate confirmation.

- [ ] Rules with a phone token (`tools/sync_spike`, live, test workspace):
  - `a paired phone reads records, subscription and workspace`
  - `it cannot write records, commands or the workspace (pcSeenAt, publishedSeq, proofState included)`
  - `a revoked phone reads nothing`
  - `a phone can revoke only its own member doc, only from active, only with revokedBy phone`
  - `a phone cannot set its member back to active`
  - `another workspace is closed`
- [ ] Totals: a script compares stock count, outstanding EMIs, cash per pool and tax due between the PC (`CloudTotals`) and the phone mapper on the same live records — exact match.
- [x] Sample sweep: verify production startup stays empty until pairing and that Demo still works offline.
- [ ] Wording sweep: "Choose Showroom", "App Lock", "Owner", "Demo" unchanged (the Task 11 test).
- [x] Privacy sweep: decrypt a real cache in a test and assert none of the dropped fields (§E) is present.
- [ ] Links: `kPrivacyPageUrl` and `kDeletionPageUrl` point to the live public pages (the build fails while they are placeholders).
- [ ] Release build, signed with the owner's upload key (kept outside the repo):
  - `flutter build appbundle --release` → the `.aab` for Play;
  - `flutter build apk --release` from the same code, for the real-device check.
- [ ] **Target API:** `targetSdk` in `build.gradle.kts` equals the level Google Play requires for new apps on the release day (read it from Play's "Target API level requirements" page that day; it moves up every year), and the app is tested on a phone or emulator at that Android version.
- [ ] **16 KB page size:** every native library in the bundle is 16 KB aligned (Play requires it for apps that target Android 15+). The camera scanner (`mobile_scanner` / ML Kit), `flutter_secure_storage` and Flutter's own engine are the native parts. Check with Android Studio's APK Analyzer (or `zipalign -c -P 16 -v 4` on the APK). Run the release APK on a 16 KB emulator image: pairing with the QR camera, the encrypted cache and PDF preview all work.
- [ ] **On the release build** (not debug), on a real phone: fresh install → pair with the live PC → PIN → every screen → Save and Share a PDF → reminders → airplane mode → Turn off Cloud on the PC → Remove this phone. First start with no network shows Welcome; Demo works with no network.
- [ ] Play Console material listed for the owner: Data safety answers from §E (data collected: customer names and phone numbers shown to the owner, not shared, encrypted on the device, deletable through the deletion page), the deletion URL, the privacy URL. **Closed testing only if the account needs it:** Google asks for 12 testers × 14 days before production only from *personal* developer accounts created after 13 Nov 2023. The owner checks their account type in Play Console; an organisation account or an older personal account goes straight to production review.
- [ ] **Owner check:** the whole flow above on the release build, checking each chip, count and date against the PC.
- [ ] Update [mobile-r1-ui-tasks.md](mobile-r1-ui-tasks.md) and the main plan's R1.7 status; **Commit** `docs(mobile): R1 wiring done`.

---

## Order and gates

`0 → 1 → 1b → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9 → 10 → 11 → 11b → 12a…e → 13`. Each task ends with its **Owner check**; the next task starts only after the owner's OK and the commit. Tasks 5–9 only change where data comes from; if a figure differs from the PC, stop and fix the shared rule before going on. All decisions (M1–M12) are made; nothing blocks Task 0.
