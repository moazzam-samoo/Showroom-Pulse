# Showroom Pulse Android owner app

The Windows suite passed 769 tests. The mobile suite passed 415 tests, followed by 92 startup, entry and settings tests after isolating the production startup from fixtures. Firestore emulator runs passed 29 rules tests and 7 sync tests. The Android debug APK targets API 36 and passed 16 KB ZIP and 64-bit ELF alignment checks.

After adding the credits screen, offline Privacy policy, default live HTTPS policy/deletion URLs (`https://showroompulse.web.app/privacy/`, `/account-deletion/`) with Android `https` `<queries>`, Windows/mobile Net Profit and Recent Activity parity fixes, `packages/showroom_pdf` ASCII + maker Total Profit fixes, Windows Cloud reconnect status (`WorkspaceStatus.turnOn` + `GoOnlineController.onConnected`), and the Windows login showroom background (`assets/background.png`), the mobile suite passed 428 tests (`flutter analyze`: 0 issues), `packages/showroom_pdf` passed 9 tests (`dart analyze`: 0 issues), the Windows cloud suite passed 314 tests, and the Windows login flow widget suite passed 3 tests (`flutter analyze`: 0 issues on modified files). The public website is live on Firebase Hosting at `https://showroompulse.web.app/` using `moazzamsamoo819@gmail.com` with Play-Store-safe companion wording.

## A–Z manual testing

Is checklist ko updated Windows app, Showroom Pulse Admin aur Android phone se test karein. **Alag test showroom use karein.** Pairing removal, receipt processing aur account deletion ke liye isi test showroom ka data use karein. Har check ko `Pass`, `Fail` ya `Pending` mark karein. Fail par Android version, screen, steps, expected result aur actual result note karein. Screenshot mein personal details hide karein.

### Build aur install

- Windows repo root se `flutter run -d windows` chalayein. Purani instance system tray se exit karein agar single-instance guard usay dobara kholta hai. Showroom Pulse Admin ke liye `tools/license_manager` se wahi command chalayein. Test workspace mein production wali nayi Firestore rules version verify karein.
- Android par `mobile/build/app/outputs/flutter-apk/app-debug.apk` install karein. Naya debug APK banane ke liye `mobile` se `flutter build apk --debug --target-platform android-arm64` chalayein. USB debugging ke saath `adb devices` aur phir `adb install -r build/app/outputs/flutter-apk/app-debug.apk` use kar sakte hain. Update aur reinstall checks ke liye same signing key aur wahi phone use karein.

### A–I · Setup, Welcome aur pairing

| Check | Status | Kya karein | Expected result |
| --- | --- | --- | --- |
| **A · Test setup** | Pass | Test Windows showroom ka backup lein. Test phone, Wi-Fi aur ek alag owner Cloud email ready rakhein. | Test showroom Windows aur Admin mein pehchana ja sakta hai. |
| **B · Windows Cloud** | Pass | Windows **Settings → Cloud** mein owner login, trial/plan aur first sync complete karein. Admin **Online** mein wahi showroom aur current plan kholein. | PC ka upload complete ho. Workspace aur plan dono taraf match karein. |
| **C · Test data** | Pass | Windows par available new/used bikes, ek cash sale, due-today/upcoming/overdue installments, ek completed contract, ek payment, ek expense aur capital pools mein entries banayein. Tax report ke liye test sale par tax aur ek remittance add karein. Last sync complete hone dein. | Windows par har test record aur uska expected total note ho. |
| **D · Fresh launch** | Pass | Fresh install ko airplane mode mein kholein. | Splash ke baad Welcome aaye. About Us top left, Privacy top right, aur Pairing aur View Demo dikhain. |
| **E · About Us aur Privacy** | Pass | Welcome ke top par **About Us** kholein. Dono logos, Moazam, Tameer aur Shumaila ka order, roll numbers, roles aur **About the App** section verify karein. Back karke **Privacy** offline kholein. Owner mode mein **More** aur **Settings** se About Us phir check karein. | University of Sindh aur IMCS ke logos side by side ek size mein dikhain. Offline policy readable ho. Back sahi screen par aaye. |
| **F · Demo** | Pass | Airplane mode mein **View Demo → Start Demo**. Home, Reports, Stock, Installments aur sample PDF dekhein. **More → Exit Demo**. | Demo sample data dikhaye. Exit par Welcome aaye. |
| **G · QR pairing** | Pass | Internet lagayein. Windows **Settings → Cloud → Pair a phone** kholein. Android **Enter Pairing Code → Scan QR**, camera permission dein aur Windows par **Allow** karein. | Sahi showroom aur phone name aaye. Android waiting se PIN setup par jaye. PC par ek phone linked ho. |
| **H · Typed pairing aur errors** | Pass | Test slot remove karke type karne wali pairing bhi try karein. Galat, expired aur used code try karein. Ek fresh request Windows par **Deny** karein. Phir fresh code approve karein. | Har case ka clear message aaye. Sirf valid approval access de. |
| **I · App Lock** | Pass | PIN set karein, app close/reopen karein, wrong PIN phir correct PIN. Test ke end mein **Forgot PIN** bhi try karein aur dobara pair karein. | Correct PIN access de. Bar-bar wrong PIN par wait aaye. Forgot PIN phone ka access release karke pairing mangta hai. |

