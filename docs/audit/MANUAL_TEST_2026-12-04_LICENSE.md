# Manual test run, 2026-12-04: signed licenses and License Manager

Branch `feature/multi-branch-sync`. Tested by hand on the developer PC (`E5B8A756-64CE-40C9-9846-745D225D9E8C`) with the real Firebase project `showroom-management-syst-6a941`. Plan: [spike-s4-signed-license.md](../plans/spike-s4-signed-license.md) and [license-manager.md](../plans/license-manager.md).

## Setup

- Firestore rule for `licenses/{deviceId}` (read: true, write: false) published by the owner. `license_admin doctor` reported "App can read licenses: yes".
- The 4 old `allowed_devices` entries were deleted on request (backup: `%USERPROFILE%\.showroom_pulse\backups\allowed_devices_2026-12-04.json`). No client had the app installed.
- For the fresh-client run, local data was moved to `Documents\ShowroomPulse_backup_2026-12-04` and the settings file to `shared_preferences_backup_2026-12-04.json`.

## Results

### A. Windows app, offline (test license files)

| # | Check | Result |
|---|---|---|
| A1 | Settings → License with no license: "No license code", PC ID, copy button | OK |
| A2 | Import a read-only file: status Read-only, red banner on dashboard and License tab | OK |
| A3 | Read-only: add/edit/delete buttons | OK after fix L1: "License expired" shows before any form |
| A4 | Import a grace file: red banner with days left, writes still work | OK |
| A5 | Paste a code: Expiring soon, orange banner | OK |
| A6 | Renewal code from the dashboard banner: Active, banner gone, plan and features shown | OK |
| A7 | Wrong codes: `hello`, empty, cut off, wrong prefix, line breaks (accepted), tampered file | OK |
| Tamper | End date changed to 2099 inside the code, old signature kept (`tamper.ps1` and by hand) | OK: "This license code is not genuine or was changed." |

### B. License Manager

| # | Check | Result |
|---|---|---|
| B1 | Connects by itself, no rules banner, counts, old PCs listed | OK |
| B2 | Settings: project, key paths, public key matches the app, "Client apps can read licenses: yes" | OK |
| B3–B10 | New showroom, duplicate PC, search and filters, renew, edit, copy code, WhatsApp, .lic file, disable, delete | OK (reported by the tester) |
| Periods | 2 to 5 years and a chosen end date (added during the run, L4) | OK |

### C. Online, both apps together

| # | Check | Result |
|---|---|---|
| Fresh client | Empty PC → blocked screen → showroom created in the Manager → **Retry** opens the app with no code | OK |
| C3 | Renew in the Manager → **Check online now** brings the new date | OK |
| C4 | Disable → app turns read-only | OK (see L5 for the message) |
| C5–C7 | Renew again, restart, offline check | OK (reported by the tester) |

## Findings

| ID | What happened | Severity | Status |
|---|---|---|---|
| L1 | In read-only mode the add/edit/delete buttons opened the form, and the refusal came only on Save. | Medium | fixed: `licenseAllowsWrite()` at 25 buttons in 10 files shows "License expired" with **Enter renewal code** first (`test/core/license/write_entry_guard_test.dart`) |
| L2 | Debug log: `_lifecycleState != defunct` when a form with the colour picker closed. `ColorSkinSelector.dispose` called `setState`. | Low | fixed (`test/widgets/color_skin_selector_test.dart`) |
| L3 | Bypass: deleting or damaging `license_token` in `shared_preferences.json` sent the app back to the old `allowed_devices` check, which opened it fully. | High | fixed: a PC that used a signed license never falls back (`license_used_device`; old cached approval replaced by a refusal); the Manager sets `allowed_devices/<PC>.active = false` when a PC joins a showroom (`license_gate_test.dart`, `showroom_repository_test.dart`) |
| L4 | The Manager offered only 1 month, 6 months and 1 year (custom date only in Renew). | Low | done: shared period picker with 15-day trial, 1 month to 5 years and a chosen end date, in New showroom and Renew |
| L5 | After **Disable** the client reads "your license expired on 18 Nov 2026" (today − 16 days, the date Disable signs). The client may have paid further ahead, so the date is confusing. | Low | fixed: Disable signs the same end date with `suspended: true`; the app shows **Suspended** and "suspended by your provider" (banner, dialog, Settings). Renewing a disabled showroom keeps the days already paid for (`license_test.dart`, `showroom_repository_test.dart`, `license_ui_test.dart`) |
| L6 | "Read-only from 30 Nov 2026" reads like an end date when read-only has already started. | Low | fixed: "Read-only since" once read-only, "Read-only starts" before; no read-only row for a suspended license (`license_ui_test.dart`) |
| L7 | The License Manager window shows the default Flutter icon. | Low | open (developer tool only) |

## Known limits (not bugs)

- A skilled person can patch the exe or fake the PC ID that PowerShell returns. Planned: read the PC ID through the Windows API and build releases with `--obfuscate`.
- Deleting a showroom does not stop a PC that is offline: it keeps its stored license until that expires. Use **Disable** to stop a client.
