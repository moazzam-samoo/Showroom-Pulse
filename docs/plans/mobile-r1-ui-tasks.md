# Showroom Pulse Android R1 UI — Task List

This is the historical UI prototype checklist. The current owner app uses real Cloud data and keeps sample data in Demo. See the [Firebase wiring plan](mobile-r1-firebase-wiring.md) and [manual and release checklist](../testing/mobile-r1-release-checklist.md) for current status.

- **Scope:** Android R1 owner app UI prototype (`mobile/`), UI only — no Firebase SDKs, no network calls, no real data, no camera or biometric permissions, no actual file exports.
- **Branch:** `feature/multi-branch-sync` · **Application ID:** `com.showroompulse.mobile`
- **Source of truth:** [mobile-r1-ui-master-prompt.md](../design/mobile-r1-ui-master-prompt.md) · [multi-branch-sync-mobile.md](multi-branch-sync-mobile.md#7-mobile-app) · [mobile-design-system.md](../design/mobile-design-system.md) · [showroom_pulse_mobile_design_system.md](../design/showroom_pulse_mobile_design_system.md)
- **Implementation plan:** [mobile-r1-ui-implementation.md](mobile-r1-ui-implementation.md)
- **Status values:** `todo` | `built` | `tested by owner` | `committed`
- **Progress:** `22 / 25` done (1 Foundation + 22 screen families + 1 shared PDF preview + 1 final verification & README)

---

## Build Loop (Mandatory Per Screen)

1. Write failing widget test(s) for the screen and its alternate states; run `flutter test` and watch them fail.
2. Build the screen matching its reference image in `Mobile App UI/` and its row in `mobile-r1-ui-master-prompt.md` (if they disagree, follow the master prompt).
3. Run `flutter analyze` and `flutter test` inside `mobile/`. Both must pass cleanly with zero errors/warnings.
4. Run on an Android emulator/device (or build a debug APK), then provide the owner with short manual test steps (taps, expected visuals, and alternate states).
5. Wait for the owner's result. Fix any reported issue test-first, then ask the owner to verify again.
6. Only after the owner says OK: update this task list row status to `committed` and commit **this screen alone** on `feature/multi-branch-sync` (do not push unless asked).
7. Move to the next row in build order.

---

## R1 Task List (In Build Order)

| Done | ID | Screen | Reference Image | Key States / Notes | Status |
| :---: | :---: | :--- | :--- | :--- | :--- |
| [x] | `F0` | Foundation (project, theme, logo, shared widgets, formatters, `showroom_domain` adapters, fixtures, `MockAppController`, 3-tab shell) | Design system + all R1 refs | `mobile/`, `com.showroompulse.mobile`, offline-only deps (`showroom_domain` path dep), `// Authored by: Moazzam Samoo` footer rule | `committed` |
| [x] | `01` | Splash | `Mobile App UI/01 · Splash.png` | Center logo + name on white; first launch → `02`, returning owner → `10`, pending device → `09`, startup-failure fixture + `Retry` | `committed` |
| [x] | `02` | Welcome | `Mobile App UI/02 · Welcome.png` | `Sign In` → `05`, `Enter Pairing Code` → `03`, `View Demo` → `04`, `Privacy` → `16` (public-only) | `committed` |
| [x] | `04` | Demo Mode (bottom sheet) | `Mobile App UI/04 · Demo Mode.png` | Isolated synthetic Demo session (`Showroom Pulse Demo · Saddar`); `Start Demo` → `11` with persistent `Demo · Nothing is saved` banner; `Back to Welcome` | `committed` |
| [x] | `05` | Sign In | `Mobile App UI/05 · Sign In.png` | Real email/password validation, show/hide, `example.test` mock accounts, loading, invalid credentials & offline errors, `Forgot password?` → `06`, single workspace skips `08`, unassigned → `08`, pending → `09` | `committed` |
| [x] | `06` | Password Recovery | `Mobile App UI/06 · Password Recovery.png` | Email validation, `Send Reset Link`, generic preview confirmation, mock resend, back to `05`; owner-only Windows PC guidance (replaces staff-invitation help) | `committed` |
| [x] | `03` | Enter Pairing Code | `Mobile App UI/03 · Enter Pairing Code.png` | `Type code` + simulated `Scan QR` (`showroompulse://pair?code=482910`), manual fallback, prefilled `Phone name` field, 10-min single-use note, invalid/expired/used/phone-limit/offline states, `Sign in instead` → `05`, valid → `09` | `committed` |
| [x] | `08` | Choose Workspace | `Mobile App UI/08 · Choose Workspace.png` | Single showroom (`Sample Motors`, `Saddar · Owner`), skipped on normal single-workspace sign-in; `Not connected yet` → `03`, offline cached entry → `10`, offline no-cache & revoked/unassigned states | `committed` |
| [x] | `09` | Device Access | `Mobile App UI/09 · Device Access.png` *(card style reused)* | Repurposed for pairing approval: phone name, `Waiting for the PC to Allow`, manual `Check status`, denied (`The PC denied this phone`), revoked (`Removed on the PC`), switch account; approved → `10` | `committed` |
| [x] | `10` | App Lock (Unlock + Setup/Settings) | `Mobile App UI/10 · App Lock.png` + `09 · Device Access.png` *(setup layout)* | 4-digit PIN setup/confirm/unlock, backspace, wrong PIN + retry, `Forgot PIN? Sign in again`, simulated fingerprint & auto-lock toggles, hides all business data while locked, locks on background resume | `committed` |
| [x] | `11` | Owner Home | `Mobile App UI/11 · Owner Home.png` | Computed KPIs, `Saddar` + `Updated from PC · 10 Dec, 4:12 pm`, bell → `12`, shortcuts → `19` & `27`, Recent Activity, pull-to-refresh; stale >1 day, offline cached, offline no-cache, Cloud off on PC, online copy deleted, grace/expiry banners | `committed` |
| [x] | `12` | Alerts | `Mobile App UI/12 · Alerts.png` | Date groups (`Today · 10 Dec 2026`, `Earlier`), unread cyan dots, `Mark all read`, seen/unseen toggle, EMI alert → `28`, back restores list, empty state | `committed` |
| [x] | `13` | Reports | `Mobile App UI/13 · Reports.png` | Date/range sheet (`Today`, `This Week`, `This Month`, `All Time`), Sales & Profit bar chart + tabular detail toggle, Outstanding EMIs, Stock Valuation, Tax Collected (separate), `Download PDF` → `P1` | `committed` |
| [x] | `14` | More | `Mobile App UI/14 · More.png` | Show the showroom and an `Owner` or `Demo` badge. Link to `19`, `27`, `30`, `44`, `15`, `16`. Offer `Exit Demo` in Demo. | `committed` |
| [x] | `15` | Settings | `Mobile App UI/15 · Settings.png` | Workspace + `Saddar`, Cloud plan badge (`Max · 6 Months`), all 8 `CloudPlanKind` states, paid/free until + days left, phones `1 / 5`, `Renew on your Windows PC: Settings → Cloud` (zero prices/Pay links), App Lock → `10` setup, Due EMI Alerts toggle, Privacy → `16`, confirmed Sign Out → `02` | `committed` |
| [x] | `16` | Account & Privacy | `Mobile App UI/16 · Account & Privacy.png` | Public Policy view (from `02`) + authorized view (from `14`/`15`): cached size, `Clear cached documents` confirmation, account deletion explanation + confirm + mock success/retry, preserves fake showroom accounting records | `committed` |
| [x] | `19` | Stock (read-only) | `Mobile App UI/19 · Stock.png` | Search maker/variant/engine/chassis, status pills (`All`, `Available`, `Installment`, `Sold`) + condition pills (`New`, `Used`), neutral bike-icon placeholders (no photos), row → `20`, `Download PDF` → `P1` (active filters). Excludes `Add Bike` & `In Transit` | `committed` |
| [x] | `20` | Bike Detail (read-only) | `Mobile App UI/20 · Bike Detail.png` | Neutral bike placeholder (no photo), asking price + owner purchase cost, identifiers & papers summary. Excludes `Transfer` & `Sell Bike`. Back keeps `19` search/filters/scroll | `committed` |
| [x] | `27` | Installments (read-only) | `Mobile App UI/27 · Installments.png` | `Today`, `Overdue`, `This Week`, `All` filters with computed counts, `InstallmentSchedule` status & remaining balance, card → `28`. Excludes `Collect` button | `committed` |
| [x] | `28` | Contract Detail (read-only) | `Mobile App UI/28 · Contract Detail.png` | Verified balance, customer/bike links (→ `31` / → `20`), terms, payment history, **full** installment schedule (all 6 EMIs on `#SP-409`), `Download PDF` → `P1`. Excludes `Collect Payment` button & `28 · Collect Payment.png` sheet | `committed` |
| [x] | `30` | Customers (read-only) | `Mobile App UI/30 · Customers.png` | Search name/phone/masked CNIC, initials avatars (no photos), masked identifiers only, row → `31`, empty & No results variants | `committed` |
| [x] | `31` | Customer Profile (read-only) | `Mobile App UI/31 · Customer Profile.png` | Masked phone/CNIC, simulated `Call` preview action (no dialer/permission), Contracts & Bikes links (→ `28` / → `20`), CNIC unavailable PC-guidance card, `Download PDF` → `P1` | `committed` |
| [ ] | `44` | Investment & Capital (read-only) | `Mobile App UI/44 · Investment & Capital.png` | Invested/Allocated/Returned/Available summary, all 4 capital pools (`Personal`, `Partnership`, `Other`, `Borrowed Capital`), separate `Tax Liability`, `Download PDF` → `P1`. Excludes capital add/edit/withdraw | `built` |
| [ ] | `P1` | Shared PDF Preview & Mock Save/Share | `multi-branch-sync-mobile.md` §7 | Reusable full-screen preview from `13`, `19`, `28`, `31`, `44`; showroom, `Saddar`, period, page count, `As of` timestamp; mock Save picker (cancel/success/fail+retry), mock Share sheet; Demo preview disables Save & Share with explanation; incomplete/no-cache unavailable state | `built` |
| [ ] | `V1` | Final Verification & `mobile/README.md` | All R1 refs | Responsive matrix (`360`, `390×844`, `390×884`, `430`), large text (`1.3×`/`1.6×`), open keyboard, reduced motion, store-safe copy audit test, `mobile/README.md` (run steps, credentials, screen list, known diffs), clean `flutter analyze` + `flutter test` + debug APK / offline launch check | `built` |

---

## Excluded Reference Files (Later Releases — Out of Scope for R1)

| Reference File(s) | Reason Excluded from R1 |
| :--- | :--- |
| `07 · Accept Invitation.png` | Staff invitation flow — R1 is owner-only |
| `17 · Branch Overview.png`, `18_search.html` | Multi-branch overview & global search — R2/R3 |
| `21_add_edit_bike.html`, `22 · Stock Transfers.png`, `23 · Transfer Detail.png` | Stock writes & inter-branch transfers — R2/R3 |
| `24 · Sales.png`, `25.1`–`25.5` HTML, `25.6 · New Sale/Review.png` *(folder containing `Review.png`)*, `26 · Sale Detail & Invoice.png` | Sales list, New Sale wizard, and invoices — R3 |
| `28 · Collect Payment.png` *(sheet)*, `29 · Collection Receipt.png` | EMI collection sheet & receipts — R3 |
| `32`–`43`, `45`–`46` | Cash & day close, expenses, approvals, sync center, audit log, branch/staff/device/subscription admin, suppliers, tax edit & tax activity — R2/R3/R4 |
