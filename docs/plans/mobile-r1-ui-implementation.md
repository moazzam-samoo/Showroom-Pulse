# Showroom Pulse Android R1 UI — Implementation Plan

- **Target:** Standalone Android-first Flutter UI prototype in `mobile/` (`applicationId: com.showroompulse.mobile`)
- **Branch:** `feature/multi-branch-sync`
- **Sources of truth:** [mobile-r1-ui-master-prompt.md](../design/mobile-r1-ui-master-prompt.md) · [multi-branch-sync-mobile.md](multi-branch-sync-mobile.md#7-mobile-app) · [mobile-design-system.md](../design/mobile-design-system.md) · [showroom_pulse_mobile_design_system.md](../design/showroom_pulse_mobile_design_system.md)
- **Task tracker:** [mobile-r1-ui-tasks.md](mobile-r1-ui-tasks.md)

---

## 1. Overview, Boundaries & Mobile Checkpoint

### Scope Boundaries
- **UI-only R1 prototype:** No Firebase SDKs (`firebase_core`, `firebase_auth`, `cloud_firestore`), no HTTP/network calls, no `google_fonts` runtime downloads, no camera or biometric OS permissions, no real PDF generation or filesystem picker/share intents.
- **Repo boundaries:** Leave `lib/` (Windows app), `tools/` (License Manager & CLI), `firebase/`, and root files (`README.md`, `AGENTS.md`, `pubspec.yaml`) untouched.
- **Conventions:**
  - Every Dart file inside `mobile/` ends with `// Authored by: Moazzam Samoo`.
  - Strict TDD per screen: write failing widget test(s) → verify failure → implement screen → pass `flutter analyze` & `flutter test` → run on emulator/device or build debug APK → owner manual verification → commit single screen on `feature/multi-branch-sync`.
  - Store-safe copy: use **installment**, **contract**, **EMI**, **collection**, and **Borrowed Capital**; never **loan**, **credit** (as lending), **finance**, or any subscription prices / Pay buttons / external purchase links.

### Mobile Checkpoint & MFRI Assessment
- **Platform & Target:** Android-first phones (`360–430 dp` widths, base `390 × 844` / `390 × 884`, single-column layout below `600 dp`, comfortable padding at `≥ 800 dp`).
- **Framework:** Flutter `3.44.8` / Dart `3.12.2` (`sdk: '>=3.2.0 <4.0.0'`).
- **MFRI Score:** `(Platform Clarity 5 + Accessibility Readiness 5) − (Interaction Complexity 2 + Performance Risk 1 + Offline Dependence 1) = +6 (Safe)`.
- **Applied Principles:**
  1. Touch-first ergonomics: `≥ 48 × 48 dp` interactive targets, `56 dp` fields, primary CTAs docked above safe insets/keyboard.
  2. Smooth performance: `const` widgets, `ListView.builder` for dynamic lists with stable record UIDs, zero network asset/font stalls.
  3. Accessible clarity: `≥ 4.5:1` text contrast, tabular figures for PKR amounts, icon + text status badges (never color alone), full support for `MediaQuery.disableAnimations` and `textScaler`.
- **Avoided Anti-Patterns:** No `SingleChildScrollView` around unbounded lists, no gesture-only actions, no persisted passwords on disk, no business figures leaked behind App Lock, no R3 write buttons.

### Minimal Offline Dependencies (`mobile/pubspec.yaml`)
- `flutter` (SDK + Material Icons rounded outline icons)
- `showroom_domain: { path: ../packages/showroom_domain }`
- `dev_dependencies`: `flutter_test`, `flutter_lints: ^6.0.0`
- Bundled asset: `mobile/assets/app_logo.jpeg` (copied from `assets/app_logo.jpeg`, matching `tools/license_manager` — keeps exact navy/sky-blue mark without adding external SVG runtime dependencies).

---

## 2. Folder Structure of `mobile/`

```text
mobile/
  README.md                         # Run steps, sample credentials, R1 screen list, known differences
  pubspec.yaml
  analysis_options.yaml
  assets/
    app_logo.jpeg
  android/                          # applicationId "com.showroompulse.mobile", internet-free & permission-free in R1 UI
  lib/
    main.dart
    app.dart                        # MaterialApp, theme, lifecycle auto-lock observer, entry/shell routing
    core/
      theme/
        sp_colors.dart              # #FFFFFF, #0F172A, #E8EDF5, #E0F7FA, #06B6D4, #ECECEE, #474D5C, #E2E3E5, #6F747F
        sp_typography.dart          # Platform Roboto scale + tabularFigures helper
        sp_tokens.dart              # space/4..48, radius/8/12/16, heights (48/56/64), motion durations
        sp_theme.dart               # Material 3 white ThemeData (fixed brand palette)
      utils/
        sp_formatters.dart          # formatPkr(int paisa) -> "Rs 1,28,000", compact lakhs, dates, masked CNIC/phone
        sp_motion.dart              # Reduced-motion-aware transitions & durations
      widgets/
        sp_app_bar.dart             # Compact 56 dp white app bar with title, branch/sync subtitle, action slot
        sp_bottom_nav_shell.dart    # Home · Reports · More (IndexedStack + nested Navigators + cyan top bar)
        sp_demo_banner.dart         # Persistent "Demo · Nothing is saved" + Exit Demo button
        sp_status_banner.dart       # Offline / stale >1d / grace / expired / cloud-off / online-copy-deleted banners
        sp_kpi_card.dart            # #E8EDF5 pale navy & #E0F7FA cyan tint summary cards
        sp_list_row.dart            # Divider-separated white rows with >= 48 dp hit area
        sp_amount_text.dart         # Tabular PKR text with trailing alignment & Semantics label
        sp_filter_pills.dart        # Horizontal scrollable pill chips with #06B6D4 active dot
        sp_search_field.dart        # 56 dp search bar with clear button
        sp_labeled_field.dart       # Visible top label, 56 dp outlined field, inline error, password visibility toggle
        sp_buttons.dart             # SpPrimaryButton (#0F172A fill), SpSecondaryButton (white + outline), SpTextAction
        sp_pin_keypad.dart          # 3x4 keypad (#E8EDF5 digit keys, outlined biometric + backspace)
        sp_status_badge.dart        # Icon + text pill (Synced, Offline, Overdue, Due today, Active, Read-only, Demo)
        sp_state_view.dart          # Loading skeleton, empty, filtered no-results, offline no-cache, error+retry, deleted
        sp_confirm_dialog.dart      # White dialog over 32% navy scrim with explicit verb & cancel
        sp_bottom_sheet.dart        # White modal sheet (16 dp top corners)
        sp_bike_placeholder.dart    # Neutral rounded box + motorcycle outline icon (list thumb & detail hero)
        sp_initials_avatar.dart     # Circular #E8EDF5 avatar with customer initials
        sp_logo.dart                # Official Showroom Pulse logo with >= 8 dp clear space
        sp_sync_subtitle.dart       # Branch + sync status line + icon
        sp_debug_sheet.dart         # kDebugMode-only scenario & state switcher for manual QA
    data/
      models/
        bike_record.dart            # Mirrors CloudRecords 'bike' (maker, variant, ...Paisa, uid, branchId)
        customer_record.dart        # Mirrors 'customer' (maskedPhone, maskedCnic only)
        contract_record.dart        # Mirrors 'contract' + toContractSnapshot() adapter for showroom_domain
        payment_record.dart         # Mirrors 'payment'
        sale_record.dart            # Mirrors 'sale'
        expense_record.dart         # Mirrors 'expense'
        investment_record.dart      # Mirrors 'investment' + PoolSummary
        tax_record.dart             # Mirrors 'taxRecord' + 'taxRemittance'
        alert_record.dart           # Derived EMI alerts + system sync alert
        subscription_info.dart      # Mirrors Windows CloudPlanKind (8 states) + BillingPeriod + phonesUsed/Limit
        pdf_document_spec.dart      # Descriptor for the 5 R1 PDF preview types + snapshot metadata
      fixtures/
        fixture_clock.dart          # Fixed clock: 2026-12-10 16:12 (Asia/Karachi)
        fixture_ledger_builder.dart # Builds consistent bikes/pools/returns/tax using showroom_domain
        sample_fixtures.dart        # Sample Motors (owner) & Showroom Pulse Demo (demo) + auth/pairing fixtures
    state/
      app_scenarios.dart            # Connectivity, freshness, cloud plan, startup & failure simulation enums
      workspace_session_state.dart  # Isolated session data, read alerts, tab & filter/scroll state, cache MB
      mock_app_controller.dart      # ChangeNotifier for auth, pairing, lock, demo/owner isolation, refresh, PDF sim
      app_state_scope.dart          # InheritedNotifier exposing MockAppController
    features/
      entry/                        # 01 Splash, 02 Welcome, 03 Pairing, 04 Demo sheet, 05 Sign In, 06 Recovery,
                                    # 08 Choose Workspace, 09 Device Access, 10 App Lock (unlock + setup/settings)
      home/                         # 11 Owner Home
      alerts/                       # 12 Alerts
      reports/                      # 13 Reports + custom accessible SalesBarChart + tabular toggle
      more/                         # 14 More
      settings/                     # 15 Settings + 16 Account & Privacy (public & authorized)
      stock/                        # 19 Stock + 20 Bike Detail
      installments/                 # 27 Installments + 28 Contract Detail
      customers/                    # 30 Customers + 31 Customer Profile
      investment/                   # 44 Investment & Capital
      pdf_preview/                  # P1 Shared PDF Preview + mock Save picker + mock Share sheet
  test/
    helpers/
      pump_app.dart                 # Wraps screen/app with AppStateScope, viewports, textScaler, disableAnimations
    core/
      formatters_test.dart
      fixtures_consistency_test.dart # Asserts exact paisa parity across Home/Reports/Stock/Contracts/Investment/Tax
      store_safe_copy_test.dart     # Asserts zero banned words ("loan", "credit", "finance") & zero prices
    features/
      entry/                        # One test file per screen: 01, 02, 03, 04, 05, 06, 08, 09, 10
      home/owner_home_test.dart
      alerts/alerts_test.dart
      reports/reports_test.dart
      more/more_test.dart
      settings/settings_test.dart
      settings/account_privacy_test.dart
      stock/stock_test.dart
      stock/bike_detail_test.dart
      installments/installments_test.dart
      installments/contract_detail_test.dart
      customers/customers_test.dart
      customers/customer_profile_test.dart
      investment/investment_test.dart
      pdf_preview/pdf_preview_test.dart
    flows/
      r1_journeys_test.dart         # End-to-end Demo, Owner Sign-In, Pairing, Tab/Filter preservation, 5 PDF entries
```

---

## 3. Visual Tokens, Shared Widgets & Motion

### Palette & Surfaces (Reconciled PNGs + Design Systems)
| Token | Value | Usage |
|---|---|---|
| `canvas` / `surface-control` | `#FFFFFF` | Screen background, Android system bars, bottom nav, inputs, dialogs, sheets, secondary buttons |
| `primary` / `text-primary` | `#0F172A` | Primary text, icons, primary filled buttons (`on-primary: #FFFFFF`), focus border (`2 dp`) |
| `surface-card` | `#E8EDF5` | Standard KPI/summary/info cards and PIN keypad digit tiles |
| `surface-kpi-cyan` | `#E0F7FA` | Sparing emphasis cards (selected workspace `08`, Available Cash `11`, Total Invested `44`) |
| `surface-selected` | `#ECECEE` | Pressed or selected surface state |
| `accent-selected` | `#06B6D4` | Bottom nav active indicator bar, active filter dot, active `Now` chart bar, splash progress, unread dot |
| `text-secondary` | `#474D5C` | Flattened 76% navy for metadata, timestamps, subtitles (`> 4.5:1` contrast on white & `#E8EDF5`) |
| `border-subtle` | `#E2E3E5` | Flattened 12% navy hairline dividers and subtle card strokes |
| `border-control` | `#6F747F` | Flattened 60% navy input fields, search bars, secondary button outlines |
| `overlay-scrim` | `#0F172A` @ 32% | Modal bottom sheet and dialog backdrop |

- **Strict bans:** Zero gradients, zero `backdrop-blur`, zero multicolored status badges, zero decorative pulsing dots, and zero count-up money animations.

### Typography, Sizing & Motion
- **Font:** Platform Roboto (`FontFeature.tabularFigures()` on all PKR amounts, dates, and counts).
- **Type Scale:**
  - `display-lg`: `28 / 34 sp`, `w700`, `letterSpacing: -0.25`
  - `headline-lg` (page title & key amount): `24 / 30 sp`, `w700`, `letterSpacing: -0.15`
  - `headline-md` (section): `18 / 24 sp`, `w600`, `letterSpacing: 0`
  - `label-lg` (label & action): `16 / 22 sp`, `w600` (`w500–w600`), `letterSpacing: 0`
  - `body-md`: `14 / 20 sp`, `w400`, `letterSpacing: 0`
  - `body-strong`: `14 / 20 sp`, `w600`, `letterSpacing: 0`
  - `label-sm` (supporting & nav): `12 / 16 sp`, `w500` (`w400–w500`), `letterSpacing: 0.1`
- **Spacing & Radii:** `4 / 8 / 12 / 16 / 24 / 32 / 48 dp`; page gutters & card padding `16 dp`; section spacing `24 dp`; radii `8 dp` (buttons/fields), `12 dp` (cards), `16 dp` (dialogs/sheets), `9999 dp` (`rounded.full` for status pills, filter chips, and navigation indicators); touch targets `≥ 48 × 48 dp`, field height `56 dp`, app bar `56 dp`, bottom nav `64 dp + bottom safe inset`.
- **PKR Formatting:** `Rs 1,28,000` (no dot after `Rs`, South Asian lakh/crore grouping from `int` paisa; shows `.XX` only if `paisa % 100 != 0`).
- **Motion:**
  - `reveal`: `160 ms`, `Cubic(0.2, 0, 0, 1)`
  - `push`: `220 ms`, `Cubic(0.2, 0, 0, 1)`
  - `step`: `200 ms`, `Cubic(0.4, 0, 0.2, 1)`
  - `sheet`: `240 ms`, `Cubic(0.2, 0, 0, 1)`
  - `update`: `140 ms`, `Curves.easeOut`
  - `confirm`: `180 ms`, `Curves.easeOut`
  - `press`: `100 ms`, `Curves.easeOut`
  - When `MediaQuery.disableAnimationsOf(context)` is true, collapse transitions to instant or `≤ 100 ms` fade with no sliding/scaling and static loading placeholders.

### Shared Widget Contracts (`core/widgets/`)
Every interactive widget explicitly implements **Default, Pressed, Focused, Disabled, Loading, Selected, Error** (where applicable) and wraps icon-only buttons / composite rows with clear `Semantics` labels:
- `SpPrimaryButton`: `#0F172A` fill, `#FFFFFF` label, `48 dp` min height, `8 dp` radius; preserves dimensions with inline progress indicator during loading.
- `SpSecondaryButton`: `#FFFFFF` fill, `1–1.5 dp` `#0F172A` outline, `#0F172A` label.
- `SpLabeledField`: top label, `56 dp` height (expands cleanly with large text), `2 dp` focus border, inline error text below field, retains typed text across retries.
- `SpFilterPills`: horizontal scrollable chips (`≥ 48 dp` touch height) with `#06B6D4` indicator dot + bold `#0F172A` label when selected.
- `SpStatusBadge`: icon + text pill (`Synced`, `Offline`, `Read-only`, `Overdue`, `Due today`, `Active`, `Completed`, `Demo`), never color alone.
- `SpStateView`: unified handlers for loading skeleton, empty list, filtered "No results" (with `Clear filters`), offline without snapshot, Cloud deleted guidance, and error + `Retry`.

---

## 4. Mock State Controller (`MockAppController`)

Plain `ChangeNotifier` exposed via `AppStateScope` (`InheritedNotifier`), keeping everything in memory (zero disk persistence of credentials or real data):
- **Session isolation:**
  - `SessionMode { signedOut, owner, demo }`.
  - Maintains two independent `WorkspaceSessionState` instances (`_ownerSession` and `_demoSession`). `startDemo()` initializes a fresh Demo snapshot (`Showroom Pulse Demo · Saddar`); `exitDemo()` resets Demo state and navigates to Welcome without affecting `_ownerSession`.
- **Auth & Pairing State:**
  - `StartupScenario { firstLaunch, returningLocked, pendingDevice, startupError }`.
  - `PairingStatus { idle, waiting, approved, denied, revoked }`, `pendingPhoneName`, `usedPairingCodes` (in-memory single-use enforcement).
  - Password recovery state (`lastRecoveryEmail`, mock resend counter).
- **App Lock & Lifecycle:**
  - `isPinConfigured`, `isLocked`, in-memory `pin` (default `'1234'` for returning owner fixture), `biometricsEnabled`, `autoLockEnabled`, `pinError`, `lastAuthorizedRoute`.
  - `App` implements `WidgetsBindingObserver`: moving an unlocked owner session from `paused` → `resumed` with `autoLockEnabled == true` sets `isLocked = true` and renders `AppLockScreen` over the shell so no business amounts, documents, or PDF previews appear in the tree until unlocked.
- **Sync, Freshness & Subscription Scenarios:**
  - `SyncScenario { synced, offlineCached, offlineNoCache, staleOverOneDay, cloudTurnedOff, onlineCopyDeleted, loading, errorRetry }`.
  - `CloudPlanKind` (all 8 Windows states matching `lib/app/features/cloud/domain/cloud_subscription.dart`): `trial`, `trialEnding`, `unpaid`, `paymentPending`, `active`, `grace`, `expired`, `deleted`.
- **Per-Tab Filter, Search & Scroll Preservation:**
  - `WorkspaceSessionState` stores `activeTabIndex`, `stockQuery`, `stockStatusFilter`, `stockConditionFilter`, `installmentFilter`, `customersQuery`, `reportsRange`, `reportsTabularMode`, `readAlertIds`, `dueEmiAlertsEnabled`, `cachedDocsMb` (`12.4 MB` owner / `4.2 MB` demo), `deletionRequestState`, and `lastUpdated`.
- **Mock Actions:**
  - `pullToRefresh()`: simulates brief refresh and updates timestamp (`Updated from PC · Preview refreshed`) without faking live remote sync when offline/deleted/cloud-off.
  - `saveMockPdf(location)` / `simulatePdfSaveFailure` / `simulateDeletionFailure`: drive mock Save picker (cancel / success / failed + retry) and deletion retry states.
  - `SpDebugSheet` (`kDebugMode` only): accessible from More (and a small debug button on Welcome/Splash in debug builds) to switch scenarios, subscription states, startup routes, and mock failures during manual testing.

---

## 5. Deterministic Fixtures (Fixed Clock: `10 Dec 2026, 4:12 pm`)

All amounts are stored as **integer paisa** (`100 paisa = Rs 1`) and derived consistently across Home, Reports, Stock, Installments, Customers, Investment, Alerts, and PDF previews.

### Workspaces, Credentials & Pairing Fixtures
- **Owner Workspace:** `Sample Motors` · Branch: `Saddar` (`br-saddar-01`, code `SDR`)
  - Happy path sign-in: `owner@samplemotors.example.test` / `DemoPass123!` → skips `08` → `10` (setup if no PIN yet, or unlock) → `11`.
  - Unassigned workspace: `unassigned@samplemotors.example.test` / `DemoPass123!` → `08` (no assigned showroom / `Not connected yet` → `03`).
  - Pending device approval: `pending@samplemotors.example.test` / `DemoPass123!` → `09` (Waiting for PC to Allow).
  - Connection unavailable: `offline@samplemotors.example.test` / any valid password (≥ 8 chars) → inline connection error.
- **Demo Workspace:** `Showroom Pulse Demo` · Branch: `Saddar` · `demo@showroompulse.example.test` (entered via `04` sheet).
- **Pairing Codes (6 digits, valid 10 min, single-use; QR payload `showroompulse://pair?code=482910`):**
  - `482910` → valid → `09` Waiting → `Check status` → Approved → `10`
  - `111222` → expired code error
  - `222333` → already used code error
  - `333444` → phone limit reached (`"All phones on your plan are in use. Remove one on the PC."`)
  - `444555` → `09` Waiting → `Check status` → Denied (`"The PC denied this phone"`)
  - Any other 6-digit code → invalid/unknown code error
- **Default Returning PIN:** `1234` · **Default Phone Name:** `Owner Phone (Android)`.

### Customers (7 Synthetic Records — Masked Identifiers Only)
| ID | Name | Initials | Masked Phone | Masked CNIC | Linked Activity |
|---|---|---|---|---|---|
| `cust-ali` | Ali Demo | `AD` | `0300-••••-4821` | `41304-•••••••-1` | `#SP-409` active installment |
| `cust-sara` | Sara Demo | `SD` | `0321-••••-9104` | `41304-•••••••-2` | `#SP-392` overdue installment |
| `cust-bilal` | Bilal Demo | `BD` | `0333-••••-6510` | `41304-•••••••-3` | `#SP-401` active installment |
| `cust-hina` | Hina Demo | `HD` | `0345-••••-2087` | `41304-•••••••-4` | `#SP-412` cash + `#SP-350` completed |
| `cust-usman` | Usman Demo | `UD` | `0312-••••-7743` | `41304-•••••••-5` | `#SP-413` cash + `#SP-405` cash |
| `cust-zainab` | Zainab Demo | `ZD` | `0301-••••-3398` | `41304-•••••••-6` | `#SP-398` active installment |
| `cust-kamran` | Kamran Demo | `KD` | `0315-••••-9902` | `41304-•••••••-7` | `#SP-395` overdue installment |

### Stock & Contracts (14 Bikes: 5 Available, 5 Installment, 4 Sold)

**Available Stock (5 bikes — Cost `Rs 11,00,000`, Asking `Rs 12,39,900`):**
| ID | Maker & Variant | Year | Condition | Engine / Chassis | Cost (PKR) | Asking (PKR) | Papers Summary |
|---|---|---|---|---|---:|---:|---|
| `bike-01` | Honda CG125 | 2026 | New | `ENG-48291-PK` / `CHS-993021-A` | `Rs 88,000` | `Rs 1,00,000` | Unregistered · Ready |
| `bike-02` | Honda CD70 | 2026 | New | `ENG-77104-PK` / `CHS-882410-B` | `Rs 1,42,000` | `Rs 1,57,900` | Unregistered · Ready |
| `bike-03` | Honda CG125 SE | 2025 | Used | `ENG-31098-PK` / `CHS-774129-C` | `Rs 2,15,000` | `Rs 2,45,000` | Registered (`KMN-4821`) · Smart card on PC |
| `bike-04` | Suzuki GD110S | 2026 | New | `ENG-55219-PK` / `CHS-663201-D` | `Rs 3,15,000` | `Rs 3,52,000` | Unregistered · Dealer papers due 15 Dec |
| `bike-05` | Yamaha YBR125G | 2024 | Used | `ENG-19402-PK` / `CHS-551890-E` | `Rs 3,40,000` | `Rs 3,85,000` | Registered (`KLP-9034`) · File ready |

**Active Installment Contracts (5 bikes — Cost `Rs 6,08,000`, Paid Tax-Excl `Rs 3,36,000`, Verified Remaining `Rs 4,40,000`):**
| Contract | Customer & Bike | Contract Date | First Due | Terms (Cash + Markup = Total; Tax; Down) | Paid / Months | Remaining & Next Due | Bucket (`10 Dec 2026`) |
|---|---|---|---|---|---:|---|---|
| `#SP-409` | Ali Demo · Honda CG125 (`bike-06`, New, cost `88,000`) | `10 Nov 2026` | `10 Dec 2026` | `1,00,000 + 10,000 = 1,10,000`; Tax `18,000` (Gross `1,28,000`); Down `20,000` (+Tax = `38,000` upfront) | `20,000` (`0 / 6` EMIs) | `Rs 90,000` (`6 × Rs 15,000`) · `10 Dec 2026` | `Today` (`active`) |
| `#SP-392` | Sara Demo · Honda CD70 (`bike-07`, New, cost `85,000`) | `08 Aug 2026` | `08 Sep 2026` | `1,00,000 + 10,000 = 1,10,000`; Tax `18,000`; Down `20,000` | `65,000` (`3 / 6` EMIs) | `Rs 45,000` (`3 × Rs 15,000`) · `08 Dec 2026` | `Overdue` 2d (`overdue`) |
| `#SP-401` | Bilal Demo · Suzuki GD110S (`bike-08`, New, cost `1,60,000`) | `14 Oct 2026` | `14 Nov 2026` | `1,80,000 + 20,000 = 2,00,000`; Tax `32,400`; Down `50,000` | `75,000` (`1 / 6` EMIs) | `Rs 1,25,000` (`5 × Rs 25,000`) · `14 Dec 2026` | `This Week` (`partiallyPaid`) |
| `#SP-398` | Zainab Demo · Honda CG125 SE (`bike-09`, Used, cost `1,55,000`) | `22 Sep 2026` | `22 Oct 2026` | `1,75,000 + 25,000 = 2,00,000`; Tax `0`; Down `60,000` | `1,00,000` (`2 / 7` EMIs) | `Rs 1,00,000` (`5 × Rs 20,000`) · `22 Dec 2026` | `All` (`partiallyPaid`) |
| `#SP-395` | Kamran Demo · Honda CD70 Dream (`bike-10`, New, cost `1,20,000`) | `06 Sep 2026` | `06 Oct 2026` | `1,40,000 + 16,000 = 1,56,000`; Tax `25,200`; Down `36,000` | `76,000` (`2 / 6` EMIs) | `Rs 80,000` (`4 × Rs 20,000`) · `06 Dec 2026` | `Overdue` 4d (`overdue`) |

**Sold Bikes (4 bikes — Cost `Rs 6,15,000`, Returns `Rs 7,15,000`, Profit `Rs 1,00,000`):**
| Sale / Ref | Customer & Bike | Date | Type | Cost (PKR) | Sale / Paid (PKR) | Tax (PKR) | Profit (PKR) |
|---|---|---|---|---:|---:|---:|---:|
| `#SP-412` | Hina Demo · Honda CD70 (`bike-11`, New) | `10 Dec 2026` | Cash | `1,02,000` | `1,18,000` | `21,240` | `16,000` |
| `#SP-413` | Usman Demo · Suzuki GS150 (`bike-12`, New) | `10 Dec 2026` | Cash | `1,68,000` | `1,92,000` | `34,560` | `24,000` |
| `#SP-405` | Usman Demo · Honda Pridor (`bike-13`, Used) | `04 Dec 2026` | Cash | `1,45,000` | `1,65,000` | `0` | `20,000` |
| `#SP-350` | Hina Demo · Yamaha YBR125 (`bike-14`, Used) | `25 May → 02 Dec 2026` | Completed Inst. | `2,00,000` | `2,40,000` (`60k + 6×30k`) | `0` | `40,000` |

### Exact Cross-Screen Reconciliation Totals
- **Today's Sales (`10 Dec 2026`):** `Rs 3,10,000` (`2` cash bikes: `#SP-412` + `#SP-413`).
- **This Month (`01–10 Dec 2026`):** Cash sales `Rs 4,75,000` (`3` bikes); Gross Profit (cash profits + completed installment `#SP-350` profit, matching Windows Reports rule) = `Rs 1,00,000`; Dec expenses (`Rent Rs 35,000` + `Utilities Rs 12,000`) = `Rs 47,000`; **Net Profit = `Rs 53,000`**.
- **Due EMIs (`Today` + `Overdue`):** `3 due` (`Ali Rs 15,000` + `Sara Rs 15,000` + `Kamran Rs 20,000` = **`Rs 50,000`**). Filter counts: `Today (1)`, `Overdue (2)`, `This Week (2)` (`Ali` + `Bilal`), `All (5)`.
- **Capital Pools (`FixtureLedgerBuilder` via `CapitalPools.split`):**
  - Injected: Personal `Rs 15,00,000`, Partnership `Rs 8,00,000`, Other `Rs 2,00,000`, Borrowed Capital `Rs 4,00,000` → **Total Invested = `Rs 29,00,000`**.
  - Allocated to 14 bikes at cost = `Rs 23,23,000`; Returns = `Rs 10,51,000` (`3,36,000` active installments + `7,15,000` sold); All-time Expenses withdrawn = `Rs 55,000` (`47,000` Dec + `8,000` Nov).
  - **Available Cash:** `29,00,000 − 55,000 − 23,23,000 + 10,51,000 = Rs 15,73,000` (identical on Home `11` and Investment `44`).
- **Tax Liability (separate from profit & capital):**
  - 6 new-bike tax receipts = `Rs 1,49,400` (`18,000 + 18,000 + 32,400 + 25,200 + 21,240 + 34,560`); gross includes 1 cancelled `#TAX-007` (`Rs 18,000`, `03 Dec 2026`) netted to `Rs 1,49,400`.
  - Remittance (`30 Nov 2026`, `CPR-2026-11-009`) = `Rs 40,000` → **Net Tax Liability = `Rs 1,09,400`**.
  - Dec period tax collected = `Rs 55,800` (`21,240 + 34,560`).
- **Reports Bar Buckets:** Each range (`Today`, `This Week`, `This Month`, `All Time`) produces 4 chronological bar buckets summing exactly to that range's `Total sales`, plus a toggleable tabular breakdown.
- **Alerts (`12`):** 3 unread today (`Due EMI · Ali Demo Rs 15,000`, `Overdue EMI · Sara Demo Rs 15,000`, `Overdue EMI · Kamran Demo Rs 20,000`) + 1 earlier resolved (`Daily backup & Cloud sync completed · 09 Dec 2026`).
- **8 `CloudPlanKind` Presets (`15` Settings & `11` Banners):** `trial`, `trialEnding`, `unpaid`, `paymentPending`, `active` (default: `Max · 6 Months`, paid until `10 Jun 2027`, `182 days left`, phones `1 / 5`), `grace` (14-day window), `expired`, `deleted`. All renewal messages read **`Renew on your Windows PC: Settings → Cloud`** with zero prices or Pay buttons.

---

## 6. How `packages/showroom_domain` Is Used

| Domain Class / Function | How Mobile R1 Uses It | Notes / Adapter Detail |
|---|---|---|
| `InstallmentCalculator.calculate` | Verifies fixture installment plans (`monthlyEMI`, `lastInstallment`, `grandTotal`) | Converts integer paisa inputs to `double` rupees (`/ 100.0`) inside `FixtureLedgerBuilder`. |
| `ContractSnapshot` (`implements ContractTerms`) | Exposed via `ContractRecord.toContractSnapshot()` | Adapter converts `...Paisa` ints to `double` rupees for schedule calls. |
| `InstallmentSchedule` (`dueDateFor`, `remainingInstallments`, `coveredInstallments`, `nextDueDate`, `amountDueBy`, `statusFor`) | Drives due dates, `EMI N of M`, overdue detection, `Today`/`Overdue`/`This Week`/`All` filtering, and full schedule rows on `28` + `P1` | Single source of truth matching Windows & server exactly. |
| `CapitalPools.order` & `CapitalPools.split` | Allocates every bike purchase cost & expense withdrawal across `personalCapital → partnership → other → loan` in `FixtureLedgerBuilder` | Reconciles rounded paisa remainder to last touched pool so `Available Cash` is exact to the paisa. |
| `TaxCalculator.quote`, `TaxSetupData`, `TaxRuleData`, `VerifiedTaxBase` | Computes native integer-paisa GST breakdown on new-bike fixtures | Because `registeredStrn` (13 digits) + `federal: true` + `installment: true` triggers `TaxCalculator.requiresBase == true`, installment fixture quotes supply `VerifiedTaxBase(paisa: cashPricePaisa, reference: 'FBR-SAMPLE-...')`. |
| `BillingPeriod` (`monthly`, `sixMonths`, `yearly`) | Formats `planLabel` (`Max · 6 Months`) in `SubscriptionInfo` | `CloudBilling` pricing/quote methods are deliberately **unused** on mobile (Play policy: no prices on phone). |
| Enums (`ContractStatusEnum`, `MarkupType`, `InvestmentCategoryEnum`, `TaxPriceMode`, `TaxScope`) | Used directly across models and UI badges | Never duplicated in `mobile/`. |
| `Bike.model` vs `Bike.brand` note | `CloudRecords` already maps `model → maker` and `brand → variant` | Mobile models use clean `maker` / `variant` names matching synced cloud JSON. |

---

## 7. Navigation Architecture & Route Map

- **Entry Stack (`Navigator` at root):** `/splash` (`01`), `/welcome` (`02`), `/pairing` (`03`), `/sign-in` (`05`), `/recovery` (`06`), `/workspace` (`08`), `/device-access` (`09`), `/app-lock` (`10` unlock), `/app-lock-setup` (`10` setup/settings), `/privacy-public` (`16` public-only).
- **Modal Sheets (`showModalBottomSheet`, `radius/16`, `240 ms` motion, 32% navy scrim):** `04 Demo Mode`, Reports range picker, Mock PDF Save location picker, Mock PDF Share sheet, `kDebugMode` Preview Scenarios sheet.
- **Authorized 3-Tab Shell (`SpBottomNavShell` — `Home · Reports · More`):**
  - Uses `IndexedStack` with **3 nested `Navigator`s** (one `GlobalKey<NavigatorState>` per tab) + `PopScope`.
  - System back pops inner detail routes first (`20 → 19`, `28 → 27`, `31 → 30`, `28 → 12`), preserving each tab's `ScrollController` offset, search text, and filter chips; pressing back at a non-Home tab root switches to `Home`.
- **App Lock Overlay Guard:** When `SessionMode.owner && controller.isLocked`, `AppLockScreen` (`10`) renders above the shell so no business KPIs, records, or PDF previews exist in the obscured widget tree.
- **Shared PDF Preview (`P1`):** Pushed on the root `Navigator` from `13`, `19`, `28`, `31`, or `44` (carries the persistent Demo banner when `SessionMode.demo`).

---

## 8. Shared PDF Preview (`P1`) Design

| Entry Screen | Sample Document Content | Snapshot & Filter Parity |
|---|---|---|
| `13 Reports` | Selected section (`Sales & Profit`, `Outstanding EMIs`, `Stock Valuation`, or `Tax Summary`) | Uses active date range (`Today` / `This Week` / `This Month` / `All Time`) |
| `19 Stock` | Filtered stock list (maker/variant, condition, engine, asking & cost) | Uses active search query + status + condition pills |
| `28 Contract Detail` | Individual installment statement (terms, paid history, verified balance, full schedule) | Exact contract `#SP-409` etc. |
| `31 Customer Profile` | Masked customer statement (masked phone/CNIC, cash & installment transactions, balances) | Omits CNIC/witness photos |
| `44 Investment & Capital` | Capital summary (invested, allocated, returned, available), 4 pools, separate tax liability | Matches `44` figures to the paisa |

- **Header Metadata:** Document title, showroom (`Sample Motors` / `Showroom Pulse Demo`), branch (`Saddar`), applicable period, page count, and **`As of 10 Dec 2026, 4:12 pm`** for cached snapshots.
- **Owner Actions:**
  - `Save PDF` → mock location picker (`Downloads/ShowroomPulse`, `Documents`, `SD Card`) → Cancel / Simulated Success (`Preview: PDF saved to … (simulated)` + mock `Open` toast) / Simulated Failure (`Try again`). Filename preview excludes CNICs/phones (e.g. `sample-motors-saddar-stock-2026-12-10.pdf`).
  - `Share` → local mock share sheet (WhatsApp, Email, Drive tiles — sends nothing) returning cleanly to preview on dismiss.
- **Demo Mode & Error Variants:** Demo preview shows persistent Demo banner + sample watermark chip and disables `Save PDF` / `Share` with `"Disabled in Demo mode"` explanation. Offline no-cache or incomplete snapshot renders an explicit sync-required unavailable state with `Retry`.

---

## 9. Deliberate Differences from Reference Images & Why

| Screen / Area | What the PNG Reference Shows | What R1 Builds Instead & Why |
|---|---|---|
| Button & card tokens | `mobile-design-system.md` v2.0 specifies white outlined primary buttons (`#F1F1F2` cards); `showroom_pulse_mobile_design_system.md` confirms `#0F172A` filled primary buttons & `#E8EDF5` `surface-card` (matching PNGs), though its line 111 prose says `#F1F1F2`, its `@components/*.html` sticker sheets are absent, and line 166 mentions R3 verbs (`Post Sale`, `Record Collection`) | Follow `#0F172A` primary fill + `#E8EDF5` `surface-card` per PNGs, master prompt, and `showroom_pulse_mobile_design_system.md` YAML; use design systems for exact flattened tokens (`#ECECEE`, `#474D5C`, `#E2E3E5`, `#6F747F`), `letterSpacing`, `9999 dp` pills, `Cubic(...)` curves, spacing (`16 dp`), targets (`48 dp`), and reduced motion; omit R3 write verbs |
| PKR prefix | Windows uses `Rs. 1,28,000`; PNGs use `Rs 1,28,000` | Use `Rs ` (no dot) across mobile, with South Asian lakh grouping from integer paisa |
| Illustrative numbers | PNGs contain unlinked sample numbers (`Rs 3,10,000`, `14`, `22`, `Rs 12,40,000`, `Rs 14,80,000`, `Rs 35,00,000`) | Compute every KPI, count, and total dynamically from the deterministic linked fixtures so all screens & PDFs reconcile to the paisa |
| Bike & CNIC photos | `19 · Stock` and `20 · Bike Detail` show bike photos | R1 does not sync photos — replace every bike image with the neutral motorcycle-icon placeholder and keep customer avatars as initials |
| `03 Enter Pairing Code` | PNG omits a Phone name field | Add editable prefilled **Phone name** field (shown on PC Allow/Deny), 10-min single-use note, and simulated `Scan QR` (`showroompulse://pair?code=482910`) |
| `05 Sign In` | PNG says `Cloud owner & staff sign-in`, uses `owner@showroompulse.pk`, and has a compact left-aligned `44 dp` brand row | Use centered larger `84 dp` logo + `Sign in to Showroom Pulse` heading (per owner feedback), owner-only copy (`Cloud owner sign-in`), and `owner@samplemotors.example.test` |
| `06 Password Recovery` | PNG shows `owner@almadinamotors.pk` and `Staff & Roles` help | Replace with `owner@samplemotors.example.test` and owner Windows PC account guidance (`Settings → Cloud`) |
| `08 Choose Workspace` | PNG shows 2 workspaces (`Al-Madina Motors` 2 branches + `Pak Bikes Karachi` Manager) | Single showroom (`Sample Motors`, `Saddar · Owner`), auto-skipped on normal sign-in, plus unassigned/no-cache/revoked/Not-connected-yet states |
| `09 Device Access` & `10 App Lock` | `09` PNG shows an App Lock PIN/biometrics setup screen | Repurpose `09` (keeping its card + icon badge + bottom CTA style) for device pairing approval (`Waiting for the PC to Allow`, `Check status`, denied, revoked); carry `09`'s PIN boxes + biometric/auto-lock toggles into **`10 App Lock`'s setup/settings variant** |
| `11 Owner Home` | PNG shows `Synced · 10:24 AM` and shortcut `Contracts` | Show `Updated from PC · 10 Dec, 4:12 pm` and shortcut `Installments` (matching master prompt), plus stale/offline/Cloud-off/deleted states & Demo banner |
| `13 Reports` | PNG omits `Download PDF` button and data table toggle | Add both `Download PDF` → `P1` and an accessible tabular breakdown toggle for chart data |
| `15 Settings` | PNG has minimal `Cloud Active` card and older wording `Renew from your showroom's Windows app` | Show Windows Cloud parity (`Max · 6 Months` badge, paid/free until + days left, `1 / 5` phones, all 8 `CloudPlanKind` states) and `Renew on your Windows PC: Settings → Cloud` (zero prices/Pay links) |
| `16 Account & Privacy` | PNG mentions `offline invoices, receipts` | Adjust to `offline report previews and statement caches` (no R3 invoices in R1) and add public-only Policy view from Welcome |
| `19 Stock` | PNG has `+ Add Bike`, `In Transit (2)` filter, `Saddar → Latifabad` row (missing glyph), and bike photos | Read-only R1: remove `+ Add Bike`, `In Transit`, and multi-branch row; header action is `Download PDF`; add `Available`/`Installment`/`Sold` & `New`/`Used` filters; neutral bike placeholders |
| `20 Bike Detail` | PNG has bike photo and bottom `Transfer` + `Sell Bike` buttons | Neutral bike placeholder (`Photos not synced in R1`) and zero write buttons |
| `27 Installments` | PNG has `Collect` button on each contract card | Remove `Collect` button; card displays status badge + chevron and opens `28` |
| `28 Contract Detail` | PNG shows 3 of 6 EMIs and `Collect Payment · Rs 15,000` CTA | Render **full** 6-EMI schedule, customer/bike links, payment history & terms; replace bottom CTA with `Download PDF`. `28 · Collect Payment.png` sheet is excluded |
| `31 Customer Profile` | PNG has active-looking `CNIC & Sale Agreement` row and omits `Download PDF` | Replace CNIC row with clear unavailable PC-guidance card (`Not synced in R1 · View on Windows PC`), keep simulated `Call` preview feedback, add `Download PDF` |
| `44 Investment & Capital` | PNG shows 3 pools (missing `Other`) and omits `Download PDF` | Render all 4 `CapitalPools.order` pools (`Personal`, `Partnership`, `Other`, `Borrowed Capital`), keep `Tax Liability` separate, add `Download PDF` |
| `Mobile App UI/25.6 · New Sale` | Master prompt notes extensionless file | Repo inspection confirms it is a folder containing `Review.png` (later release; untouched) |

---

## 10. Test Plan Per Screen

Every screen test uses `test/helpers/pump_app.dart` (`AppStateScope` + configurable `Size`, `textScaler`, `viewInsets`, `disableAnimations`):

| Test Suite | Key Assertions |
|---|---|
| `core/formatters_test.dart` | PKR lakh/crore grouping from paisa (`12800000` → `Rs 1,28,000`), negative/zero/non-zero paisa, masked CNIC/phone formatting, dates |
| `core/fixtures_consistency_test.dart` | Cross-screen totals reconcile to the paisa (`Available Cash = Rs 15,73,000`, `Tax Liability = Rs 1,09,400`, `showroom_domain` schedule & tax quotes) |
| `core/store_safe_copy_test.dart` | Scans `mobile/lib/` string literals to guard against `"loan"`, `"credit"` (lending), `"finance"`, and currency amounts in Settings subscription copy |
| `entry/01..10` tests | All entry routes, form validation, password toggle, mock errors/offline/limit/expired/used/denied/revoked states, PIN setup/confirm/wrong/forgot/auto-lock hiding business data |
| `home/owner_home_test.dart` | Computed KPIs, `Updated from PC`, Demo banner, pull-to-refresh, stale >1d / offline cached / offline no-cache / Cloud off / online copy deleted / grace banners |
| `alerts/alerts_test.dart` | Date groups, unread count, `Mark all read`, individual seen/unseen toggle, EMI tap → `28`, back preserves list, empty state |
| `reports/reports_test.dart` | Range switch updates Sales/Profit/Tax/Chart values, chart ↔ table toggle, `Download PDF` passes selected range/report to `P1` |
| `more/more_test.dart` | All 6 authorized links (`19`, `27`, `30`, `44`, `15`, `16`), `Owner · R1` identity, `Exit Demo` resets Demo and returns to `02` |
| `settings/settings_test.dart` | All 8 `CloudPlanKind` states, `1 / 5` phones, `Renew on your Windows PC: Settings → Cloud`, zero prices/Pay buttons, Due EMI toggle, confirmed Sign Out → `02` |
| `settings/account_privacy_test.dart` | Public Policy mode vs authorized mode, Clear cache confirm + updated MB, deletion confirm + failure/retry + preserved business data |
| `stock/stock_test.dart` & `bike_detail_test.dart` | Search (maker/variant/engine/chassis), status & condition filters, neutral placeholders, no `Add Bike`/`In Transit`/`Transfer`/`Sell Bike`, back preserves filters & scroll |
| `installments/installments_test.dart` & `contract_detail_test.dart` | Filter pills + counts (`Today`/`Overdue`/`This Week`/`All`), no `Collect` buttons, full 6-EMI schedule on `#SP-409`, customer/bike links, `Download PDF` → `P1` |
| `customers/customers_test.dart` & `customer_profile_test.dart` | Masked search, initials avatars, no-results state, simulated `Call` feedback, unavailable CNIC PC guidance, links to `28`/`20`, `Download PDF` → `P1` |
| `investment/investment_test.dart` | Exact invested/allocated/returned/available figures, all 4 pools + separate `Tax Liability`, no write actions, `Download PDF` → `P1` |
| `pdf_preview/pdf_preview_test.dart` | Launched from all 5 entry screens, `As of` stamp, mock Save cancel/success/fail+retry, mock Share dismiss, Demo disables Save & Share, no-cache unavailable state |
| `flows/r1_journeys_test.dart` | Full end-to-end journeys (Demo, Owner Sign-In, Pairing `482910`, Tab/Back/Scroll preservation, `360`/`390×844`/`430` widths, `1.5×` text scale, open keyboard, `disableAnimations: true`) |

---

## 11. Android Environment Readiness (Observed 2026-12-07)

Checked via `flutter doctor` and `flutter emulators`:
- **Flutter SDK:** `3.44.8` stable (`Dart 3.12.2`) — Ready.
- **Android SDK:** `36.1.0` installed, **but some Android licenses are not yet accepted** (`flutter doctor --android-licenses`).
- **Emulators / Devices:** `flutter emulators` currently reports **no Android AVD created**, and only Windows / Chrome / Edge are connected.
- **Before per-screen manual testing begins:** Owner needs either (a) a physical Android phone connected via USB debugging, (b) an Android AVD created (`flutter emulators --create`), or (c) `flutter doctor --android-licenses` accepted so `flutter build apk --debug` can produce an installable APK for manual verification.
