# Spike S4: signed licenses with online renewal

Date: 2026-12-04. Branch: `feature/multi-branch-sync`. Plan reference: [multi-branch-sync-mobile.md](multi-branch-sync-mobile.md), task A6.

## Why

The old licensing has four problems:

- It reads Firestore `allowed_devices/<PC id>.active` and caches the answer with a hash whose secret ("pepper") is inside the app. Anyone who extracts the pepper can authorize any PC.
- The cache never expires, so a PC that stays offline keeps working after it is switched off in Firestore.
- Every PC needs a manual Firestore entry.
- A license is only yes or no. It has no plan, branch count, custom features or end date.

## Decisions (owner, 2026-12-04)

- Renewal must be one click for the owner and automatic for the client. A file or code is only the fallback for offline clients.
- Warning starts **15 days** before expiry. **15 days of grace** follow expiry. After that the app is **read-only**: it still opens, and data can be viewed and exported, never locked away.

## Design

- **License** = JSON, signed with the developer's **Ed25519 private key**: showroom, PC ids, plan (offline/online), branches, features, issue date, last valid day, and `suspended` (only present when the provider has disabled the client: read-only at once, the end date is kept). Text form: `SPL1.<payload>.<signature>`. The same text is the `.lic` file content and the renewal code sent by WhatsApp.
- **The app holds only the public key** (`lib/app/core/license/license_public_key.dart`). It can check a license offline but cannot make one. Changing one character breaks the signature.
- **Private key:** `%USERPROFILE%\.showroom_pulse\license_signing.key` on the developer PC. It is never in the repo; `.gitignore` blocks `*.lic`, `license_signing.key` and service-account JSON. **Back it up.** Losing it means no new or renewed licenses; leaking it lets anyone make licenses.
- **Online renewal:** the admin tool publishes the license to Firestore `licenses/<PC id>`. The app reads that document at start and on every 6-hour re-check. A genuine license for this PC there replaces the stored one by itself.
- **Clock rollback:** the app remembers the latest time it has seen. Setting the PC date back does not undo expiry.
- **Old installations keep working:** without a signed license the old `allowed_devices` check still decides (`LicenseGate`). A PC moves to the new system as soon as it gets a license.
- **No way back to the old check:** once a signed license has opened the app on a PC, the app remembers it (`license_used_device`) and replaces the old cached approval with a refusal. Deleting or damaging the license then shows the blocked screen (with "I have a license code"); online, the license published for the PC comes back by itself. The License Manager also sets `allowed_devices/<PC id>.active = false` (with `movedTo`) when a PC joins a showroom, so the old check is closed on the server side too.

## Pieces

| Piece | Where | Tests |
|---|---|---|
| Format, signing, verification, policy (states, grace, read-only, clock rollback) | `packages/showroom_license` (pure Dart, `ed25519_edwards`) | 16 (`dart test`) |
| Admin tool: `keygen`, `public-key`, `issue [--publish]`, `inspect` | `tools/license_admin` | 7 (`dart test`) |
| App service: load, install, online renewal, `ensureWritable`, features | `lib/app/core/license/signed_license.dart` | 9 |
| Gate: signed license first, else the old check | `lib/app/core/license/license_gate.dart`, `main.dart` | 4 |
| Read-only guard in services | 28 write methods: bikes, capital in/out, expenses, suppliers and batches, sales and sale delete, customers, payments, discounts, admin completion | 2 (every action refused, DB unchanged; grace still writes) |
| Global notice for refused writes | `license_notice.dart`, installed in `main()` | 2 |
| Button guard: `licenseAllowsWrite()` at every add/edit/delete button | `license_notice.dart`; 25 buttons in 10 files | 4 (`write_entry_guard_test.dart`) |
| UI: Settings → License, dashboard banner, code dialog, "I have a license code" on the blocked screen | `license_settings_view.dart`, `license_banner.dart`, `license_code_dialog.dart`, `unauthorized_screen.dart` | 8 widget tests |

App suite: 386 tests pass. `flutter analyze`: no errors or warnings, with the same info count as before. `flutter build windows` works.

## What changes in the Windows app

1. **Settings → License (new tab).** Shows:
   - the status: Active, Expiring soon, Expired (grace period), Read-only, or No license code;
   - showroom, license id, plan and branches, extra features, valid until, and the date read-only starts;
   - this PC's ID with a copy button;
   - **Enter code or import file** and **Check online now**.
