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

## Pre-submission name and privacy check

- **App name.** Public Google Play searches on 2026-12-09 for Showroom Pulse, ShowroomPulse and Show Room Pulse in Pakistan and the US found no exact-name public app listing. Other Pulse results appeared. The package's public detail URL returned HTTP 404 in both regions. These are public search results. Verify package ownership in your Play Console and check trademark records for your release markets if you need name clearance. [Google Play search](https://play.google.com/store/search?q=Showroom%20Pulse&c=apps&hl=en&gl=PK) · [WIPO Global Brand Database](https://www.wipo.int/en/web/global-brand-database)
- **Student credits.** Use Showroom Pulse and the verified developer identity in the listing. Confirm permission for use of the UOS/IMCS marks in the public build and store screenshots. Present the institution in the student project credits. [Google Play impersonation policy](https://support.google.com/googleplay/android-developer/answer/9888374)
- **Privacy and deletion.** The corrected pages were deployed to Firebase Hosting on 2026-12-09. Both public URLs returned HTTP 200 and matched the updated source. The pages describe Firebase and QR scanner diagnostics, temporary PDF copies, billing and trial record retention, and when the cache clears after an offline phone reconnects. Verify receipt of the support email and complete a deletion on a disposable workspace before submission. [Privacy Policy](https://showroompulse.web.app/privacy/) · [Account Deletion](https://showroompulse.web.app/account-deletion/)
- **Reviewer access.** Section 1.2 describes the private link for the live sample showroom. Confirm the flow on the Play-installed build before submitting.
- **Store screenshots.** Use Demo or test showroom data. Say that Android lets owners view synced records, save reports and get reminders. Record sales and payments on Windows. Any PDF screenshot should distinguish a Demo preview from live export in its copy.
- **Payments.** Android displays the plan and directs owners to Windows with informational text. Keep the Android listing and app aligned with this companion flow. Review any future purchase link before adding it. [Google Play Payments guidance for consumption-only apps](https://support.google.com/googleplay/android-developer/answer/10281818)

## 1. App Content (`Policy and programs → App content`)

### 1.1 Privacy policy
- **Privacy policy URL:** `https://showroompulse.web.app/privacy/`

### 1.2 Sign-in details

The private review link gives access to **Showroom Pulse Review Motors** (`ws-dp39d1e581`) using the existing Android pairing screen. The page generates a new code for each fresh install and approves that phone through Firebase. The sample trial ends on 2027-12-24. Keep the review workspace available for later reviews. [Google Play reviewer access requirements](https://support.google.com/googleplay/android-developer/answer/15748846)

On 2026-12-09, Chrome authenticated through the live private page and two independent anonymous phone sessions completed the production pairing protocol and read all 11 sample records. The installed Play build still needs the on-device walkthrough below.

1. In Play Console, open **Sign-in details**, choose **Yes**, then select **Add details**.
2. Set the name to `Showroom Pulse Review Motors`. Leave username and password blank because the reviewer opens the invitation in the browser.
3. Paste the text below into **Any other information**. Replace `[PRIVATE LINK]` with the entire URL from `%USERPROFILE%\.showroom_pulse\reviewer-invite.txt`, including the fragment after `#`.

   ```text
   Open [PRIVATE LINK]. Tap Get pairing code. In Showroom Pulse, tap Enter Pairing Code and enter the code. Return to the same browser tab and tap Approve test phone. Back in the app, tap Check status if needed, then Continue to App Lock > Skip. Open Reports to test PDF Save/Share. For a fresh install, use the same link to get a new code. No payment or Windows PC is required. If the link cannot be reached, tap View Demo > Start Demo on the Welcome screen to explore built-in sample data.
   ```

4. Test from the Play-distributed Android build on a fresh install with the PC off. Use the same link on a second fresh install, wait at least 30 seconds between code requests, and verify live sync and PDF Save/Share. Complete the full-access checkbox once the on-device checks pass.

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
| **Personal info** | **User IDs** | `App functionality`, `Account management`, `Security / fraud prevention` | Anonymous Firebase Auth UID assigned to the paired phone to authorize read-only access under `workspaces/<ws>/members/<uid>`. |
| **Device or other IDs** | **Device or other IDs** | `App functionality`, `Account management`, `Security / fraud prevention` | Hashed Android device identifier (`PhoneId` via `android_id` / SHA-256) and device model name so Windows pairing prevents duplicate slots after app reinstall and supports owner revocation. |
| **App activity** | **App interactions** | `Analytics` | ML Kit reports scanner usage events. |
| **App info and performance** | **Diagnostics** | `Analytics` | ML Kit reports scanner performance, timing, and errors. |

For Android build 1, select the five data types above in Step 3. Customer phone numbers, addresses, CNICs and financial records are downloaded from Windows-origin cloud records. The Android app does not send these records back to the cloud. Dialing a customer and exporting or sharing a PDF are user-initiated. Keep these business records covered in the privacy policy. Recheck **Email address** if a future Android build adds email/password sign-in. [Google Play collection and sharing definitions](https://support.google.com/googleplay/android-developer/answer/10787469)

### SDK disclosures to include in the final answers

- **Firebase Authentication.** Account for automatically collected IP address, Firebase Android App ID, user agent strings and the anonymous Firebase UID. Check the actual purposes and categories against the form. [Firebase Android disclosure guide](https://firebase.google.com/docs/android/play-data-disclosure#authentication)
- **Google ML Kit QR scanning.** The Android build includes ML Kit barcode scanning through `mobile_scanner`. Review **App info and performance → Diagnostics**, **App activity → App interactions** where applicable to scan events, and **Device or other IDs** for the SDK's installation identifiers. Google documents technical data such as device/app information, installation identifiers, scanner events, timing and errors. Camera frames are processed on-device and the app sends the decoded code for pairing. [ML Kit Data safety disclosure](https://developers.google.com/ml-kit/android-data-disclosure)

### Data Types Explicitly NOT Collected
- **Location:** `No`
- **Photos and videos:** `No` *(Camera permission is used strictly in-memory by `mobile_scanner` to decode a 6-digit pairing QR code; no images or frames are saved or transmitted.)*
- **Contacts / Call logs / SMS:** `No` *(Tapping **Call** only opens the system dialer intent with the selected number.)*
- **Files and docs:** `No` *(PDFs are generated locally on demand and only exported to user-chosen Downloads or Share targets via Android SAF / `share_plus`.)*
- **Web browsing and crash reporting:** No browsing history or dedicated crash reporting SDK was found in the reviewed app code. Evaluate SDK scanner events and diagnostic data using the disclosure section above.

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
