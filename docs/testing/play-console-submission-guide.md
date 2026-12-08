# Showroom Pulse — Google Play Console Submission Guide (Q&A)

Copy-paste-ready answers for every section in Google Play Console for **Showroom Pulse** (`com.showroompulse.mobile`).

> Use this guide to describe the exact release artifact and the data flows you verified. Showroom Pulse on Android is a read-only business companion to the Windows desktop application.

---

## Quick Reference

| Item | Value |
| --- | --- |
| App name | `Showroom Pulse` |
| Package ID | `com.showroompulse.mobile` |
| Version | `1.0.0` (`versionCode: 1`) |
| Target SDK | `36` |
| Signed AAB (upload this to Play Console) | `mobile/build/app/outputs/bundle/release/app-release.aab` |
| Signed APK (for phone smoke testing) | `mobile/build/app/outputs/flutter-apk/app-release.apk` |
| Home website | `https://showroompulse.web.app/` |
| Privacy Policy URL | `https://showroompulse.web.app/privacy/` |
| Account Deletion URL | `https://showroompulse.web.app/account-deletion/` |
| Developer / Support email | `moazzamsamoo819@gmail.com` |
| Upload Key Alias | `upload` |
| Upload Key SHA-1 | `34:DC:C8:4E:6F:65:05:42:36:5E:AA:DE:08:DD:45:B2:07:5A:E7:C5` |
| Upload Key SHA-256 | `20:75:29:99:AC:86:34:4D:AF:12:A3:14:EE:CF:4A:45:4C:AE:6D:A9:0F:F4:FB:60:18:D5:EE:C8:EB:76:E1:05` |

---

## 1. App Content (`Policy and programs → App content`)

### 1.1 Privacy policy
- **Privacy policy URL:** `https://showroompulse.web.app/privacy/`