### J–S · Screens aur figures

| Check | Status | Kya karein | Expected result |
| --- | --- | --- | --- |
| **J · Home** | Pass | Pull to refresh karein. Available cash, monthly sales, stock aur upcoming installments PC se compare karein. Recent Activity mein har transaction (sale, payment, expense, stock added, capital, withdrawal) aur View All check karein. | Synced status aur As of time update hon. Totals same date range ke liye match karein. |
| **K · KPI cards** | Pass | **Customize cards** se ek card replace karein. Available Cash ko Monthly Sales ki position mein drag karein. Total Profit, Total Expenses aur Maintenance Spend ke popups check karein. App reopen karein. | Chaar cards hon. Card move par destination ka theme le aur order save rahe. Details Windows ledger se match karein. |
| **L · Stock** | Pass | Search maker/model/engine/chassis, status aur new/used filters. Bike kholo, papers aur prices compare karo, phir Back. | Filter aur scroll preserved hon. Bike detail Windows se match kare. |
| **M · Installments** | Pass | Today, Overdue, This Week aur All try karein. Active aur completed contract kholein. Windows par payment record karke publish karein. | Status chips clearly readable hon. Schedule, due dates, payment history aur remaining balance update hon. |
| **N · Customers** | Pass | Name, phone aur masked CNIC digits se search karein. Profile, contract aur bike links kholein. **Call** karke dialer check karein. | CNIC masked ho, matching customer aaye aur dialer correct number dikhaye. |
| **O · Investment** | Pass | Personal, Partnership, Other aur Loan pools kholein. Invested, allocated, returned aur available figures compare karein. | Har pool Windows Investment se match kare. Tax liability alag dikhe jab applicable ho. |
| **P · Reports** | Pass | Today, This Week, This Month, All Time aur chart bucket change karein. Sales & Profit, Expenses, Outstanding EMIs, Stock Valuation, Tax aur Profit PDF check karein. | Dates aur chart selection sahi hon. Same period ka profit, expenses aur tax totals Windows se match karein. Tax cancellation ya remittance apni actual date mein lage. |
| **Q · Alerts** | Pass | Due today, overdue aur upcoming alerts check karein. Ek alert kholein aur Mark all read use karein. App restart karein. | Alert correct contract khole. Read state aur unread badge restart ke baad sahi hon. |
| **R · EMI reminders** | Pass | **Settings → Due EMI Alerts** on karein. Ek dafa permission deny, phir Android Settings se allow karein. Due-payment test phone par next scheduled morning check karein. Toggle off bhi test karein. | Permission deny par clear feedback aaye. Allowed hone par reminder local time mein taqriban 9 baje aaye. Off par scheduled reminders cancel hon. |
| **S · Settings aur plan** | Pass | App **Settings** mein Cloud plan, end date, phone usage aur payment status dekhein. Disposable workspace mein Admin/PC par plan ya proof state change karke sync karein. | Sahi current plan aur paid/trial/expired ya receipt status reflect ho. |

### T–Z · PDFs, privacy, offline aur release

