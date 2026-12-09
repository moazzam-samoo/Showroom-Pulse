# Showroom Pulse Admin (developer app)

Date: 2026-12-04. Branch: `feature/multi-branch-sync`. Builds on [spike-s4-signed-license.md](spike-s4-signed-license.md).

A Windows app for the developer only. It is never shipped to clients. Use it to see every client showroom, know whose renewal is due, and create, renew, edit, disable or delete licenses with one click.

## Where things are

| Item | Location |
|---|---|
| App | `tools/license_manager` (Flutter Windows). Run `flutter run -d windows`, or build with `flutter build windows --release` and start `build\windows\x64\runner\Release\showroom_pulse_admin.exe` |
| Logic | `tools/license_admin/lib/showroom_repository.dart` (pure Dart, also usable from the CLI), `firestore_rest.dart` (Firestore over REST with the service account) |
| Signing key | `%USERPROFILE%\.showroom_pulse\license_signing.key` |
| Firebase service account | `%USERPROFILE%\.showroom_pulse\firebase-admin.json` |
| Manager settings | `%USERPROFILE%\.showroom_pulse\license_manager.json` (paths only) |

None of these secret files are in the repo, and `.gitignore` blocks `*.lic`, the signing key, `*firebase-adminsdk*.json` and `firebase-admin.json`.

## Firestore data

| Path | Who reads/writes | Content |
|---|---|---|
| `showrooms/<id>` | Manager only (service account; client rules give no access) | name, owner, phone, city, notes, PCs, plan, branches, features, license id, valid until, disabled, current code |
| `showrooms/<id>/history/<id>` | Manager only | date, action (created / renewed / edited / disabled), valid until, payment (Rs), note |
| `licenses/<PC id>` | Manager writes; **client app reads** | signed license code, showroom, until |
| `allowed_devices/<PC id>` | old system; the Manager sets `active: false` when the PC joins a showroom | shown as "Old PCs" until moved into a showroom |

**Required once:** add this to Firestore → Rules, so client apps can read their license. The Manager shows a warning banner until the rule is there.

```text
match /licenses/{deviceId} {
  allow read: if true;
  allow write: if false;
}
```

## Screens

- **New showroom:** contact, PCs, plan, branches, features, and the period (15-day trial, 1 month, 6 months, 1 to 5 years, or a chosen end date) with a preview of the end date.
- **Top:** counts: Total, Active, Renewal due (15 days or less), Grace, Read-only, Disabled. Buttons: New showroom, Refresh, Settings.
- **Left:** search (name, owner, phone, city, PC id) and filters (All, Renewal due, Expired, Active, Disabled). The list shows the most urgent first: status dot, end date and "N days left". Below it are the **Old PCs** from `allowed_devices`, each with a **Move** button that opens a new showroom form with that PC filled in.
- **Right (detail):**
  - name and status;
  - **Renew** (1 month, 6 months, 1 to 5 years, or pick any end date; payment and note; a preview of the new end date);
  - **Edit** (PCs, plan, branches, features, contact);
  - **Copy code**, **Send on WhatsApp** (a ready Roman Urdu message with the code), **Save .lic file**, **Disable**, **Delete** (you must type the showroom name first);
  - the details and the full history with payments.
- **Settings:** project, key paths, public key (must match the app's `license_public_key.dart`), rule status and **Copy rule**.

## Rules

- A PC can belong to one showroom only.
- **Create and Edit switch the old activation off:** a PC that joins a showroom gets `active: false` and `movedTo: <showroom id>` in `allowed_devices`, so it can no longer open the app through the old check. To bring a PC back to the old system, set `active` to `true` again in the Firebase console.
- **Renewal counts from:**
  - the current end date while the license is valid or in grace, so late payers get no free days (a disabled showroom keeps the days it paid for);
  - **today** once the end date is past the grace period.
- **Edit** re-issues the license with the same id and end date. A removed PC's `licenses/<id>` is deleted, but it keeps its stored license until that expires.
- **Disable** publishes the same license marked `suspended`, with the real end date. The client turns read-only at its next online check and reads "Your license has been suspended by your provider"; its data stays viewable. Renew to enable it again.
- **Delete** removes the showroom, its history and the `licenses/<PC id>` of its PCs. It cannot be undone. A PC keeps its stored license until it expires, so use **Disable** to stop a client. An old PC that is still in `allowed_devices` shows up under Old PCs again.
- **Every action is published at once:** online clients receive it at app start, every 6 hours, or with "Check online now". Offline clients need the code or the `.lic` file.

## Checks

- Tests:
  - `tools/license_admin`: 46 (`dart test`): the REST client against a mock HTTP server, the repository (create, renewal dates, edits, disable, delete, old PCs and their retirement, WhatsApp);
  - `tools/license_manager`: 13 widget tests (counts and urgency order, search, filter, create, duplicate PC, renew preview, copy code, disable, move old PC, edit, delete, 2–5 year and custom-date periods).
- Against the real Firebase project on 2026-12-04, run with `dart run bin/license_admin.dart doctor --write-test`:
  - connection OK, 4 old PCs in `allowed_devices`;
  - set, get, add, list and delete worked on a scratch collection (`license_manager_selftest`, removed afterwards);
  - client read of `licenses/` was **blocked**, because the rule above is not added yet.

## First use

1. Add the Firestore rule above (Firebase console → Firestore → Rules → Publish).
2. Run the Manager. It connects on its own with the default paths, or asks for them.
3. Old PCs: press **Move** on each, fill in the showroom name, owner and phone, choose the period, then **Create & publish**.
4. On the client PC, open Settings → License → **Check online now** (or restart the app). The status shows the new license.