### 1.2 App access
- **Selection:** `All or some functionality in my app is restricted`
  *(Because live showroom data requires pairing with an owner's Windows desktop PC, reviewers should use the built-in offline Demo Mode.)*
- **Add instructions (e.g., Instruction name: `Built-in Demo Mode (No account required)`):**
  - **Username / Phone / Email:** `Not required (Demo mode)`
  - **Password / PIN:** `Not required`
  - **Any other information (copy-paste):**
    ```text
    Showroom Pulse on Android is a read-only companion app for motorcycle dealership owners who manage inventory, sales, and customer records on the Windows desktop application.

    To explore sample reports, alerts, and PDF previews without a paired Windows PC or login credentials:
    1. Open the app and wait ~1 second on the splash screen to reach the Welcome screen.
    2. Tap "View Demo" (below "Enter Pairing Code").
    3. Tap "Start Demo" on the confirmation sheet.
    4. Explore Home, Stock, Installments, Customers, Capital Pools, Reports, Alerts, Settings, and the sample PDF workflow. Demo simulates PDF Save and Share. A paired showroom is required for live sync and native PDF exports.
    5. To return to the Welcome screen anytime, open the "More" tab and tap "Exit Demo".

    Note: The "Enter Pairing Code" / "Scan QR" flow pairs an authorized phone to an active Showroom Pulse Windows desktop instance on the owner's computer.
    ```
- Provide Play reviewers with usable access to any restricted functionality needed for review. Demo covers samples. A six-digit code from Windows expires and needs owner approval, so check the reviewer access arrangement before submission. Use a test showroom and keep any reviewer credentials in the private Play Console instructions. [Play reviewer access requirements](https://support.google.com/googleplay/android-developer/answer/15748846)

### 1.3 Ads
- **Does your app contain ads?**
  - **Answer:** `No, my app does not contain ads`

### 1.4 Content rating (IARC Questionnaire)
- **Category:** `Utility, Productivity, Communication, or Other`
- **All content questions** (violence, sexuality, language, controlled substances, user-generated sharing/chat, in-app digital purchases, location sharing, unrestricted web browser):
  - **Answer:** `No` to every question.

### 1.5 Target audience and content
- **Target age group(s):** `18 and over` ONLY (business / dealership management app; do not select any age under 18).
- **Store listing / visual appeal to children:** `No`

### 1.6 Other App Content Declarations
- **News app:** `No`
- **COVID-19 contact tracing / status app:** `No`
- **Government app:** `No`
- **Health features declaration:** `My app does not have any health features`
- **Advertising ID (`com.google.android.gms.permission.AD_ID`):** `No` (the app does not use Advertising ID or ad SDKs).

### 1.7 Financial features declaration
- Review the categories in the current Play Console, including **Support services → Other**, against the reports and customer installment records available in this build. Describe the actual function in the declaration. [Financial features declaration](https://support.google.com/googleplay/android-developer/answer/13849271)
- Suggested reviewer note. “The Android app displays a dealership's sales, expenses, installment balances and payment history from its Windows records. The Android app has read-only access and offers no lending, payment processing, banking or wallet services.”

---

## 2. Data Safety (`App content → Data safety`)

### Overview questions
1. **Does your app collect or share any of the required user data types?**
   - **Answer:** `Yes`
2. **Is all of the user data collected by your app encrypted in transit?**
   - **Answer:** `Yes` *(HTTPS / TLS via Google Firebase Authentication and Cloud Firestore REST APIs).*
3. **Which of the following methods of account creation does your app support?**
   - Answer using the current form's wording. Owners create their Cloud account on Windows. Android uses an anonymous Firebase session and joins the existing showroom through a pairing code or QR approved on Windows.
4. **Do you provide a way for users to request that their data is deleted?**
   - **Answer:** `Yes — provide a link where users can request account/data deletion`:
   - **Delete account URL:** `https://showroompulse.web.app/account-deletion/`
   - *Note:* Inside the app (`More → Account & Privacy`), paired owners can also immediately wipe the phone cache and release the device slot via **Remove this phone**, or open the online deletion request page via **Request account deletion**.

### Android data flow for the declaration

Google Play defines collection as data transmitted off the device. Review the final Android app and its Firebase and sharing libraries when completing the form. Windows-origin records downloaded by Android should be described in the Privacy Policy even when the phone does not upload those records. Evaluate service-provider and user-initiated sharing exceptions against the actual flow. [Google Play Data safety definitions](https://support.google.com/googleplay/android-developer/answer/10787469)

| Play Console Category | Data Type | Purpose | Notes matching our code |
| --- | --- | --- | --- |
| **Personal info** | **Name** | `App functionality` | Pairing sends the phone label, which the owner may edit. Showroom, owner and customer names in the records are received from Windows through Firebase. |
| **Personal info** | **Phone number** | `App functionality` | The phone displays customer numbers downloaded from Cloud and hands a selected number to the system dialer when the owner taps **Call**. |
| **Personal info** | **User IDs** | `App functionality`, `Account management`, `Security / fraud prevention` | Anonymous Firebase Auth UID assigned to the paired phone to authorize read-only access under `workspaces/<ws>/members/<uid>`. |
| **Personal info** | **Other info** | `App functionality` | Full CNICs can arrive in authorized downloads. The phone caches only the masked representation and search prefix/suffix. |
| **Device or other IDs** | **Device or other IDs** | `App functionality`, `Account management`, `Security / fraud prevention` | Hashed Android device identifier (`PhoneId` via `android_id` / SHA-256) and device model name so Windows pairing prevents duplicate slots after app reinstall and supports owner revocation. |

### Data Types Explicitly NOT Collected
- **Location:** `No`
- **Photos and videos:** `No` *(Camera permission is used strictly in-memory by `mobile_scanner` to decode a 6-digit pairing QR code; no images or frames are saved or transmitted.)*
- **Contacts / Call logs / SMS:** `No` *(Tapping **Call** only opens the system dialer intent with the selected number.)*
- **Files and docs:** `No` *(PDFs are generated locally on demand and only exported to user-chosen Downloads or Share targets via Android SAF / `share_plus`.)*
- **App activity / Crash logs / Web browsing / Diagnostics:** `No` *(No third-party analytics or crash reporting SDKs.)*

---

## 3. Declared Permissions Reference (if Play Console prompts)

| Permission | Declared in | Justification |
| --- | --- | --- |
| `INTERNET` | `AndroidManifest.xml` | Connects paired phones to Google Firebase Authentication & Cloud Firestore over HTTPS, and opens public Privacy / Deletion pages in the browser. |
| `CAMERA` | `AndroidManifest.xml` | Requested only when the user taps **Scan QR** on the Pairing screen to scan the Windows desktop app's pairing QR code. Typing the 6-digit code works without camera permission. |
| `POST_NOTIFICATIONS` | `AndroidManifest.xml` | Requested only if the owner enables **Due EMI Alerts** in Settings for local on-device scheduled morning reminders. |
| `RECEIVE_BOOT_COMPLETED` | `AndroidManifest.xml` | Re-schedules local morning due reminders on device reboot when **Due EMI Alerts** is enabled. |

---

## 4. Main Store Listing (`Grow users → Store presence → Main store listing`)

- **App name:** `Showroom Pulse`
- **Default language:** `English (United States)` (or `English (United Kingdom)`)
- **Short description** *(75 characters — limit 80)*:
  ```text
  View showroom motorcycle stock, sales, schedules and reports on your phone.
  ```
- **Full description** *(copy-paste; Play-Store-safe)*:
  ```text
  Showroom Pulse is the mobile companion for motorcycle dealership owners who manage their showroom with the Showroom Pulse Windows desktop software.

  Keep your showroom overview in your pocket wherever you go — read-only, organized, and available even when you are offline.

  Key Features:
  • Live Showroom Summary: View daily sales totals, cash availability across capital pools, units in stock, and upcoming installment schedules.
  • Stock & Bike Details: Search motorcycles by maker, model, engine number, or chassis number, filter by availability or condition (New / Used), and check dealer/customer document tracking status.
  • Installments & Schedules: Track today's due, upcoming, overdue, and completed contracts with full schedule timelines and entry history.
  • Customer Directory: Look up customers quickly by name, phone number, or masked ID, open linked bikes and contracts, and dial directly using your phone's dialer.
  • Capital Pools & Reports: Review Personal, Partnership, Other, and Reserve pools, period summaries, expense breakdowns, and showroom activity history.
  • Alerts & Local Reminders: Stay notified of due and overdue schedules with optional local morning notifications.
  • PDF Reports: Preview, save to Downloads, or share clean multi-page PDF statements and showroom summaries directly from your phone.
  • Offline Encrypted Cache & App Lock: View your last synced snapshot offline inside AES-GCM encrypted storage, protected by an optional App Lock PIN.
  • Safe Read-Only Companion: All record edits stay securely on your showroom computer. Pair phones via 6-digit code or QR and revoke access anytime from Windows.

  Includes an offline Demo Mode so you can explore every screen immediately before pairing with your showroom computer.
  ```
- **App category:** `Business`
- **Tags:** `Business`, `Productivity` (up to 5 optional tags matching inventory/business management)
- **Store listing contact details:**
  - **Email address:** `moazzamsamoo819@gmail.com`
  - **Website:** `https://showroompulse.web.app/`
  - **Phone number:** Optional (leave blank or enter your official developer phone number)

### Graphics Assets Checklist
- **App icon:** `512 × 512 px` PNG (`32-bit`, up to 1 MB) — generate cleanly from [app_logo.jpeg](../../mobile/assets/app_logo.jpeg)
- **Feature graphic:** `1024 × 500 px` PNG/JPEG (can pair the Showroom Pulse logo with [background.png](../../assets/background.png))
- **Phone screenshots:** At least `2–8` screenshots (`16:9` or `9:16`, min 320px, max 3840px; `1080 × 2400` or `1080 × 1920`) captured from **View Demo → Start Demo** so no real customer data appears in store visuals (Welcome/Demo, Home KPIs, Stock, Installments, Reports, PDF Preview).

---

## 5. Release Rollout (`Testing → Closed testing` / `Production`)

1. If Google prompts for **Play App Signing**, accept **Use Google-generated key** (recommended). Google stores the final distribution key and uses your `upload` keystore (`SHA256: 20:75:29:...`) to verify your uploads.
2. Upload **`mobile/build/app/outputs/bundle/release/app-release.aab`**.
3. **Release name:** `1 (1.0.0)`
4. **Release notes (`<en-US>`):**
   ```text
   Initial release of Showroom Pulse for Android:
   • Pair securely with your Showroom Pulse Windows desktop app via QR or 6-digit code
   • View stock, cash & installment sales, customer records, capital pools, and reports
   • Preview, save, and share PDF statements and summaries
   • Offline AES-GCM encrypted snapshot viewing, optional App Lock PIN, and built-in Demo Mode
   ```
5. **Account note (Personal Play Console accounts created after Nov 2023):**
   Run **Closed testing** with at least **12 opted-in testers continuously for 14 days** before applying for Production access, OR if using an Organization Play Console account, submit directly to Production after completing `App content` and `Main store listing`.
