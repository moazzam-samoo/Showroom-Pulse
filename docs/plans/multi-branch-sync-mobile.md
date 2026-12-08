# Showroom Pulse Cloud: Multi-Branch, Sync and Mobile App: Implementation Plan

| | |
|---|---|
| Version | 3.0 (2026-12-04). Replaces plan v2 (Roman Urdu draft) |
| Status | Windows Cloud manual test was recorded on 2026-12-07. Android owner features and the Admin deletion flow are implemented. Live phone verification, policy pages and the signed release remain in the [R1 checklist](../testing/mobile-r1-release-checklist.md). Owner decisions in §16 are due before the phase that needs them. |
| User journey | [multi-branch-user-journey.md](multi-branch-user-journey.md) (Roman Urdu, owner's point of view) |
| Screen design | [mobile-figma-ui-ux-prompt.md](../design/mobile-figma-ui-ux-prompt.md) (mobile 01–46, Windows W1–W6), [DESIGN_SYSTEM.md](../design/DESIGN_SYSTEM.md) |
| Related | [sales-tax.md](sales-tax.md), [TESTING_GUIDE.md](../testing/TESTING_GUIDE.md), [AGENTS.md](../../AGENTS.md) |

---

## 1. Summary

Showroom Pulse is a single-branch, offline Windows app today. This plan turns it into two editions that share one codebase:

- **Desktop Lifetime:** the current offline Windows app, licensed per PC, with optional paid custom features.
- **Showroom Pulse Cloud:** a subscription workspace with several branches, staff accounts, Windows and Android (later iOS) apps, offline-capable sync, stock and cash transfers between branches, and an owner dashboard across branches.

Work is delivered in seven steps. **Phase A** starts now, while the screens are being designed. Releases **R0–R5** follow, each shippable on its own:

```mermaid
flowchart LR
    A[Phase A<br/>now: test pass, spikes,<br/>decisions, accounts] --> R0[R0 Foundation<br/>offline release]
    R0 --> R1[R1 Cloud single branch<br/>+ owner phone read-only]
    R1 --> R2[R2 Multi-branch<br/>on Windows]
    R2 --> R3[R3 Mobile operations<br/>Android]
    R3 --> R4[R4 Billing and<br/>production]
    R4 --> R5[R5 iOS and Urdu]
    D[Design track<br/>Figma 01–46, W1–W6,<br/>desktop multi-branch] -.-> R1
    D -.-> R2
    D -.-> R3
```

Three architecture choices shape everything else:

1. **Commands sync, not rows.** A device sends domain commands such as `CreateSale`, `RecordPayment` and `DispatchTransfer`. The server re-runs them with the **same Dart domain code** and returns the resulting state.
2. **A shared pure-Dart domain package** holds money, tax, schedule and allocation rules. The Windows app, the mobile app, the backend and the tests all use it.
3. **Per-bike sale authority.** Each branch's primary PC holds the sale lock of its stock, so it can sell offline. Payments are append-only and can be recorded offline on any permitted device.

## 2. Goals and non-goals

**Goals**
- G1. An owner can run several branches with separate stock, cash, installments and tax, and see them combined.
- G2. Each branch keeps selling and collecting when its internet is down.
- G3. Every financial record syncs exactly once, and no sync or retry can corrupt the books.
- G4. Owners and staff use Android phones for the daily jobs: look up a bike, see what is due, record a sale or collection, and know whether it has posted.
- G5. The Lifetime edition keeps working unchanged and without internet. Upgrading to Cloud is a guided migration with a reconciliation report.
- G6. Store-compliant publishing on Google Play, then on the App Store.

**Non-goals (this plan)**
- Customer-facing app or customer self-service payments.
- Real-time FBR POS integration. It is a later decision that depends on the accountant's answers in [sales-tax.md](sales-tax.md).
- Web dashboard. The owner uses Windows or the phone. A web view can come after R4.
- Multi-currency and branches outside Pakistan.
- LAN-only mode, where phones talk to the PC over Wi-Fi with no cloud. It is noted as a future option for the Lifetime edition (§4.4).

## 3. Starting point (December 2026)

| Area | Today | Impact on this plan |
|---|---|---|
| Platform | Flutter, Windows only. `window_manager`, `tray_manager`, `local_notifier`, `windows_single_instance`; device id from PowerShell `Win32_ComputerSystemProduct` | Windows-only code must sit behind platform adapters (R0) |
| Local DB | Isar `3.1.0+1`, int auto-increment ids. Ids can be reused after the highest row is deleted | Every record needs a stable UUID (R0). Isar 3.1 fails Google Play's 16 KB page-size rule; the `isar_community` fork passes and opens old files (spike S1, [report](spike-s1-android-16kb.md)) |
| Money | `double` in `Sale`, `Payment`, `Bike`, `Investment`, `Expense`, `PurchaseBatch`, `InstallmentContract`. Tax already uses integer paisa | Convert to integer paisa (R0) |
| Deletes | `reverseSaleInTxn`, expense delete, batch delete remove rows | Acceptable with command sync (§6.3), but every delete needs an audit snapshot (R0) |
| UI and logic | Logic mostly in services (`SaleService`, `SalesTaxService`, `InvestmentService`, `InstallmentSchedule`). Still 21 `Get.dialog`/`AlertDialog` calls inside controllers | Move dialogs to views so controllers serve both desktop and mobile UIs (R0) |
| Auth | Local `User` table, default `admin/admin123`, PBKDF2 hashes, lockout in prefs | Cloud editions use Firebase Auth plus a per-device staff PIN (R1–R2) |
| Licensing | Firestore `allowed_devices/{motherboard-uuid}.active`, cached token | Replace with a signed license file holding edition, features and expiry (R0), plus server entitlements for Cloud (R1) |
| Tests | ~357 tests with real Isar (`TestEnv`), simulation tests for tax, `Future.wait` concurrency tests | Extend with multi-device sync simulation, a fake server and backend tests (§11) |
| Open bugs | Manual test pass of 2026-12-03 in progress: M1–M3 open (debug assertions), M4 fixed | Finish in Phase A |

## 4. Product decisions

### 4.1 Editions

| | Desktop Lifetime | Showroom Pulse Cloud |
|---|---|---|
| Payment | One-time, per PC, includes 1 year of updates and support. Optional yearly support contract (AMC) after that | Monthly, 6 months or yearly. Same features in every period |
| Devices | One Windows PC | Windows PCs and phones, unlimited staff accounts |
| Branches | One | Priced per active branch |
| Internet | Only for activation and optional update checks | Needed for sync. Every primary PC keeps working offline |
| Custom features | Yes, as licensed modules (§4.4) | Only features that are cloud-ready |

### 4.2 Buying and activation
- **Lifetime:** the company activates a PC and issues a signed license file. No store involvement.
- **Cloud:** the owner buys **inside the Windows app** (Go Online wizard, W2): account, plan, payment by JazzCash, EasyPaisa or bank transfer with the transaction ID and an optional receipt picture (kept in Firestore, §4.6), then company verification. A payment gateway (card or wallet API) comes in R4.
- **Mobile apps never sell.** They show no prices, plan comparisons, upgrade buttons or purchase links. Renewal copy says "Renew from your showroom's Windows app." This keeps the apps outside store billing rules for purchases. The rules change over time, so they are re-checked before every store submission (§14).

### 4.3 Subscription lifecycle
| State | Behaviour |
|---|---|
| Trial (default 15 days, §4.6) | Everything works: online sync and the mobile app |
| Trial ended, not paid (5 days, §4.6) | Sync stops, phones show the last data read-only, the PC keeps working offline. After 5 days without payment the cloud copy is deleted automatically; the PC data is never touched |
| Active | Everything works |
| Grace (14 days after expiry) | Everything works, with a banner on all devices |
| Expired | Primary PCs keep posting **locally** for their own branch, so the showroom never stops. Sync, phone posting, transfers and the combined dashboard stop. Phones are read-only on cached data. Export always works |
| Renewed | Pending commands sync in order and conflicts go to Needs Attention |
| Cloud turned off by owner | Each PC keeps its branch data and continues as a local workspace. The cloud copy is kept 90 days, then deleted |

### 4.4 Custom features (Lifetime edition)
- One codebase and one installer. A custom feature is a **module** enabled by a license entitlement such as `feature.customReportX`. There are no per-customer forks.
- A module **reads** core data freely but **writes** only its own collections, or core data through the public services (`SaleService`, `ExpenseService`, `InvestmentService`). It never writes sales, payments, investments or stock directly.
- Each module declares `cloudReady: true|false`. When a customer upgrades to Cloud, a module that is not cloud-ready stays local-only on that branch's primary PC: its collections are excluded from sync and its screens are hidden on phones. The upgrade wizard lists such modules, and the contract states this upfront.
- Pricing is a development fee plus inclusion in the AMC. A module that several customers want becomes a standard feature.
- Future option: **LAN mode**, where a Lifetime customer's phones connect to the PC on the local Wi-Fi. It is not planned before R4.

### 4.5 Roles and permissions

| Capability | Owner | Branch manager | Salesman / cashier | Recovery agent | Accountant |
|---|---|---|---|---|---|
| All-branches dashboard and reports | ✅ | — | — | — | ✅ read |
| Own-branch dashboard | ✅ | ✅ | Today only | Own list | ✅ read |
| See bike cost and profit | ✅ | ✅ | — | — | ✅ |
| Create sale | ✅ | ✅ | ✅ | — | — |
| Collect EMI | ✅ | ✅ | ✅ | Assigned contracts | — |
| Discount above limit, waiver, admin complete | ✅ | Up to limit | Request | — | — |
| Cancel sale (with tax cancellation) | ✅ | Request | — | — | — |
| Purchases and suppliers | ✅ | ✅ | — | — | — |
| Dispatch and receive transfers | ✅ | ✅ | Receive (typed engine/chassis) | — | — |
| Capital in/out, cash transfers, settle dues | ✅ | — | — | — | — |
| Expenses | ✅ | ✅ | Request | — | — |
| Staff, devices, branches, subscription | ✅ | — | — | — | — |
| CNIC and witness documents | ✅ | Own branch | Own sales | Assigned customers | — |

Permissions are enforced **on the server for every command and query**. The UI only hides what a role can never use.

### 4.6 Plans, prices and trial (owner decision, 2026-12-05)

**Plans and prices live in Firebase, and the owner edits them in the admin panel.** No price is written in the app code. The admin panel is the **License Manager** (`tools/license_manager`, the developer's own Windows app; it writes with the service account). A web admin console can replace it later.

| Firestore | Fields | Who writes | Who reads |
|---|---|---|---|
| `billing/config` | `trialDays` (default **15**, the owner can set 30), `deleteAfterDays` (default **5**), `currency` (`PKR`) | License Manager only | Windows app (signed in) |
| `plans/{planId}` | `name` (e.g. "Monthly"), `days` (30, 180, 365, or any number), `pricePkr`, `phones` (owner phones included), `active` (hidden when false), `order` (position in the list), `updatedAt` | License Manager only | Windows app (signed in) |
| `subscriptions/{wid}` | `showroom`, `email`, `pcId`, `lifetime`, `trialStartedOn`, `trialEndsAt`, `deleteAt` (both fixed when the trial starts), `paidUntil`, `planId` + `planName` + `pricePaidPkr` (a copy taken at payment, so a later price change never alters a paid period), `paymentPending`, `deletedAt`, `deletedDocs`. Kept apart from `workspaces/{wid}` (written by the sync), so the two never overwrite each other | License Manager only | Windows app and phone of that workspace |
| `trials/pc_{PC id}` and `trials/email_{email}` | `usedOn`, `workspace`. Kept after a delete | License Manager / wizard at trial start | Wizard (refuses a second trial on the same PC or email) |

The security rules give clients no write to any of these. The service account used by the License Manager bypasses the rules.

**Admin panel (License Manager), new "Plans" tab:**
- List of plans with name, duration in days, price, phones, active.
- **Add plan**, **Edit** (name, days, price, phones), **Hide/Show** (a hidden plan is not offered; nothing is deleted, old payments keep their copy).
- Trial settings: trial days (15 by default) and grace days before delete (5 by default).
- A "Workspaces" list: showroom, status, trial end / paid until, days left, **Mark paid** (chooses the plan, sets `paidUntil`, clears `deleteAt`), and **Delete now**.

**Windows app (Go Online wizard, step "Plan"):** reads `plans` where `active == true`, sorted by `order`. Offline, it says "Connect to the internet to see plans". The first step is always the free trial; a plan is chosen when paying.

**Trial flow:**

| Day | What happens |
|---|---|
| 0 | Owner goes online. `status = trial`, `trialEndsAt = today + trialDays`. Data uploads; the phone app works |
| Last 3 days of trial | Banner on PC and phone: "Trial ends in N days". The phone says "Renew from your showroom's Windows app" (no prices on the phone, §4.2) |
| trialDays (15) | `status = unpaid`, `deleteAt = trialEndsAt + deleteAfterDays`. Sync stops. Phone shows the last data read-only. **The PC keeps working offline with all its data** |
| 15 to 20 | PC banner: "Pay within N days, or the online copy is deleted. Your data on this PC stays safe" |
| Payment receipt sent | `paymentPending = true`: the workspace is **never deleted while a payment waits** for verification |
| Paid (Mark paid) | `status = active`, `paidUntil` set. The PC publishes what changed meanwhile |
| 20 (deleteAt) without payment | Automatic delete of the workspace: `records`, `commands`, the workspace doc, the phone logins. The owner's email login is kept (claims removed), so they can buy later |
| Pays after the delete | A new workspace: Settings → Cloud shows "Go Online again", the wizard asks for a paid plan (no second free trial), the License Manager approves it. The publisher uploads everything again from the PC ("a new workspace gets everything", already tested). Mark paid on the deleted entry is refused |

**How the automatic delete runs.** Without a server or a paid Firebase plan, in two places:
- **Every night on GitHub** (`.github/workflows/cloud-cleanup.yml`, 02:00 Pakistan time): `dart run bin/license_admin.dart cleanup` with the service account from the repository secret `FIREBASE_ADMIN_JSON`. Runs even when the developer's PC is off. A failed run sends GitHub's failure email. GitHub runs scheduled workflows only from the default branch, so the file must be on `main`; it checks out `feature/multi-branch-sync` until that is merged.
- **In the License Manager:** when it opens, once a day while open, and on Refresh, with a note of what was deleted.
- **By hand:** "Delete now" on an unpaid trial (asks first). Deleted entries are hidden until "Show deleted" is ticked; "Remove" (type the name) takes an entry out for good with its trial record, for test entries and mistakes.
- A Firestore TTL policy is **not** used: it deletes one document at a time by a date field, so every record would need the field, and a payment would have to rewrite thousands of records. A scheduled Cloud Function (Blaze plan) is not needed.

**Safety rules for the delete (tests first):**
- It only deletes workspaces with `status = unpaid`, a `deleteAt` in the past, and no pending payment.
- It never touches `licenses`, `allowed_devices`, `plans`, `billing` or another workspace.
- It counts what it deleted, checks that nothing is left, and logs it in `billing_log`.
- The PC app never deletes its local data because the cloud copy was deleted.

**How a trial starts: option A (owner decision, 2026-12-05).** No server or Cloud Function:
1. The Windows app signs the owner up (Firebase Auth email/password), waits for the email to be verified, and writes `trial_requests/<Auth uid>`: showroom, owner, phone, email, PC id, main branch uid, `status: pending`.
2. The License Manager's Online tab lists **Trial requests (N)**. **Approve** (`TrialRequestRepository.approve`, all or nothing): checks the login exists, the email is verified and matches; starts the trial (`subscriptions/<ws>` with `ownerUid`, `branchId`); finds a Lifetime customer from its offline license on that PC (never from what the app says); sets the login's claims `{ws, branch, role: authority, device}`; marks the request `approved` with the workspace. If the claims cannot be set, the new trial is taken back. **Reject** needs a reason the app shows.
3. The app sees `approved`, refreshes its token (claims) and starts publishing.
4. Deleting the online copy or removing the entry takes the claims away; paying after a delete gives them back. `subscriptions/<ws>.syncUntil` (trial end, or the day after the last paid day) lets the rules stop sync without touching claims.
Later (option B): a Cloud Function approves at once (Blaze plan).

**One trial only:** one trial per PC (`pcId`, the same id as the license) and per email.

**Go Online on Windows: screens and owner decisions (2026-12-05).** R1 has five screens plus three small pieces; W5 (branches) and W6 (operator PIN) come in R2.

| # | Screen | What it does |
|---|---|---|
| 1 | Upgrade to Cloud card (Settings, W1) | Benefits, plans and prices from the cloud (Lifetime sees the discounted price too), "the offline app keeps working", **Go Online** |
| 2 | Go Online wizard (W2), 5 steps | 1 **Account**: showroom, owner, phone, email, password, or **Sign in**. 2 **Verify email**: link sent, **Send again**; the app notices the click by itself. 3 **Free trial**: **Request free trial** → "Waiting for approval"; on approval it moves on by itself; on rejection it shows the reason and **Send again**. 4 **Upload & check**: progress, then PC vs cloud totals (stock, outstanding EMIs, cash pools, tax) and **Approve**; a failed upload offers **Retry** and never changes PC data. 5 **Connected**: **Pair a phone** |
| 3 | Pay / Renew (W2b) | Choose a plan, pay by JazzCash, EasyPaisa or bank transfer, type the **transaction ID (required)**, attach a receipt picture from a file (optional), then "Payment is being checked" |
| 4 | Pair a phone (W3) | **QR code and the 6-digit code together**, 10-minute countdown, **New code**; waiting, paired and expired states. Owner phone only in R1. Built with the mobile app |
| 5 | Cloud & Subscription (Settings, W4) | Plan, paid until / trial days left / unpaid, **Pay / Renew**, paired phones with **Revoke**, **Export data**, **Turn off Cloud** |
| — | Banner | "Trial: N days left"; after an unpaid trial "Sync stopped. Pay within N days or the online copy is deleted. Your data on this PC is safe." |
| — | Sync indicator | Synced, Offline, Needs attention |
| — | Release after restore | After a backup or checkpoint restore or a factory reset (`cloud_publish_hold`): "Send this restored data online?" → `Publisher.releaseHold` |

Build order: services first (sign up, verify, trial request, waiting for approval, upload), then screen 2, screen 1 with the sync indicator, screen 5 with the banner, screen 3, the release dialog, and screen 4 with the mobile app.

- **Email verification uses Firebase's link, not an OTP.** Firebase Auth sends verification links for free; an emailed OTP needs our own mail sending (Blaze plan + a mail service), and SMS sign-in does not run on Windows. Every trial is approved by hand anyway (option A).
- **Payment receipts are kept in Firestore, not Firebase Storage** (Storage needs the Blaze plan on new projects). The app shrinks the picture to about 150 KB (JPEG) and writes `payment_proofs/<ws>`: `planId`, `planName`, `amountPkr`, `method`, `tid`, `image` (bytes, optional), `status: sent`, `sentAt`. Writing it marks the payment as waiting, so the workspace is never deleted while it waits. The License Manager shows **View receipt** (picture, plan, amount, TID) on that row; **Mark paid** or **Reject** (with a reason the app shows) closes it. The picture is deleted 30 days after the decision (nightly cleanup); the TID stays in `billing_log`.
- **Pairing shows a QR and the code together** (changes the earlier "no QR" decision). The QR holds only the one-time pairing code, never a password or showroom data, and expires with it. The phone offers **Scan QR** and **Type code**; the camera permission is asked only when the owner taps Scan QR, and typing always works.

**Lifetime customers get a discount** (owner decision, 2026-12-05). `billing/config.lifetimeDiscountPercent` (default 20%, changed in the panel) is taken off every plan price for a PC that holds a Lifetime (offline) license; the wizard shows both prices. Their Lifetime license keeps working offline if Cloud later expires.

**Built 2026-12-05:** `PlanRepository` (`tools/license_admin/lib/plan_repository.dart`: add, edit, hide/show, reorder, trial settings, `billing_log`) and the License Manager **Plans** tab (`plans_panel.dart`). Also built 2026-12-05: `SubscriptionRepository` (`tools/license_admin/lib/subscription_repository.dart`: start trial, states, mark paid with the Lifetime discount, receipt received, delete now, cleanup, `billing_log`) and the License Manager **Online** tab (`online_panel.dart`). Delete is automatic (when the manager opens and once a day while open, with a note of what went) and manual ("Delete now" on an unpaid trial). `license_admin workspace-seed` / `workspace-count` put sample data in a workspace for manual testing. Still to build: the wizard (it starts the trial itself), and removing phone logins on delete (with the mobile app).

**The full rules now live in [firebase/firestore.rules](../../firebase/firestore.rules)** (licenses unchanged, plus everything below and the sync rules with the `syncUntil` check). The owner pastes that whole file in Firebase Console → Firestore → Rules → Publish. Live check: `bash tools/license_admin/tool/go_online_sim.sh open` (see [TESTING_GUIDE.md](../testing/TESTING_GUIDE.md) §8). Earlier draft, kept for reference:

```
match /plans/{id}        { allow read: if request.auth != null; allow write: if false; }
match /billing/config    { allow read: if request.auth != null; allow write: if false; }
match /billing_log/{id}  { allow read, write: if false; }
match /subscriptions/{ws} { allow read: if request.auth.token.ws == ws; allow write: if false; }
match /trial_requests/{uid} {
  allow read: if request.auth.uid == uid;
  allow create: if request.auth.uid == uid && request.auth.token.email_verified == true
    && request.resource.data.status == 'pending' && request.resource.data.email == request.auth.token.email;
  // asking again after a rejection
  allow update: if request.auth.uid == uid && resource.data.status == 'rejected'
    && request.resource.data.status == 'pending' && request.resource.data.email == request.auth.token.email;
}
match /trials/{id}       { allow read, write: if false; }
match /payment_proofs/{ws} {
  allow read: if request.auth.token.ws == ws;
  // a new proof, or a new one after a rejection; never while one waits
  allow create, update: if request.auth.token.ws == ws
    && (resource == null || resource.data.status == 'rejected' || resource.data.status == 'paid')
    && request.resource.data.status == 'sent' && request.resource.data.tid is string
    && request.resource.data.tid.size() > 0 && request.resource.size() < 400000;
}
```

Still open: the first prices (entered in the panel; nothing waits on them).

## 5. Target domain model and business rules

### 5.1 Identity and tenancy
| Entity | Key fields |
|---|---|
| `Workspace` | uid, name, owner, plan, branch allowance, status (active/grace/expired) |
| `Branch` | uid, workspace, name, code (`SDR`), address, province, primary device, archived |
| `Member` | user (Firebase uid), workspace, role, branches[], discount limit, PIN hash (per device), status |
| `Device` | uid, workspace, member, platform, name, primary-for-branch?, approved, revoked, receipt series prefix (`SDR-M3`) |

### 5.2 Changes to every business record
- `uid` (UUID v7, created on the device, unique index), `workspaceId`, `branchId`, `createdBy` (member), `deviceId`, `createdAt`, `updatedAt`, `serverVersion` (int, from the server).
- Money in **integer paisa** (`int`), named `…Paisa`. Display formatting stays `Rs` with lakh grouping.
- The local int `Id` remains an internal index only. Relations and sync use `uid`.

### 5.3 New entities
| Entity | Purpose |
|---|---|
| `Command` (outbox) | uid (= idempotency key), type, schemaVersion, branch, payload JSON, createdAt, status (pending/sent/applied/rejected), error |
| `AuditEntry` | who, device, when, action, record type and uid, before/after snapshot (JSON), reason |
| `StockTransfer` | uid, bike, from branch, to branch, status, dispatch/receive/return times and members, at-cost value |
| `InterBranchDue` | uid, debtor branch, creditor branch, amount, source (transfer, collection for another branch, settlement), settled? |
| `CashTransfer` | uid, from branch, to branch, pools, amount, reason |
| `DayClose` | uid, branch, business date, expected cash, counted cash, difference, reason, member |
| `ApprovalRequest` | uid, type (discount, expense, cancellation, device), branch, requester, amount, reason, status, decider |
| `CustomerFlag` | customer, type (defaulter), branch, reason, set by |
| `SaleLock` | bike, holder device, granted at, released at |

`Investment` gets new types: `transferOut`, `transferIn`, `cashTransferOut`, `cashTransferIn`, `duesSettlement`. `Payment` gets `receivingBranchId` (for collection at another branch) and a device receipt number. `TaxConfig` becomes per branch, and `SaleTaxRecord` carries the branch.

### 5.4 Business rules (new or changed)
1. **Branch isolation:** stock, pools, contracts, expenses and tax belong to one branch. An entry always names one branch. "All branches" is a read-only scope.
2. **Capital pools stay per branch** (decision D3). Company-level pools are the sum. A capital injection names its branch.
3. **Stock transfer:** `requested → dispatched (in transit) → received`. A transfer can be `cancelled` before dispatch, or go through `returnRequested → returned` after dispatch.
   - Receiving moves ownership, writes `transferOut` (source) and `transferIn` (destination) at cost, and creates `InterBranchDue(destination → source, cost)`.
   - **No cash moves**, so company profit changes by zero.
   - A bike is in exactly one location state at any time.
4. **Settlement:** the owner settles dues with a `CashTransfer` or by netting dues against each other.
5. **Collection for another branch:** the payment applies to the contract's branch, the cash lands in the receiving branch's drawer, and an `InterBranchDue(receiving → contract branch, amount)` is created.
6. **Sale authority:** a sale needs the bike's `SaleLock`. The primary PC holds the locks of its branch stock by default. An online phone sale asks the server, which moves the lock from the PC if the PC is online. If the PC is offline, the phone saves a **draft**, and the PC posts valid drafts automatically when it reconnects.
7. **Offline collection:** payments are append-only. Any permitted device can record them offline with its own receipt series. An overpayment (two collectors, one EMI) is accepted, because the money was received. The contract shows "overpaid", and a manager refunds it or applies it to the next EMI. Each agent has an offline cash limit (decision D4).
8. **Day close:** expected cash = opening + cash in − cash out for the business date. Counted minus expected = difference. A difference needs a reason and alerts the owner.
9. **Defaulter flag:** set manually or suggested when a contract is more than N days overdue (setting). Every branch sees a warning before an installment sale to a flagged customer.
10. **Tax per branch:** rules, STRN and receipt series per branch. A receipt number is `branch code - device series - number`, so numbers never collide offline. The existing tax rules of [sales-tax.md](sales-tax.md) stay valid inside each branch.
11. **Engine and chassis numbers** are unique per workspace. A clash between two offline branches goes to Needs Attention.
12. **Customer profile:** one per CNIC per workspace. Non-money fields (phone, address) merge field-wise, last writer wins, with history kept in the audit log.

### 5.5 Invariants (checked by the server after every command and by nightly jobs)
- I1. For each branch and pool: available = injected − withdrawn − funded stock + returns ± transfers ± settlements, and it never goes negative because of a command. Offline-posted expenses can make it negative; that goes to Needs Attention.
- I2. Every bike has exactly one of: available at one branch, in transit, sold, installment.
- I3. For every contract: total paid = Σ payments. Remaining = total − paid − discounts.
- I4. Receipt numbers and command uids are unique.
- I5. Σ of all unsettled inter-branch dues across the company nets to zero against their mirror entries.
- I6. A transfer never changes company-level profit.
- I7. Tax liability per branch = collections − cancellations − remittances.

## 6. Architecture

### 6.1 Code structure
```
packages/showroom_domain/     pure Dart: money (paisa), tax, installment calculator/schedule,
                              pool allocation, command definitions and handlers, invariants
apps/ (later) or lib/          Flutter app: one project, three platforms
  lib/app/data/                local storage (Isar), repositories
  lib/app/sync/                outbox, push/pull client, rebase, lock client, attachment queue
  lib/app/platform/            adapters: window/tray/single-instance/device id (Windows),
                              biometric/push (mobile)
  lib/app/features/<x>/presentation/desktop|mobile/
server/                        Dart backend (shelf) on Cloud Run, using showroom_domain
```

- **Why a Dart backend:** the server must re-run the same validation as the device: tax quotes, installment schedules, pool splits. A Dart server reuses `showroom_domain` instead of keeping a second copy in another language.
- **Adaptive UI:** `AdaptiveScaffold` picks phone (< 600 dp), tablet (600–1100 dp, two panes) or desktop (> 1100 dp). Controllers are shared. Views are per form factor.

### 6.2 Backend stack (decision D1)

> **Decided 2026-12-04: Firestore, no own server for now.** The branch PC is the authority for its branch and applies commands; Firestore is the command queue and the change feed. Design and spike: [spike-s3-sync.md](spike-s3-sync.md). The table below is the original proposal, kept for reference; a Dart worker on Cloud Run stays the fallback.

| Part | Recommendation | Alternative |
|---|---|---|
| Identity | Firebase Auth, **email and password** (phone OTP does not work in the Windows build; tested in spike S3 Q7). Workspace, branch and role are custom claims set by the company's License Manager | — |
| API | Dart `shelf` on Google Cloud Run, HTTPS + JSON, App Check required | Cloud Functions (TypeScript), which needs domain logic twice |
| Database | **PostgreSQL** (Cloud SQL or Supabase): `UNIQUE` engine numbers, ACID transfers, SQL reports | Firestore: cheaper at small scale, but needs document-id tricks and pre-aggregated reports |
| Files | Firebase Cloud Storage, private, short-lived signed URLs | — |
| Push | Firebase Cloud Messaging | — |
| Jobs | Cloud Scheduler: nightly invariants, snapshots, expiry | — |

### 6.3 Sync protocol
**Push (device → server)**
1. A user action runs the command handler locally in **one Isar transaction**. The handler writes the optimistic state change and a `Command` row with status `pending`.
2. The sync worker sends pending commands in order: `POST /v1/commands` with `{uid, type, schemaVersion, branchId, deviceId, payload, clientTime}`.
3. The server checks auth, membership, role, branch, subscription and lock, then runs the handler from `showroom_domain` in a DB transaction and checks the invariants. Results:
   - **applied:** stores the command uid, so a repeat returns the same result (idempotent).
   - **rejected:** with a reason code, for example `bikeNotAvailable`, `insufficientCash` or `lockHeldElsewhere`.

**Pull (server → device)**
4. The server keeps a monotonic `changeSeq` per workspace. `GET /v1/changes?after=<seq>&scope=<branches>` returns the changed records the device may see, page by page.
5. The device applies the changes, then **rebases**: it re-runs its still-pending commands on top of the confirmed state, as Replicache does. A command rejected by the server is rolled back locally by this rebase and appears in **Needs Attention** with the reason and the allowed next actions.

**Conflict classes**
| Class | Example | Resolution |
|---|---|---|
| Stock | Draft sale of a bike sold meanwhile | Rejected, Needs Attention, the user picks another bike or cancels |
| Money append | Two collectors take the same EMI | Both applied, contract flagged overpaid, manager resolves |
| Money limit | Offline expense makes a pool negative | Applied (the money was spent) but flagged for the owner |
| Identity | Same engine number entered at two branches | Second rejected, Needs Attention |
| Profile fields | Phone changed at two branches | Last writer wins, history in the audit log |
| Tax | Receipt numbering | Cannot collide (device series) |

**Other rules**
- **Attachments** use a separate queue. Records sync first. Photos upload to signed URLs, compressed (1200 px, JPEG q75, as today).
- **Versioning:** each command type has a `schemaVersion`. The server rejects devices below `minClientVersion` with an update-required message.
- **Time:** business dates are local (Asia/Karachi). Ordering uses the server's `changeSeq`. A device clock more than 5 minutes off shows a warning.
- **Scope:** staff devices pull only their branches, plus a customer lookup by CNIC, phone or name that returns minimal fields.
- **Restore:** a cloud-linked device never restores a local backup into the live workspace. Recovery mode opens an old backup read-only, under a new device identity.

### 6.4 Sale locks
- The primary PC holds the locks of all available stock in its branch. A lock is per bike, and moves only through the server.
- A phone asks `POST /v1/locks/{bike}`. If the PC is online, the server asks it to release that lock over the sync channel and grants it within seconds. If the PC is offline, the request is refused and the phone saves a draft.
- Drafts are `SubmitSaleDraft` commands. When the PC syncs, it posts valid drafts automatically and notifies the salesman. Invalid drafts go to Needs Attention.
- A lost PC: the owner reassigns the primary device, the server revokes the old device, and the old device's later commands go to manual reconciliation.

### 6.5 Licensing and entitlements
- **Lifetime:** a license file `{edition, deviceId, features[], updatesUntil, issuedAt}` signed with Ed25519. The app holds the public key and verifies offline. The existing Firestore check stays for one transition release.
- **Cloud:** the server returns entitlements on sign-in and on every sync: plan, branch allowance, state (active/grace/expired), features. The device caches them signed by the server, so expiry behaviour (§4.3) also works offline.

### 6.6 Security and privacy
- Server-side authorization on every endpoint, covered by an authorization test matrix (§11.6).
- CNIC and witness documents live in private storage with signed URLs that expire in 5 minutes. Every document view is audit-logged.
- Phones:
  - App lock (PIN or biometric).
  - Document cache cleared after 7 days.
  - Screenshots blocked on document screens (Android `FLAG_SECURE`).
  - Data wiped when the device is revoked or the user signs out.
- Backups (cloud export and local export) are encrypted. This closes an open item from the 2026-12-03 review.
- Never uploaded: local password hashes, the license cache, PC file paths.
- A privacy policy and data retention rules are published before R1. Customers can ask for their data to be deleted through the owner.

## 7. Mobile app

The full screen list, states and flows are in the [Figma prompt](../design/mobile-figma-ui-ux-prompt.md). This section maps them to releases and rules.

| Release | Screens (Figma IDs) | Capability |
|---|---|---|
| R1 | 01–16, plus **read-only** 19–20, 27–28, 30–31, 44 | Welcome, pairing code, Demo, sign-in, device access, app lock, owner Home, Alerts, Reports, More, Settings, Account & Privacy. **Read-only lists (owner decision, 2026-12-04):** Stock and Bike Detail, Installments and Contract Detail, Customers and Customer Profile, Investment and Capital. The owner can preview and download R1 PDFs from read-only data. Sales, collection and other business writes begin in later releases. |
| R3 | 17–46 | Stock, transfers, sales wizard, installments and collection, customers, cash and day close, expenses, approvals, sync center, audit log, admin, suppliers, capital, tax |

Rules that apply on every screen:
- The top bar shows the branch picker (where the role allows a choice) and the sync indicator. Transactions always show their branch.
- Statuses look different from each other: Synced, Offline, Draft, Waiting for branch PC, Cash received · Pending sync, Posted, Needs attention, Read-only, Demo.
- Amounts use the numeric keypad and lakh grouping, with 48 dp touch targets.
- **Store-safe copy:** no prices or purchase actions anywhere. Use "installment", "contract", "EMI" and "collection", never "loan", "credit" or "finance".
- **Camera only to scan the pairing QR (owner decisions 2026-12-04, changed 2026-12-05):** everything else is typed by hand. Devices join by signing in, or with the pairing shown on the PC as a QR and a 6-digit code together; the camera permission is asked only when the owner taps **Scan QR**, and typing the code always works. No other photos from the phone. Dialer and share intents instead of SMS or call-log permissions. No background location.
- **Demo mode** uses local synthetic data and saves nothing. It is the entry for the Play reviewer and for sales demos.

### R1 mobile PDF downloads

An authorized owner can open **Download PDF** on the screens below. The phone generates a PDF from the selected single-branch snapshot, presents a preview, then lets the owner **Save PDF** to an Android-selected location or **Share** through the system sheet. Reports, statements and summaries are read-only exports. Posted sale invoices and collection receipts remain in the R3 sale and collection flows.

| Entry point | R1 PDF |
|---|---|
| Reports (13) | Sales summary, Profit summary, Outstanding EMIs, Stock list and internal Tax summary. Use the selected report, period and branch. Label stock with its snapshot date and selected filters. |
| Stock (19) | Stock list using current authorized filters, with the same generator as Reports. |
| Contract Detail (28) | Individual installment statement with schedule, posted payments, due dates and verified remaining balance. |
| Customer Profile (31) | Individual customer statement with cash and installment transaction history and verified balances. Mask identifiers and omit identity images and witness documents. |
| Investment (44) | Capital and investment summary with pool balances and the applicable period. |

- Generate PDF bytes on the phone from synced records already available to the owner. Reuse the Windows rendering styles and domain calculations where portable. The existing Windows save paths and PC-local files are separate from Android output. R1 needs no PDF upload to Firebase. [Synced records](../../lib/app/features/sync/domain/cloud_records.dart) · [Windows PDF service](../../lib/app/core/services/report_pdf_service.dart)
- Build the preview and saved file from the same authorized snapshot and filters. Put the showroom, branch, period (if applicable), and data date on the document. Use an **As of** timestamp on cached exports. Allow generation offline, including read-only expiry, while the owner can still access a complete cached snapshot. If the data for the selection is incomplete, explain that it needs to sync before exporting. Use the normal empty state for a complete selection with no records.
- Save through Android's system picker with MIME type `application/pdf`. Show **PDF saved** only once the write succeeds, with **Open** available from the confirmation. Cancellation returns to the preview. For a failed save or generation, keep the selection and show **Try again**. The picker gives access to the selected destination without a full storage permission. [Android save-file guidance](https://developer.android.com/training/data-storage/shared/documents-files#create-file)
- Gate preview, save, and share by owner session, device and branch. Use app-private temporary files for preview/share, clear them after use and on sign-out or revocation, and use filenames without identity numbers. The saved copy is outside the app's cache and remains at the location chosen by the owner. Demo supports synthetic, visibly marked PDF previews and keeps save/share unavailable.
- Test Windows-to-phone parity using the same synced fixtures, exact paisa totals, cancelled sales and tax adjustments, and multi-page lists. Cover offline valid cache, expired read-only, missing data, revoked access, no real records in Demo, picker cancel, failed write, saved file opening, and share dismissal. Include a manual Android pass that saves to Downloads and opens the result.

## 8. Windows app changes

| Area | Change | Release |
|---|---|---|
| Lifetime edition | No visible change except an "Upgrade to Cloud" card in Settings (W1) and the license-file activation | R0/R1 |
| Go Online | Wizard W2: account, plan, payment, upload with reconciliation report, connected | R1 |
| Pairing | QR and 6-digit code together for phones (W3); staff in R2 | R1 |
| Cloud & Subscription | Plan, renewal, grace, devices, export, turn off Cloud (W4) | R1 |
| App shell | Branch picker, sync indicator, operator with PIN switch (W5, W6), offline banner | R1 (sync), R2 (branches) |
| Sidebar | Transfers, Cash & Day Close, Approvals (badge), Sync Center, Audit Log | R2 |
| Lists | Branch column and filter in All-branches mode. Entry actions ask for a branch first | R2 |
| Inventory | In-transit and mobile-locked statuses, Transfer action, lifecycle timeline | R2 |
| Sales | Sync badges, Mobile Drafts list | R2/R3 |
| Installments | Branch tag, Collect for another branch, device receipt numbers | R2 |
| Customers | Cross-branch history with tags, defaulter warning | R2 |
| Reports | Branch filter, combined view, inter-branch dues, tax per branch | R2 |
| Settings | Branches, Staff & Roles, Devices, Sync | R2 |

**Desktop design gap:** the Figma prompt covers only W1–W6 on Windows. Before R2, the R2 desktop screens need their own design pass: branch management, staff, devices, transfers, day close, approvals, sync center, audit log, and the branch column in lists (§10).

## 9. Delivery plan

Each phase lists its scope, tasks, tests and exit criteria. Work inside a phase follows the repository's TDD rule: write the failing test first, see it fail, then fix (AGENTS.md §11).

### Phase A: now, in parallel with screen design

| # | Task | Output |
|---|---|---|
| A1 | Finish the manual test pass (steps 4–12 in [MANUAL_TEST_2026-12-03.md](../audit/MANUAL_TEST_2026-12-03.md)). Fix every bug test-first, including M1–M3 | Clean offline release; bug report updated. **2026-12-04: postponed by the owner** until the multi-branch work is done; the whole app is tested once at the end. The license test is done ([MANUAL_TEST_2026-12-04_LICENSE.md](../audit/MANUAL_TEST_2026-12-04_LICENSE.md)) |
| A2 | Owner decisions D1–D8 (§16) | Recorded in this file |
| A3 | **Spike S1:** Android build of the current app with Isar 3.1 and with the `isar_community` fork; check 16 KB page alignment (`zipalign -c -P 16 -v 4`, APK Analyzer) on an Android 15+ emulator | **Done 2026-12-04: go with `isar_community` 3.4.1.** See [spike-s1-android-16kb.md](spike-s1-android-16kb.md) |
| A4 | **Spike S2:** extract `InstallmentCalculator`, `InstallmentSchedule`, `SalesTaxService.quote`, pool split into `packages/showroom_domain` without Flutter/GetX/Isar imports; existing tests stay green | **Done 2026-12-04:** package created on `feature/multi-branch-sync`, schema unchanged, all tests green; R0 estimate 5–8 days. See [spike-s2-domain-package.md](spike-s2-domain-package.md) |
| A5 | **Spike S3:** end-to-end prototype: one command (`RecordPayment`) from one device through Firestore to another, with idempotent retry and a pull (changed from Cloud Run + Postgres after D1) | Latency and cost numbers. **✅ Done 2026-12-04:** Firestore sync proven (payment end to end in about 2.5 s, cost about free for 8 showrooms), Firebase Auth email/password works on Windows, rules drafted. See [spike-s3-sync.md](spike-s3-sync.md). |
| A6 | **Spike S4:** Ed25519 license file signing tool and offline verification in the app | **Done 2026-12-04:** signed licenses, online auto-renew, renewal code, 15-day warning + 15-day grace + read-only. See [spike-s4-signed-license.md](spike-s4-signed-license.md) |
| A7 | Start the long lead-time items: Google Play **organization** developer account (needs a D-U-N-S number, which takes weeks), Apple developer account, company registration documents, privacy policy draft | Accounts ready before R1 |
| A8 | Legal and store check: Google Play rules for apps in Pakistan that record installment sales, the Financial features declaration, account deletion, and Data safety | Written answers; store copy rules confirmed |
| A9 | Accountant answers for [sales-tax.md](sales-tax.md) §10, plus provincial tax per branch | Tax rules per branch confirmed |
| A10 | Desktop design brief for R2 screens (§10) | Prompt ready for the designer |

**Exit:** the offline release is clean, spikes S1–S4 are answered, D1–D4 are decided, and the developer accounts exist or are in progress.

### First public release = R1 only (owner decision, 2026-12-04)

**Progress (2026-12-06):** ✅ done · 🟡 started · ⬜ to do

| # | Step | Status |
|---|---|---|
| 1 | Sync design proven on Firestore (spike S3), Firebase Auth on Windows | ✅ |
| 2 | R0.2: `uid` + `branchId` on every synced record, repair of old data, backups | ✅ |
| 3 | Publisher core on the PC (`CloudRecords`, `Publisher`, `SyncStore.publish`) | ✅ |
| 4 | Owner decisions: plans and prices in Firebase, edited in the admin panel; 15-day trial, delete 5 days after an unpaid trial (§4.6) ✅. Lifetime customers get a discount (default 20%, set in the panel) ✅ | ✅ |
| 4b | License Manager "Plans" and "Online" tabs: plans, trial settings, online showrooms, Mark paid, cleanup of unpaid trials (§4.6) | ✅ 2026-12-05 |
| 4c | Trial approval, option A: trial requests, Approve (trial + claims + Lifetime check) / Reject in the License Manager (§4.6) | ✅ 2026-12-05 |
| 5 | Firestore adapter in the app (Firebase Auth sign-in, publish on change and reconnect), sync status | ✅ 2026-12-06 (PC side; the phone app is step 9): services done (`CloudAccount`, `CloudUpload` + `CloudTotals`, `CloudConnection`, `packages/showroom_firestore`); 2026-12-06: screen 2 (Go Online wizard, `/go-online`) built and checked live (`go_online_sim.sh wizard`); store publishes without read-write transactions (owner logins get 403). Screen 1 (Settings → Cloud, plans from the cloud with the Lifetime price) and the sync indicator (`CloudSyncService`: start, every 5 min, after Approve, on tap) built; `plans` and `billing` made readable without sign-in. Screen 5 (Cloud & Subscription: plan, banner, Export data, Turn off Cloud) built and checked live, including the trial ending unpaid (rules stop the sync) and Mark paid (sync again). Screen 3 (Pay / Renew: plan, JazzCash/EasyPaisa/bank from `billing/config`, TID + optional receipt picture to `payment_proofs/<ws>`, checked in the License Manager's Online tab) built and checked live (`go_online_sim.sh payment`). Release dialog after a restore or reset (Dashboard once, sync icon; Not now / Send) built and checked live (`go_online_sim.sh restore`). Publish on each change (`CloudRecords.changes`, 3 s quiet / 30 s max, retry after 1 min offline) built and checked live (`go_online_sim.sh change`). Screen 4 (Pair a phone: QR + code, Allow/Deny on the PC, `members/`, Revoke, phone limit; phones read only in the rules) built on the PC and checked live with a simulated phone (`go_online_sim.sh pair`); the phone app is next |
| 6 | License Manager: workspace, owner login and claims after payment | ✅ 2026-12-06: option A (Approve starts the trial and sets the claims; Mark paid / payment proofs extend it) |
| 7 | Go Online wizard (account, plan, payment, first upload with totals check) | ✅ 2026-12-06: screens 1–5, banner, sync indicator, release dialog (see step 5) |
| 8 | Security rules tested on a test workspace, then published by the owner | ✅ 2026-12-06: `firebase/firestore.rules` published by the owner, checked live (`go_online_sim.sh open`) |
| 9 | Mobile app (sign-in, app lock, Demo, Home, Alerts, Reports, 4 read-only lists, Settings, Privacy, local EMI reminders) | ⬜ |
| 10 | Full manual test of both apps | 🟡 Windows app and License Manager started 2026-12-06 ([MANUAL_TEST_2026-12-06_NEW_SHOWROOM.md](../audit/MANUAL_TEST_2026-12-06_NEW_SHOWROOM.md)); phone app after step 9 |
| 11 | Play Store: privacy policy, deletion page, Data safety, declarations, closed test 12 × 14 days, production | ⬜ |


**Audit fixes (2026-12-06), billing and data integrity, before the pilot:** payment and the nightly delete can no longer cross (the delete re-checks the subscription and marks it `deleting` in a version-checked write; Mark paid waits while it runs; a cut-off delete is finished the next night); one receipt credits one period (paid period and closed proof in one commit, a retry finds the proof paid); one trial per PC and email even with two Approves at once (subscription and trial records created together, only if none exist); the first-upload approval belongs to its workspace id; 14 days of grace after a paid plan (§4.3) in `syncUntil`, the License Manager and the app; the cleanup uses Pakistan dates on GitHub's UTC runner; a refresh still running when Cloud is turned off cannot bring the subscription back; the upload check is exact to the paisa (the PC rounds each record as the cloud does); a backup import writes the cloud hold before it swaps the database (no hold, no restore); Go Online saves a full backup before the first upload (§12).

**Audit fixes (2026-12-05), before the Firestore adapter is wired:** publisher runs one at a time per workspace (an older snapshot can no longer overwrite newer data); a run that keeps meeting conflicts reports `retryLater`, never synced; duplicate uids are repaired once at start, refused in backups and stop a publish; tax receipts link to their sale by `saleUid`, so a reused local sale id cannot take over a cancelled receipt; an older online license no longer replaces a newer renewal typed in by hand; a backup restore, checkpoint restore or factory reset holds the cloud publish until the owner releases it; factory reset is refused on a read-only license. Still open as R1 gates: Firestore rules checked with real owner/PC tokens on a test workspace (step 8), then one Windows → Firestore → phone pass where stock, outstanding EMIs, cash and tax totals match. Branch-filtered pull is R2.

The first release that goes to the Play Store is **R1 for a single branch**: the Windows PC goes online, and the owner's phone reads the data. Everything else (R0 items not listed here, R2, R3, R4, R5) comes in later updates.

Because the phone is read-only in R1, **the branch PC is the only writer**. That removes most of the hard sync work from R1:

| Needed for R1 | Why | Later |
|---|---|---|
| **R0.2 slim:** `uid` and `branchId` on every synced collection, backfilled once on old data. **Done 2026-12-04** (`SyncKeyed`, `SyncKeyRepair`, backups; checked on a copy of a real pre-R0.2 database) | Cloud records need one id that is the same on every device; Isar ids are local | `createdBy`, `deviceId`, `createdAt`, `updatedAt` come with the command handlers (R0.1/R0.5) |
| **Publisher on the PC:** after a change (and on a timer when online) the PC compares each record with what it last published (a hash per uid) and writes only the changed ones to `records/` with the next `seq`; removed rows become tombstones  **Core done 2026-12-04** (`CloudRecords`, `Publisher`, `SyncStore.publish`; memory and live Firestore tests). Still to do: the Firestore adapter in the app (Firebase Auth user), the trigger (after changes, on reconnect) and the UI, with Go Online | No edit to the ~110 places that save data; works after offline days, restores and checkpoints | Commands from phones and other PCs (R1.2/R1.3 full) come in R3 |
| Money in the cloud as integer paisa | Converted by the publisher; local fields stay as they are | R0.3 (local paisa) later |
| Firebase Auth email/password + claims, security rules | Spike S3 Q7 | Staff logins in R2/R3 |
| Go Online wizard: account, plan, manual payment check, first upload with totals check, connected | R1.5 | Payment gateway R4 |
| License Manager: create workspace, owner login and claims after payment | No server or Cloud Function needed | Admin web console later |
| Mobile app (new Flutter project): sign-in, pairing code, app lock, Demo, Home, Alerts, Reports, read-only Stock, Installments, Customers, Investment, Settings, Account & Privacy, and owner PDF downloads | R1.7 | Sale invoices and collection receipts are in R3 |
| Due-EMI reminders on the phone as **local notifications** scheduled from synced data | No push server needed | FCM push later |
| Store items (§14), closed testing with 12 testers for 14 days | Personal developer account | — |

Not in the first release: command handlers and outbox (R0.1, R0.5), audit log (R0.4), Android build of the Windows app (R0.6), dialogs refactor (R0.7), encrypted backup (R0.10), attachments/photos in the cloud (R1.4), turn-off-cloud (R1.9, export only), multi-branch (R2), phone actions (R3).

### R0: Foundation (offline release, no visible cloud)

Goal: make the data and code sync-ready without changing what the user sees. Ship it to existing Lifetime customers.

| # | Task |
|---|---|
| R0.1 | Extend `packages/showroom_domain` (started in S2: calculator, schedule, pools, tax): money type (`Paisa`), tax, installment calculator and schedule, pool allocation, command types and handlers for the existing actions (create sale, reverse sale, record payment, discount, admin complete, add expense, edit expense, delete expense, capital in/out, add bike, purchase batch, edit batch). Services in the app call these handlers — ⏭ later (not needed for the first release; started in S2) |
| R0.2 | Add `uid`, `branchId` (= the main branch uid), `createdBy`, `deviceId`, `createdAt`, `updatedAt` to every collection. Migration fills existing rows once (idempotent, flag in prefs, checkpoint before) — **✅ slim version done 2026-12-04:** `uid` + `branchId` on 14 collections, startup repair, backups. `createdBy`/`deviceId`/`createdAt`/`updatedAt` later with R0.1/R0.5 |
| R0.3 | Money to integer paisa: add `…Paisa` fields, migrate, switch every read and write, keep the old double fields one release for rollback, then remove them in R1. Backup format version 3 carries both — ⏭ later; the cloud already gets paisa from the publisher |
| R0.4 | `AuditEntry` written by every command handler, including before/after snapshots for deletes and price changes. Audit Log screen (owner, read-only) — ⏭ later |
| R0.5 | `Command` outbox table written in the same transaction as each command (status `local` in the Lifetime edition, so nothing is sent) — ⏭ later |
| R0.6 | Platform adapters for window, tray, single instance, notifications and device id. The app compiles for Android with stubs — ⏭ later (the phone app is a separate project) |
| R0.7 | Move the 21 controller dialogs into views. Controllers return results or errors; views show them — ⏭ later |
| R0.8 | Signed license file (S4) alongside the current Firestore check — **✅ Done 2026-12-04** (spike S4, License Manager) |
| R0.9 | Move `main` to `isar_community` (S1 result; the change is on branch `spike/android-16kb`) — **✅ Done 2026-12-04** (on `feature/multi-branch-sync`) |
| R0.10 | Encrypted backup export (password or key file) with import of old unencrypted backups — ⏭ later |
| R0.11 | Store the Firestore/old-license fallback plan and a rollback path for every migration — ⏭ later |

Tests:
- Migration tests on copies of real anonymised databases: totals in paisa equal the old doubles rounded to the paisa for every contract, pool, sale and expense; uids unique; running twice changes nothing.
- Domain package unit tests: everything moved keeps its existing tests, plus property tests (2,000 random amounts) for the paisa arithmetic.
- Every command handler: success, every rejection, audit entry written, outbox row written in the same transaction (a forced failure leaves neither).
- Android compile and smoke test in CI.
- The full existing suite stays green.

**Exit:** the offline app behaves exactly as before; the totals reconciliation report shows no difference on three real customer databases; it builds for Android.

### R1: Cloud for one branch, owner phone read-only

| # | Task |
|---|---|
| R1.1 | Backend on Firestore (D1, [spike-s3-sync.md](spike-s3-sync.md)): workspace layout (commands, records, `changeSeq`), security rules, Firebase Auth email/password with workspace/branch/role claims set by the License Manager, entitlements — **✅ 2026-12-06:** layout and publish on real Firestore, Auth with `ws` claims set by the License Manager, rules published by the owner and checked live |
| R1.2 | Branch-authority command handlers from `showroom_domain`, run on the branch PC inside an Isar transaction; invariant checks I1–I7; idempotency by command uid (`packages/showroom_sync`) — ⏭ later (R1 phone is read-only, the PC publishes directly) |
| R1.3 | Sync client: push worker with backoff, pull with paging, rebase, Needs Attention list, Sync Center (Windows) — **✅ PC side 2026-12-06:** `CloudRecords` + `Publisher`, Firestore adapter, publish on start, every 5 min, on each change and on reconnect, sync indicator. Pull, Needs Attention and Sync Center later (R2) |
| R1.4 | Attachments queue and signed URLs — ⏭ later (no photos in the cloud in the first release) |
| R1.5 | Go Online wizard (W1–W4): account (email and password, email verification), plan, manual payment verification through an **admin console** (internal web tool for the company), backup, upload, before/after reconciliation, approve, connected — **✅ 2026-12-06:** screens 1–3 and 5, payment proofs checked in the License Manager (no web console in R1). **2026-12-07:** plan categories (Basic, Pro, Max × Monthly / 6 Months / Yearly), upgrade with credit, Your plan, account titles and IBAN for the ways to pay, done screen after a payment; Turn off and back on with one sign-in. Manual test of every screen done 2026-12-07 |
| R1.6 | Owner phone joins by signing in (email/password) or a typed 6-digit pairing code (10 min); staff PIN on the PC (single owner in R1) — **🟡 PC side ✅ 2026-12-06** (screen 4: QR + 6-digit code, Allow/Deny, Revoke, phone limit per plan); the phone side comes with R1.7. Staff PIN in R2. PC side checked by hand 2026-12-07 |
| R1.7 | Mobile app R1: owner sign-in and pairing, Home, Reports, Alerts, read-only Stock, Installments, Customers and Investment, [owner PDF downloads](#r1-mobile-pdf-downloads), Demo, App Lock and local due-EMI reminders. Owner verification on the signed APK, published policy pages and Play Store release are tracked in the [manual and release checklist](../testing/mobile-r1-release-checklist.md). |
| R1.8 | Subscription states (active, grace, expired), banners, local-only posting after expiry, export — **✅ 2026-12-06** (trial, trial ending, unpaid, payment pending, active, expired, deleted; banner; Back up this PC; checked by hand 2026-12-07) |
| R1.9 | Turn off Cloud: download everything, convert to a local workspace, schedule cloud deletion — ⏭ later. First release: Export data + Turn off Cloud (sign out, PC data untouched) ✅ |
| R1.10 | Monitoring, nightly invariant job, daily database snapshots, cost alerts — 🟡 nightly cleanup of unpaid trials, old pairing codes and receipt pictures runs in GitHub Actions; cost alerts ⬜ (set a budget alert in the Firebase console) |
| R1.11 | Play Store internal testing → closed testing (12+ testers for 14 days if the account is personal) → production — ⬜ to do |

Tests:
- **Sync simulation** (new `test/sync/`): a fake server built from `showroom_domain`, 2–4 simulated devices with their own Isar instances, a deterministic clock, and network chaos (drop, duplicate, delay, reorder, crash between local commit and push). After 1,000 random commands, every device equals the server and invariants I1–I7 hold.
- Idempotency: every command sent 1–5 times gives one effect.
- Rebase: rejected commands roll back locally and appear in Needs Attention.
- Upload reconciliation: before/after totals match on three real anonymised databases.
- Backend: handler tests against Postgres (Docker in CI), the authorization matrix, entitlement states.
- Mobile: widget tests for 01–16, golden tests at 360/390/430 dp in both themes, Demo never calls the network.
- Manual: pilot with one real showroom for 2 weeks; daily comparison of PC totals and server totals.

**Exit:** the pilot showroom runs two weeks with zero reconciliation differences; the Play Store app is approved; the admin console can activate and expire a workspace.

### R2: Multi-branch on Windows

| # | Task |
|---|---|
| R2.1 | Branches, members and roles, discount limits, PIN switch (W6), device approval, primary PC per branch. **At most 3 branches per showroom** (owner, 2026-12-06): plans get a "Branches included" field (1–3) and the License Manager's showroom form is capped at 3 |
| R2.2 | Branch scope in every query, list and report; All-branches read-only mode |
| R2.3 | Per-branch pools, capital per branch, cash transfers |
| R2.4 | Stock transfers with dispatch, receive by identifier match, cancel and return; inter-branch dues; settlement |
| R2.5 | Collection for another branch |
| R2.6 | Sale locks held by primary PCs; lock server endpoints |
| R2.7 | Day close |
| R2.8 | Approvals (discount, expense, cancellation, device) on Windows |
| R2.9 | Defaulter flag and cross-branch customer history |
| R2.10 | Tax per branch, receipt series per branch and device, tax report per branch |
| R2.11 | Import an existing Lifetime database into a chosen branch, with a review of duplicate engine numbers and CNICs |
| R2.12 | Primary PC replacement and lost-PC recovery |

Tests:
- Two-branch simulation: both PCs offline for a simulated day, each sells and collects, then reconnects. No duplicates; invariants hold.
- Transfer state machine: every transition, every illegal transition, retries, network failure in the middle; a bike in one location; company profit unchanged; dues correct.
- Collection for another branch: contract balance, receiving drawer, and due.
- Lock tests: PC online grants within the timeout; PC offline refuses; a revoked PC cannot post.
- Authorization: Branch A cashier cannot read Branch B finances or documents through any endpoint.
- Import review: duplicates surface and nothing is lost.
- Manual: two test branches on two PCs for a week, then a real two-branch pilot.

**Exit:** the two-branch pilot passes the §13 acceptance list.

### R3: Mobile operations (Android)

| # | Task |
|---|---|
| R3.1 | Screens 17–46 per the Figma prompt, role-based navigation |
| R3.2 | Mobile sale wizard with lock or draft, receipt share (PDF, WhatsApp) |
| R3.3 | Offline collection with device receipt series, offline cash limit, overpayment flow |
| R3.4 | Recovery agent flow: assigned contracts, call and WhatsApp reminders, today's totals |
| R3.5 | ~~Camera capture and OCR~~ dropped for now (owner, 2026-12-04): CNIC and engine numbers are typed, with format checks |
| R3.6 | Stock receive by typed engine/chassis number, expense without photo, approvals on phone |
| R3.7 | Document security on phones (cache expiry, `FLAG_SECURE`, wipe on revoke) |
| R3.8 | Optional Bluetooth thermal receipt printing |

Tests:
- Mobile simulation: an agent offline for a day records 50 collections, a second agent duplicates 3 of them; after sync, the totals, overpayment flags and receipt numbers are correct.
- Draft flow: the PC is offline, then online, and posts the draft; the bike was sold meanwhile, so the draft goes to Needs Attention.
- Widget and golden tests for every R3 screen and state; accessibility checks (labels, 48 dp targets, large text).
- Manual: two recovery agents for two weeks in the pilot.

**Exit:** the agents' cash, receipts and contract balances reconcile daily for two weeks.

### R4: Billing and production
- Payment gateway (card or wallet API) in the Windows wizard, invoices, renewal reminders, automatic grace and expiry, refunds, branch allowance changes, device transfer.
- Pricing finalised from pilot usage (storage per branch, sync volume).
- Support tooling: workspace health page, invariant failures, resend pairing code, export on request.
- Tests: billing state machine, webhook idempotency, expiry offline behaviour, renewal resumes sync.
- **Exit:** first paying Cloud customers onboarded without manual database work.

### R5: iOS and Urdu
- iOS build of the same app, App Store review (enterprise or multiplatform rules re-checked), Urdu localisation with RTL review on the mobile screens.
- **Exit:** App Store approval; Urdu screens reviewed by a native reader.

## 10. Design track (parallel)

| Needed for | Design work | Source |
|---|---|---|
| R1 | Mobile 01–16 (Welcome, QR, Demo, sign-in … Account & Privacy), Windows W1–W4, store listing graphics | Figma prompt |
| R1/R2 | Windows W5 (shell), W6 (PIN switch) | Figma prompt |
| R2 | **Desktop multi-branch screens:** Branches, Staff & Roles, Devices, Transfers (list, detail, dispatch, receive), Cash & Day Close, Approvals, Sync Center, Audit Log, branch column and filters in Inventory, Sales, Installments, Customers, Reports | **New brief needed (A10)** |
| R3 | Mobile 17–46, wizard steps, states and overlays, tablet layouts | Figma prompt |

**Handoff checklist for each screen:** every state is designed (loading, empty, offline, error, permission denied, pending, posted, needs attention); copy follows the store-safe rules; the branch is visible on transactional screens; light and dark themes; 360/390/430 dp widths. Development of a screen starts only after its frames pass this checklist.

## 11. Test strategy

### 11.1 Levels
| Level | Tool | What |
|---|---|---|
| Domain unit | `dart test` in `showroom_domain` | Money, tax, schedules, pool splits, command handlers, invariants; property tests with random inputs |
| App integration | `flutter test` with `TestEnv` (real Isar) | Repositories, migrations, outbox, rebase, services |
| Sync simulation | `test/sync/` with a `FakeSyncServer`, several `TestEnv` devices, a deterministic clock and a chaos network | Exactly-once, convergence, conflicts, invariants |
| Backend | `dart test` against Postgres in Docker | Handlers, idempotency, authorization matrix, entitlements, jobs |
| Widget and golden | `flutter test` + goldens | Every screen state, three phone widths, both themes |
| End-to-end | `integration_test` on a Windows runner and an Android emulator against a staging backend | Go Online, pairing, sale, collection, transfer |
| Manual | Scripts in `docs/audit/` | Each phase's pilot checklist |

### 11.2 New test helpers
- `FakeSyncServer`: in-memory server using the same `showroom_domain` handlers, with controllable failures.
- `SimDevice`: wraps a `TestEnv` with a device id, role, branch and sync client.
- `ChaosNetwork`: drops, duplicates, delays and reorders requests with a seed, so failures can be replayed.
- `Reconcile.compare(deviceA, deviceB | server)`: compares totals per branch and pool, contract balances, stock locations and tax liability.

### 11.3 Simulation tests (the safety net for money)
1. Random command streams (1,000+ per seed, 50 seeds in CI) across 2 branches and 4 devices. After the network heals: all devices equal the server, and I1–I7 hold.
2. A crash between the local commit and the push, then a restart: the command is sent once.
3. Duplicate collection by two agents: both are applied and the contract is flagged.
4. Transfer under chaos: the bike is never in two places, and company profit is unchanged.
5. Expiry while offline: local posting continues, and after renewal everything syncs once.
6. Old backup restored in recovery mode: nothing is re-sent.

### 11.4 Migration tests
- Three or more real customer databases, anonymised (names, CNICs and phones replaced), kept outside the repo, run in CI from a private bucket.
- For every migration step: reconciliation totals before and after, idempotency (run twice), and a rollback rehearsal from the pre-migration checkpoint.

### 11.5 Performance targets
- Initial upload of a database with 5,000 bikes, 20,000 payments and 5,000 photos completes, with progress shown and resume after interruption.
- Steady-state pull after one day offline at one branch takes under 30 seconds on a 4G connection.
- Mobile cold start to Home takes under 3 seconds on a mid-range Android phone with cached data.

### 11.6 Security tests
- Authorization matrix: every endpoint × every role × own/other branch, generated and asserted in CI.
- A revoked device is rejected on its next request; its cached data is wiped on the next app start.
- Signed URLs expire; documents cannot be listed.
- App Check rejects requests from tools outside the app; sign-in rate limits work.

### 11.7 Rules for every pull request
- Write the failing test first (TDD), as in AGENTS.md.
- Any money change needs a property or simulation test.
- Any new command needs an idempotency test, a rejection test, an audit test and an authorization test.
- `flutter analyze` has 0 errors and 0 warnings; the full suite and the simulation suite are green.

## 12. Migration and rollout

1. **R0 migration (offline):** a checkpoint first, then an idempotent migration (uids, paisa, branch = main), then a reconciliation report saved to `Documents/ShowroomPulse/Reports/`. If totals differ, the app restores the checkpoint and shows a support message.
2. **R1 Go Online:** backup → upload in resumable chunks → server rebuilds state from the uploaded snapshot → before/after totals → owner approves → the device switches to sync mode. Until approval, the PC stays in local mode and nothing changes.
3. **R2 import of other branch databases:** the review screen resolves duplicate engine/chassis numbers and shared CNICs before any write.
4. **Pilot order:** an internal test workspace → one friendly single-branch showroom (R1) → one two-branch showroom (R2) → field agents (R3) → general availability (R4).
5. **Rollback:** each release keeps the previous data fields for one version; the server can pause sync per workspace; a device can be put back into local mode by support.

## 13. Acceptance criteria (release gates)

| Gate | Criterion |
|---|---|
| Migration | Stock counts, contract balances, pool cash and tax totals match to the paisa before and after |
| R1 mobile PDFs | Authorized owner can preview, save and reopen each supported PDF. Filtered figures match the source snapshot to the paisa, and cached PDFs display their data date. |
| Isolation | A Branch A cashier cannot see Branch B finances or documents through the UI or the API |
| Offline | Both primary PCs and two agents work a full day offline; after reconnecting, everything syncs once, receipt numbers are unique, and invariants hold |
| Locks and drafts | A phone draft posts automatically when the PC comes online; a conflicting draft goes to Needs Attention |
| Transfers | Insufficient permissions are refused; dispatch, receive, cancel, return, retry and network failure all behave; one location per bike; company profit unchanged; dues correct |
| Billing | Lifetime keeps working offline; Cloud grace and expiry behave as in §4.3; renewal resumes sync; export always works |
| Recovery | Lost-PC recovery and old-backup recovery create no duplicate sales, payments or receipt numbers |
| Store | Play review passes with Demo access; no purchase UI or loan wording in the app or listing |

## 14. Store, legal and privacy checklist (before R1 submission)
- [ ] Google Play organization account, identity verification, D-U-N-S.
- [ ] Target API level and 16 KB page size requirement met (S1).
- [ ] App access: Demo mode documented for reviewers.
- [ ] No purchase UI, prices or external purchase links in the app; listing says a Showroom Pulse Cloud account is required.
- [ ] Financial features declaration: business record keeping for showroom staff; the app does not offer personal loans. Re-check Google Play requirements specific to Pakistan.
- [ ] Data safety form: customer names, phones, CNIC numbers and photos, encrypted in transit and at rest, shared with no third parties, deletion on request.
- [ ] Privacy policy URL and an account deletion web page; in-app deletion request (screen 16).
- [ ] Permissions: internet, biometric, notifications, and the camera only for **Scan QR** at pairing (asked when tapped); no SMS, call log, contacts or background location.
- [ ] Re-check every store rule above on the day of submission, because store policies change.

## 15. Risks

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Sync corrupts money | Medium | High | Command sync with server re-validation, invariants, simulation tests, daily reconciliation, pilots |
| Isar 3 unmaintained or fails the 16 KB rule | High | High | Spike S1 in Phase A; fork or migrate in R0 |
| Money migration rounding errors | Medium | High | Paisa migration with reconciliation and checkpoint rollback; keep old fields one release |
| Store rejection (loan policy, billing) | Medium | High | Store-safe copy, declarations, Demo access, legal check A8 |
| Field staff fraud | Medium | Medium | Offline cash limits, audit log, day close, device receipt series |
| Cloud costs (photos) | Medium | Medium | Compression, storage allowance per branch, cost alerts |
| Scope too large for one developer | High | Medium | Ship R0 and R1 first; each release is usable on its own |
| Owner loses trust after a sync error | Low | High | Visible sync status, Needs Attention with clear actions, support console |

## 16. Open decisions

| ID | Decision | Recommendation | Needed by |
|---|---|---|---|
| D1 | Server database | **Decided 2026-12-04: Firestore** (branch PC applies commands; Cloud Run worker as fallback); Firebase Auth/Storage/FCM. See [spike-s3-sync.md](spike-s3-sync.md) | End of Phase A |
| D2 | Stock transfer accounting | Inter-branch dues (no cash check) | R2 |
| D3 | Capital pools | Per branch; company totals as sums | R2 |
| D4 | Agent offline cash limit | Rs 2,00,000 default, configurable per agent | R3 |
| D5 | Pricing | Per active branch; Lifetime-to-Cloud upgrade discount | R4 (draft in R1) |
| D6 | Local DB on Android | Proposed by spike S1: `isar_community` fork (owner to confirm) | R0 |
| D7 | Pilot showrooms and PCs | One single-branch (R1), one two-branch (R2) | R1 |
| D8 | Payment verification in R1 | Manual through the admin console | R1 |

## 17. Glossary

| Term | Meaning |
|---|---|
| Workspace | One showroom business with all its branches |
| Primary PC | The Windows PC that may post sales for a branch while offline |
| Command | A domain action sent to the server (create sale, record payment …); idempotent by uid |
| Rebase | Re-running pending local commands on top of newly pulled server state |
| Sale lock | The right to sell a specific bike; held by one device at a time |
| Inter-branch due | An amount one branch owes another after a transfer or collection; settled by the owner |
| Needs Attention | A command the server rejected or flagged; shown with its reason and allowed next actions |
| Day close | End-of-day cash count against the expected drawer cash |
| Paisa | Integer money unit (Rs 1 = 100 paisa) used for all stored amounts |