2. **Dashboard banner** (hidden when all is well):
   - orange from 15 days before expiry;
   - red during grace, with the days left;
   - red "Read-only" after grace.

   It has **Enter renewal code** and **Check online** buttons. It also warns when the PC clock has been set back.
3. **Blocked screen** (PC not licensed): new link **"I have a license code or file"**. An offline client can activate without internet.
4. **Read-only mode:** every add, edit or delete button (bikes, sales, payments, discounts, expenses, capital, suppliers, batches, customers) shows **"License expired"** at once, before any form opens, with **Enter renewal code**. The services refuse the write as well ("Read-only: license expired …"). Viewing, reports, PDFs and **backup export** still work. Overdue status updates still run.
5. **No change** for PCs without a signed license. They keep the old Firestore check until they get one.

## Owner workflow

Day to day, use the **License Manager** app ([license-manager.md](license-manager.md)). The commands below still work for scripts.

```text
# once
cd tools/license_admin
dart run bin/license_admin.dart keygen            # done 2026-12-04; back up the key file

# new client or renewal (the client sends the PC ID from Settings → License or the blocked screen)
dart run bin/license_admin.dart issue --showroom "Tahir Motors" --device <PC ID> --until +12m
#   prints the renewal code and writes a .lic file → send by WhatsApp (offline clients)

# one-step online renewal (client needs nothing)
dart run bin/license_admin.dart issue --showroom "Tahir Motors" --device <PC ID> \
    --until +12m --id <same license id> --publish --service-account <firebase-sa.json>

# options: --plan online --branches 3 --feature custom-report --device <2nd PC>
```

For `--publish` (one time):

1. Firebase console → Project settings → Service accounts → **Generate new private key**. Keep the file outside the repo.
2. Add this Firestore rule so the app can read its own license:

   ```text
   match /licenses/{deviceId} {
     allow read: if true;   // the token is signed; reading it grants nothing
     allow write: if false; // only the admin tool (service account) writes
   }
   ```

R1 replaces the command with a button in the web admin panel, and R4 adds in-app payment. The app side does not change.

## Manual check (owner)

Run on 2026-12-04: all checks passed, see [MANUAL_TEST_2026-12-04_LICENSE.md](../audit/MANUAL_TEST_2026-12-04_LICENSE.md).

Four test licenses for this PC (`E5B8A756-64CE-40C9-9846-745D225D9E8C`) are in `%USERPROFILE%\.showroom_pulse\test-licenses\`: `1_active` (+12 months), `2_expiring` (14 Dec 2026), `3_grace` (29 Nov 2026), `4_readonly` (14 Nov 2026). Run the app (`flutter run -d windows`) on this branch, then:

| # | Do | Expect |
|---|---|---|
| 1 | Open Settings → **License** | "No license code", this PC's ID, the older-activation note. The app still opens (old check) |
| 2 | Enter code or import file → `4_readonly` file | Status **Read-only**; red banner on the dashboard |
| 3 | Press Add Bike, New Sale, Add Expense, Record Payment, Edit/Delete on a bike | "License expired" dialog at once, no form opens; nothing is saved |
| 4 | Settings → Database → Export backup; open reports and PDFs | Works |
| 5 | Import `3_grace` | "Expired (grace period)", banner shows 11 days left; adding a bike works |
| 6 | Import `2_expiring` | "Expiring soon", orange banner "10 days left" |
| 7 | Import `1_active` | "Active", no banner; plan "Online · 2 branches", feature `custom-report` |
| 8 | Paste the code text instead of a file; then paste `hello` | The code works; `hello` shows "This is not a Showroom Pulse license code." |
| 9 | Open a `.lic` file in Notepad, change one letter in the middle, import it | "not genuine or was changed" |
| 10 | Import `4_readonly` again, set the Windows date back a month, restart | Still read-only, banner mentions the PC clock (set the date back afterwards) |
| 11 | Optional, after the Firestore rule and service account: `issue … --publish` for this PC, then **Check online now** | "License renewed until …" without entering a code |

To go back to the old behaviour on this PC, remove `flutter.license_token`, `flutter.license_last_seen_ms`, `flutter.license_used_device` and `flutter.device_license_authorized` from `%APPDATA%\com.example\Showroom Pulse\shared_preferences.json`, and make sure `allowed_devices/<PC id>.active` is `true` in Firestore.

## Not done in the spike

- Moving existing clients: issue each one a license, publish it, and later retire `allowed_devices`. This happens in R0/R1.
- A web admin panel and payments (R1/R4).
- A per-PC limit for plans that allow "any 3 PCs" instead of listed PCs. Listed PC ids are enough for now.