| Check | Status | Kya karein | Expected result |
| --- | --- | --- | --- |
| **T · 8 PDF documents** | Pass | Stock filtered list, Contract Detail, Customer Profile, Investment aur Reports ki chaar sections se PDF open karein. Ek multi-page PDF check karein. **Save PDF → Downloads → Open**, Files app se reopen, **Share**, aur Save dialog cancel test karein. | Real pages, correct totals, As of line aur filename dikhain. Cancel par koi file write na ho. Share mein PDF attachment mile. |
| **U · Private cache** | Pass | Ek PDF share karne ke baad **More → Account & Privacy → Clear cached documents**. Privacy Policy khol kar offline text check karein. Files app mein Downloads wala PDF phir kholein. | Temporary PDF copies aur cache size clear hon. Export ki hui Downloads copy ab bhi khule. |
| **V · Offline sync** | Pass | Paired phone par airplane mode karein. Home, Stock, Customer aur contract dobara kholein. Internet wapas kar ke PC par test change publish karein. | Offline mein last complete copy aur status aaye. Reconnect par naya complete snapshot aaye. |
| **W · Cloud off/on** | Pass | Windows par Cloud off karein jab phone online ho. Phone refresh karein. Phir PC se Cloud on karke test update publish karein. | Phone Cloud status change dikhaye. On ke baad naya data phir sync ho. |
| **X · Phone slot aur revoke** | Pass | One-phone plan par same phone uninstall/reinstall kar ke pair karein. Doosra phone full slot par try karein. Pehle Windows **Revoke**, phir alag pairing par phone ka **Remove this phone** aur PIN test karein. | Same phone ek hi slot use kare. Doosra handset full plan par join na kare. Old entry mein device identity absent ho to ek baar revoke karein. Revoked/removed phone access aur cache clear kare. |
| **Y · Public pages aur account deletion** | Partial (Live pages & in-app deletion link Pass; Admin disposable delete Pending) | Live HTTPS **Privacy** aur **Account deletion** pages browser/incognito se kholein. Delete button se request email khol kar recipient aur subject check karein. Sirf disposable paid workspace mein Admin → Online → **Delete on owner’s request** test karein. Request reference aur exact showroom name dein. | Public pages login ke baghair khulein. Request verified support inbox (`moazzamsamoo819@gmail.com`) ko address ho. Admin deletion ke baad phone access, Cloud login aur Cloud copy remove hon. Windows local data aur billing record verify karein. |
| **Z · Final release smoke** | Pending | Small phone, large text, rotation, offline launch aur signed APK par A–Y dobara check karein. QR scan, cache reopen aur PDF preview 16 KB Android image par bhi check karein. | Layout readable rahe, koi crash na ho, signed build par official policy links work karein. |

## Release build

The 2026-12-09 pre-publish audit passed 428 mobile tests, 391 focused Windows Cloud, sync, reports and PDF tests, and 9 shared PDF tests. The mobile analyzer reported no issues. The existing AAB and APK signatures match the upload key. Both artifacts contain the custom logos and live policy URLs, and passed 64-bit ELF alignment checks. The release APK passed the 16 KB ZIP alignment check. The two public policy routes returned HTTP 200. The end-to-end owner-request deletion check (Y), signed-device smoke test (Z), and Play reviewer access still need verification.

The [policy website](../../website/README.md) is live at `https://showroompulse.web.app/` with support inbox `moazzamsamoo819@gmail.com`. Set `storeFile`, `storePassword`, `keyAlias` and `keyPassword` in `mobile/android/key.properties`, which Git ignores. Keep the key and credentials out of the repo. From `mobile/`, pass both live HTTPS URLs to the release builds:

```powershell
$env:SHOWROOM_PRIVACY_URL="https://showroompulse.web.app/privacy/"
$env:SHOWROOM_DELETION_URL="https://showroompulse.web.app/account-deletion/"
flutter build appbundle --release --dart-define=SHOWROOM_PRIVACY_URL=$env:SHOWROOM_PRIVACY_URL --dart-define=SHOWROOM_DELETION_URL=$env:SHOWROOM_DELETION_URL
flutter build apk --release --dart-define=SHOWROOM_PRIVACY_URL=$env:SHOWROOM_PRIVACY_URL --dart-define=SHOWROOM_DELETION_URL=$env:SHOWROOM_DELETION_URL
```

- Verify the target API on release day and use Android 16 or the then-required version for testing. Check 16 KB ZIP and ELF alignment on the signed artifact and run it on a 16 KB system image. Test QR scanning, cache reopen and PDF preview there. [Play target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878) · [Android 16 KB support](https://developer.android.com/guide/practices/page-sizes)
- Confirm the current Firestore rules are published before the live Windows and phone run. Compare one shared test workspace against Windows totals for stock count, outstanding installments, cash per pool and tax due, down to the paisa.
- Complete Play Console Data safety with the real data flow. Include the owner login, customer names and phone numbers, masked CNIC, showroom records, encrypted local cache, and owner-triggered PDF exports and sharing. Provide the privacy and deletion page URLs. Check Play Console for account-specific closed testing requirements.
- Run the full manual checklist on the signed APK before sending the bundle for review.
