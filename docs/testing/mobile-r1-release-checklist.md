# Showroom Pulse Android owner app

The Windows suite passed 769 tests. The mobile suite passed 415 tests, followed by 92 startup, entry and settings tests after isolating the production startup from fixtures. Firestore emulator runs passed 29 rules tests and 7 sync tests. The Android debug APK targets API 36 and passed 16 KB ZIP and 64-bit ELF alignment checks.

## Manual verification

Use a separate test showroom on Windows with Cloud enabled. Prepare one cash sale, an open installment contract, a completed contract, an expense and at least one available bike. In the Windows Cloud panel, confirm the last publish has finished before comparing figures.

Build the current Windows branch before testing the pairing change. The Android debug build is available under `mobile/build/app/outputs/flutter-apk/app-debug.apk` after running `flutter build apk --debug --target-platform android-arm64` from `mobile/`.

| Check | Steps and expected result |
| --- | --- |
| First launch and Demo | With airplane mode on, launch a fresh install. Welcome opens and View Demo works. Review Home, Reports and its sample PDF. Exit Demo and reconnect. |
| Pairing and App Lock | Open Settings → Cloud → Pair a phone on Windows. Scan the QR on Android or type the six-digit code. Approve on Windows, set the phone PIN, then restart and unlock with it. |
| Reinstall and phone limit | Use a one-phone plan with the test phone already paired. Uninstall and reinstall with the same app signing key. Pair again and approve. The old entry is replaced and the plan still shows one linked phone. Try a different handset while the slot is full and confirm it cannot join. A pre-upgrade entry with no device match may need to be revoked once. |
| Home | Pull to refresh and compare available cash, monthly sales and outstanding installments with the PC. Drag KPI cards, replace one of the four and open its detail sheet. Reopen the app and confirm the order remains. |
| Stock, Installments and Customers | Test filters and search, open a bike and a contract, compare balances and payment history, and verify the customer's CNIC stays masked. Try Call and confirm the dialer opens with the customer's number. |
| Reports and Investment | Compare the selected period on both devices. Check the four capital pools, available cash, tax collected, cancellations, remittances and closing liability against the PC. Date ranges should match before comparing totals. |
| PDF documents | From Stock, Contract Detail, Customer Profile, Investment and all four Reports sections, open the PDF. Compare the figures and check the real pages and As of line. Save one in Downloads, tap Open, reopen from Files, and send one through Share. Confirm cancel and retry both work. |
| Alerts and reminders | Verify due today, overdue and upcoming alerts open the right contract. Read one and restart. Turn on Due EMI Alerts, allow Android permission, and verify a reminder around 9 AM with a payment due. Turn off the toggle and verify future reminders are cancelled. |
| Settings and privacy | Check the current Cloud plan, expiry or payment status and phone usage against Windows. Test privacy and deletion links. Clear cached documents after sharing a PDF and confirm the saved PDF in Downloads remains available. |
| Offline, pause and revoke | Airplane mode keeps the last complete snapshot. Reconnect, turn Cloud off on the PC and confirm the status changes. Turn it back on, publish a small change and verify it syncs. Use Remove this phone with the PIN, or revoke the phone from Windows, and confirm it returns to Welcome and releases the slot. |
| Owner-request deletion | In Showroom Pulse Admin use a disposable workspace with a paid plan and a pending proof. Under Online, choose Delete on owner’s request, enter a request reference and the exact name. Confirm the cloud copy and login are removed, the Windows local database still opens, the phone loses access, and the billing log records the request. |

## Release build

The owner supplies two publicly reachable HTTPS pages and an Android upload key. Set `storeFile`, `storePassword`, `keyAlias` and `keyPassword` in `mobile/android/key.properties`, which Git ignores. Keep the key and credentials out of the repo. From `mobile/`, pass the same defines to both builds.

```powershell
flutter build appbundle --release --dart-define=SHOWROOM_PRIVACY_URL=$env:SHOWROOM_PRIVACY_URL --dart-define=SHOWROOM_DELETION_URL=$env:SHOWROOM_DELETION_URL
flutter build apk --release --dart-define=SHOWROOM_PRIVACY_URL=$env:SHOWROOM_PRIVACY_URL --dart-define=SHOWROOM_DELETION_URL=$env:SHOWROOM_DELETION_URL
```

- Verify the target API on release day and use Android 16 or the then-required version for testing. Check 16 KB ZIP and ELF alignment on the signed artifact and run it on a 16 KB system image. Test QR scanning, cache reopen and PDF preview there. [Play target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878) · [Android 16 KB support](https://developer.android.com/guide/practices/page-sizes)
- Confirm the current Firestore rules are published before the live Windows and phone run. Compare one shared test workspace against Windows totals for stock count, outstanding installments, cash per pool and tax due, down to the paisa.
- Complete Play Console Data safety with the real data flow. Include the owner login, customer names and phone numbers, masked CNIC, showroom records, encrypted local cache, and owner-triggered PDF exports and sharing. Provide the privacy and deletion page URLs. Check Play Console for account-specific closed testing requirements.
- Run the full manual checklist on the signed APK before sending the bundle for review.
