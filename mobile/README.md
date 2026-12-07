# Showroom Pulse Android R1 Owner UI Prototype

Offline Android **owner read-only R1** UI prototype for **Showroom Pulse** (`com.showroompulse.mobile`).

This phase is **UI-only** with deterministic in-memory fixtures backed by [`packages/showroom_domain`](../packages/showroom_domain) (installment schedule math, contract status, remaining balance, capital pool allocation, and tax rules). There are **no** Firebase SDKs, **no** network calls, **no** OS camera/dialer/biometric permissions, and **no** real filesystem exports.

---

## Commands

Run from `mobile/`:

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d <android-device-or-emulator>
```

---

## Fixture Credentials & Test Scenarios

| Entry Path | Value | Result |
| --- | --- | --- |
| **Owner Sign In** | `owner@samplemotors.example.test` / `DemoPass123!` | Opens Owner Home (`Sample Motors · Saddar`) |
| **Unassigned Account** | `unassigned@samplemotors.example.test` / `DemoPass123!` | Opens `08 Choose Showroom` |
| **Pending Pairing Account** | `pending@samplemotors.example.test` / `DemoPass123!` | Opens `09 Device Access` waiting approval |
| **Offline Sign In Account** | `offline@samplemotors.example.test` / `DemoPass123!` | Simulates unavailable connection error |
| **Returning App Lock PIN** | `1234` | Unlocks `10 App Lock` |
| **Valid Pairing Code** | `482910` (or QR `showroompulse://pair?code=482910`) | Sends phone to `09 Device Access` |
| **Pairing Error Codes** | `111222` (expired), `222333` (used), `333444` (phone limit), `444555` (denied) | Exercises pairing validation & error states |
| **Demo Mode** | `View Demo` button on `02 Welcome` | Isolated `Showroom Pulse Demo · Saddar` session with disabled PDF Save/Share |

Widget tests set startup, connectivity, Cloud plans, pairing and simulated failures directly through `MockAppController`.

---

## Implemented R1 Screen Families (22 + Shared PDF Preview)

| ID | Screen | Role / Notes |
| :---: | --- | --- |
| `01` | Splash | Brand launch + startup routing (`02` / `10` / `09` / error Retry) |
| `02` | Welcome | Entry hub (`Sign In`, `Enter Pairing Code`, `View Demo`, public `Privacy`) |
| `03` | Enter Pairing Code | Enter a 6-digit code or try a sample QR code, plus phone name and error states |
| `04` | Demo Mode | Bottom sheet starting isolated `Showroom Pulse Demo` with banner |
| `05` | Sign In | Email/password validation, password toggle, forgot link, error states |
| `06` | Password Recovery | Generic preview reset request + owner Windows PC help |
| `08` | Choose Showroom | Single `Sample Motors · Saddar · Owner` card + error/unassigned states |
| `09` | Device Access | Phone pairing approval waiting / Check status / denied / revoked |
| `10` | App Lock | 4-digit PIN unlock, non-scrolling setup, Settings edit + toggles |
| `11` | Owner Home | Reconciled KPIs, 3-color AppBar sync status, shortcuts, Recent Activity |
| `12` | Alerts | Grouped notifications, read/unread toggle, Mark all read, Contract link |
| `13` | Reports | Date range selector, interactive animated `Sales & Profit` chart/table, Tax, PDF |
| `14` | More | Owner identity + links to Stock, Installments, Customers, Investment, Settings, Privacy |
| `15` | Settings | Highlighted `CLOUD PLAN`, remaining days, all 8 Cloud states (no prices/Pay links), App Lock, Sign Out |
| `16` | Account & Privacy | Public Privacy (from `02`) & authorized cache clearing / deletion simulation |
| `19` | Stock | Read-only inventory, search, slim status chips + `All \| New \| Used` segment bar, PDF |
| `20` | Bike Detail | Bike illustration, prices, identifiers, papers, and a note to view photos on the showroom computer |
| `27` | Installments | Read-only `Today`, `Overdue`, `This Week`, `All` filters + contract cards (no Collect) |
| `28` | Contract Detail | Verified balance, Customer/Bike links, terms, **full** schedule, Payment History, PDF |
| `30` | Customers | Read-only masked phone/CNIC search + initials avatars |
| `31` | Customer Profile | Masked contact, simulated `Call`, Contracts & Bikes links, PC-only CNIC card, PDF |
| `44` | Investment & Capital | Cyan capital summary, 4 pools (`Borrowed Capital`), separate `Tax Liability`, PDF |
| `P1` | PDF Preview | Shared preview paper card + simulated Save picker (cancel/fail+retry/save) & Share sheet |

### Deliberate R1 Differences & Out-of-Scope Screens
- **Read-only scope**: Excludes staff invites (`07`), multi-branch switching & global search (`17`–`18`), Add/Edit/Transfer/Sell (`21`–`26`), Collect Payment & receipts (`28 sheet`, `29`), and later-release admin workflows (`32`–`43`, `45`–`46`).
- **Store policy compliance**: Zero subscription prices or Pay links inside mobile; Settings guides renewal via `Windows PC: Settings → Cloud`.
- **Media privacy**: No synced bike or CNIC photos in R1 — neutral bike icon and initials placeholders are used everywhere.
- **Simulated native actions**: `Call`, `Save PDF`, `Share PDF`, and `Request Account Deletion` show truthful preview feedback without requesting Android OS permissions.

---

## Verification

Verified after the final edit with:
- `flutter analyze` (`mobile/`) → `0` issues
- `flutter test` (`mobile/`) → all unit, domain-consistency, store-safe-copy, feature, PDF, and responsive matrix tests passing
