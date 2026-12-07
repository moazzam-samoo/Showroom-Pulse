# Showroom Pulse Mobile R1 UI Master Prompt

## Reference review

The supplied [Mobile App UI folder](<../../Mobile App UI/>) has **52 reference files**. There are 45 PNG exports at **390 × 884** and seven HTML prototypes. They cover IDs 01–46. Screen 25 has six wizard step files, and screen 28 also has a separate Collect Payment sheet. All PNGs and HTML prototypes were reviewed for this brief.

| Reference finding | R1 implementation decision |
| --- | --- |
| 01–16 and the read-only versions of 19–20, 27–28, 30–31 and 44 make up the plan's 23 referenced IDs. | Build **22 usable screen families**. Exclude 07, which shows a staff invitation, from the owner-only prototype. Keep 08 as the single-workspace choice or unavailable state. The PDF preview is an additional shared view. |
| 08 shows a second workspace, multiple branches and a manager. 09 uses an app-lock layout for Device Access. | Show the single owner and Saddar context in 08. Use 09 for approval, denied access and pairing status. Carry its PIN setup composition into the setup variant of 10. |
| 19 shows Add Bike and In Transit. 20 shows Transfer and Sell Bike. 27–28 show Collect and Collect Payment. | Rebuild their layouts as read-only R1 versions. The 28 Contract Detail reference is included, and the separate Collect Payment sheet stays in the later release. |
| 31 has a CNIC and sale-agreement document button. The R1 plan defers synced photos and private attachments. | Show masked sample identity details and the separate R1 customer statement. Photos are not synced in R1, so every bike, customer and CNIC image is a **placeholder** (icon or initials), never a sample photo. |
| The latest supplied screens have a white canvas, navy-filled primary buttons, navy card tints and cyan highlights. The older mobile design system shows white outlined primary actions. | Use the supplied exports as the visual reference for this prototype. Preserve their navy-filled primary and white outlined secondary hierarchy. Use the design system for accessibility, spacing and additional states. |
| PDF download destinations were specified after the original screen designs. | Add one reusable preview with mock save/share states, accessible from Reports, Stock, Contract Detail, Customer Profile and Investment. |
| The Windows Cloud side is built (2026-12-07): plan categories, eight subscription states, pairing with a phone limit, Turn off Cloud. | The phone screens show the same plan label, states and limits with fixture data, so wiring real data later changes no layout. |
| `25.6 · New Sale` has no file extension. | Later-release reference; rename it to `.png` in the folder. |

Release scope and behavior follow the [R1 implementation plan](../plans/multi-branch-sync-mobile.md#7-mobile-app), including [R1 PDF downloads](../plans/multi-branch-sync-mobile.md#r1-mobile-pdf-downloads). The [mobile design system](mobile-design-system.md) and [original screen prompt](mobile-figma-ui-ux-prompt.md) fill in states not shown in the exports.

## Start of master prompt

Implement the **Showroom Pulse Android R1 owner UI prototype** as a working Flutter app. Use the local `Mobile App UI/` folder as visual reference and the scope below. Deliver navigable Flutter screens with deterministic local fixtures, functional filters and forms, and mock success, failure and offline states. Everything on the phone is a preview of single-branch, owner read-only R1. Customer records, cash, sales and balances are sample data.

### Project and phase boundaries

- Use a **separate Android-first Flutter project** in `mobile/` if the repo has no existing mobile app. If a mobile project already exists, inspect and use it. Leave Windows app and admin entry points, Firebase rules and deployment files in their existing projects.
- Implement actual Flutter widgets and reusable layouts. Treat the PNGs as references for typography, placement and proportions. Use the included logo and bundled assets; the screen PNGs are design references and the seven HTML prototypes are later-release references. Use an offline runtime with no external fonts, image requests or web views.
- Follow the repo rules in [AGENTS.md](../../AGENTS.md): test first (write the failing widget test, watch it fail, then build), and end every Dart file with `// Authored by: Moazzam Samoo`. Set the Android `applicationId` to `com.showroompulse.mobile` now; it cannot change after the first Play upload.
- Depend on the pure-Dart package `packages/showroom_domain` (path dependency) for the installment schedule, remaining balance, contract status and pool math, even on fixtures, so phone figures match Windows exactly. Money is integer paisa in fixtures and formatted as `Rs` with lakh grouping.
- Keep this phase **UI only**. Use in-memory sample models and a small mock state controller for access, fixture data, connectivity, notifications, app lock and export previews. Firebase SDKs, Firebase Auth, Firestore, service accounts, live business data, background sync, push delivery, camera/biometric permissions, and actual file export are outside this phase. Account deletion, sign-in, pairing, recovery email, notifications and Save/Share are simulated interactions with truthful preview copy.
- Scope is one showroom, one branch and the Owner role. Use `Saddar` and the sample names consistently. The prototype can display connected, offline with cached sample data, offline without a sample snapshot, subscription grace, expiry and device revocation.
- Use **Home · Reports · More** as the three-tab shell. Home links into Stock, Installments and Alerts. More links into Stock, Installments, Customers, Investment, Settings and Account & Privacy. Preserve each tab's scroll and filter state when navigating back. Show the current branch as a label in authorized work screens.
- Build hosts for the 22 listed screen families, including sheet-based Demo, and one shared PDF preview with its recovery overlays. R1 has no staff invitation route. The Choose Showroom view handles one authorized showroom or explains lack of access. Use compact subscription and device summaries in Settings. Inventory creation, transfers, sale and invoice creation, collection, branch switching, staff management, tax edits, expenses and other later-release workflows are excluded.
- Keep `07 · Accept Invitation.png`, 17–18, 21–26 (including 25.1–25.6), the `28 · Collect Payment.png` sheet, 29, 32–43 and 45–46 as references for later phases. Screen 28 **Contract Detail** belongs in R1. The Tax summary inside Reports remains available as read-only information. Keep later-release buttons and dead-end links out of the R1 navigation.

### Visual system and implementation style

- Match the supplied white-first references. Base canvas is `#FFFFFF`. Ink and primary filled buttons use `#0F172A` with white button labels. Secondary buttons use white fills with navy outlines. Use pale navy card fill `#E8EDF5`, sparing cyan tint `#E0F7FA`, and cyan `#06B6D4` for selected indicators and progress. Use text and icon together for accessible status, with no palette changes per module.
- Use the official Showroom Pulse logo from the repository. Center it on Splash and Welcome and place it in the Sign In brand header. Use a small app bar, rounded outline icons, 16 dp page gutters, 12 dp cards, 8 dp controls and 48 dp minimum touch targets. Use platform Roboto or an existing local font, with tabular figures for amounts.
- Start from the 390 × 884 frames and validate layouts at 360, 390 and 430 dp, including a 390 × 844 viewport, device insets, large text and open keyboard. Use a scrollable body and dock only the current relevant action above the safe area. Keep header labels, extraction/selection lists and long formatted amounts readable without clipping.
- Implement shared components for app bar, shell, cards, list rows, amount summary, filter pills, labeled field, primary/outline actions, lock keypad, status, banner, empty/loading/error states, confirmation dialog, sheet and PDF preview. Use visible result and validation text. Match the supplied reference structure before adding detail.
- Use short motion for current interactions. Fade initial reveals around 160 ms, push details/back around 220 ms, transition setup steps around 200 ms, bottom sheets around 240 ms and updates around 120–160 ms. Respect reduced motion with simpler transitions and no delayed access. Maintain focus, screen-reader labels and meaningful labels for icons.

### R1 implementation matrix

Each row maps to its numbered reference in `Mobile App UI/`. Implement the visible UI, the linked actions and the stated alternate states.
Use plain English on mobile screens. Reserve release labels such as `R1` for project documentation. Label sample actions as examples so users can tell what happened.

| ID and screen | Build this screen and working flow |
| --- | --- |
| **01 Splash** | Center logo and name on white, then check the in-memory preview session. First launch → Welcome. Returning mock owner → Lock. Pending device → Device Access. Startup-failure fixture has Retry. |
| **02 Welcome** | Brand heading and short product sentence. **Sign In** → 05, **Enter Pairing Code** → 03, **View Demo** → 04. Privacy link opens the public-only variant of 16. |
| **03 Enter Pairing Code** | Type code and Try QR Code tabs, PC path (**Windows: Settings → Cloud → Pair a phone**) and six-digit input. Default shows the typing UI. A simulated scan reads the same payload the PC's QR holds, `showroompulse://pair?code=482910`, and fills the code; manual fallback stays. Show a **phone name** field (prefilled with a sample device name) because the PC shows it on Allow / Deny. A code works for 10 minutes and only once. Confirm mock code → 09, or show invalid, expired, already used, **phone limit reached** ("All phones on your plan are in use. Remove one on the PC.") and offline states. **Sign in instead** → 05. |
| **04 Demo Mode** | Bottom sheet from Welcome. **Start Demo** → 11 with a persistent **Demo · Nothing is saved** banner and an **Exit Demo** route. Demo parameters and state remain isolated from the mock-owner flow. Exit goes to Welcome. |
| **05 Sign In** | Email/password, show/hide, inline validation, progress, incorrect credentials and unavailable connection. Successful simulated owner access → 09/10 when applicable. A single known workspace can skip the chooser. Unassigned scenario → 08. Forgot password → 06. |
| **06 Password Recovery** | Email input, **Send Reset Link**, generic preview confirmation, mock resend and return to Sign In. Replace the reference's staff-invitation help with owner account guidance. No email is sent. |
| **08 Choose Showroom** | Preserve the reference's card layout with exactly one assigned showroom and **Saddar · Owner**. Skip this route automatically on a normal sign-in with one known showroom. Include **Not connected yet** → 03, access to saved data through App Lock, and the no-access states. |
| **09 Device Access** | Use a simple protected device card and primary action style from the reference. Show the phone name, "Waiting for the PC to Allow", manual **Check status**, denied ("The PC denied this phone"), revoked ("Removed on the PC") and switch account. Successful approval → 10. The screenshot's PIN and biometric controls run in 10's setup variant. |
| **10 App Lock** | Simulated four-digit PIN setup, confirmation, unlock, backspace, incorrect PIN and retry. Optional biometrics control remains a simulated UI setting with PIN fallback. On success restore an authorized mock route or Home. While locked show no business amounts, documents or previews. |
| **11 Owner Home** | Keep the screenshot's showroom title, Saddar + **"Updated from PC · 10 Dec, 4:12 pm"** label (the phone only knows what the PC last sent), bell, Today’s Sales, Available Cash and Due EMIs cards, Stock/Installments shortcuts and Recent Activity. Bell → 12; relevant amount or row opens authorized reports or contract detail. Unsupported invoice or collection rows can be informational. Variants: data older than a day ("The PC has not sent updates since …; open the app on the PC"), **Cloud turned off on the PC** (last data stays readable, labeled) and **online copy deleted** (no data, guidance to Go Online again on Windows). |
| **12 Alerts** | Date groups, unread marks, **Mark all read**, empty state and mock seen/unseen actions. Tap an EMI alert → 28. Back restores the alert list. No push registration. |
| **13 Reports** | Date/range control, Sales & Profit, Outstanding EMIs, Stock Valuation and Tax summaries. Provide working filter selection, chart labels and a tabular detail alternative. **Download PDF** opens shared preview for the selected report and filters. |
| **14 More** | Stock → 19, Installments → 27, Customers → 30, Investment → 44, Settings → 15 and Account & Privacy → 16. The owner and showroom identity remain visible. Route out of Demo through the shared banner/More action. |
| **15 Settings** | Show sample workspace, single branch and the Cloud plan as Windows shows it: category badge and label (**Max · 6 Months**), paid until and days left, and **phones used / limit** ("1 / 5"). Variants for all eight states: free trial, trial ending, unpaid, **payment being checked**, active, grace, expired and online copy deleted. Every renew or pay message says **"Renew on your Windows PC: Settings → Cloud"**; the phone shows **no prices, Pay buttons or purchase links** (Play policy, plan §14). **App Lock** → 10's settings/setup variant. Notification toggle updates mock preferences. Privacy → 16. Confirm Sign Out → Welcome. |
| **16 Account & Privacy** | Use a public Policy view from Welcome and the authorized Privacy screen from Settings/More. Show sample cached data, Clear cached documents confirmation, account deletion explanation, request confirmation, and mock success/retry. Use clear UI-only feedback and preserve fake showroom accounting records. |
| **19 Stock** | Search supported fixture maker, variant, engine or chassis. Use Available/Sold or New/Used filters as appropriate. Show a neutral bike-icon thumbnail (no photos in R1). Tap item → 20. **Download PDF** uses active stock filters. Exclude Add Bike, In Transit actions and transfer shortcuts from R1. |
| **20 Bike Detail** | Neutral bike placeholder (no photo in R1), make, variant, year, condition, asking price, authorized sample purchase cost and identifier/paper summary. Read-only. Back keeps the original search and filters. |
| **27 Installments** | Today, Overdue, This Week and All working filters. Cards show customer, bike, due date, installment amount and remaining balance. Card opens 28. Exclude Collect. |
| **28 Contract Detail** | Show verified balance, customer/bike links, terms, next due date, payment history and full sample installment schedule. **Download PDF** opens individual statement preview. No Collect Payment button or separate 28 collection sheet. |
| **30 Customers** | Search sample name, phone or masked CNIC data, then choose a row → 31. Show read-only owner context and No results variant. Display masked identifiers only. |
| **31 Customer Profile** | Masked contact information, read-only customer history and links to authorized bikes and contracts, plus **Download PDF** for the customer statement. Keep sensitive identity documents unavailable with a clear PC guidance state. If a Call button is retained, show a simulated preview action and send nothing. |
| **44 Investment & Capital** | Read-only invested, allocated, returned and available summaries with pool details and separate tax liability. **Download PDF** opens the capital summary preview. Exclude capital entry, edit and withdrawal. |

### Working mock entry paths

- **Demo path**. Splash → Welcome → Demo sheet → Demo Home. Every R1 read-only module is reachable. Keep the Demo banner visible, including on PDF previews. Exit resets the Demo session and returns to Welcome.
- **Owner sign-in path**. Welcome → Sign In → mock access → PIN setup/unlock → Home. Provide fixture credentials in the mobile project's README and use an email under `example.test`. Keep the UI email/password validation real while every identity result comes from the mock controller. Start the default preview at Welcome. An active in-memory owner session can show Lock when the app is backgrounded and then resumed. Do not persist any real or sample password on disk.
- **Pairing path**. A fixture such as code **482910** follows verification → pending approval in 09 → **Check status** → mock approved → PIN setup/unlock → Home. Model invalid length, unknown code, expired, used, denied, no connectivity and return to typing. Try QR Code fills the sample code and keeps manual entry available. Returning from declined/denied restores a usable next action.
- **Recovery path**. Forget password → submit email → generic **Preview: reset requested** → return to Sign In. Wrong PIN → inline message and available retry or **Sign in again**. Revoked access clears the in-memory owner view and returns to an access or sign-in state. Expired mock Cloud can still show the permitted cached read-only data and renewal guidance.
- **Navigation path**. Owner Home → Stock → Bike detail; Owner Home → Alerts → Contract Detail; More → Customers → Customer Profile → Contract; More → Investment; Reports → date filter → summary. Back from each detail restores the selected tab/list, query and scroll. Confirmed sign-out clears mock session and returns to Welcome.
- Exercise fixture scenarios through automated tests. Cover sign-in success/error, unassigned workspace, pending/denied/approved pairing, phone limit reached, online-like, cached offline, no cache, PC not updated for a day, Cloud off on the PC, online copy deleted, payment being checked, expired, loading, empty, retry and revoked states. Reviewers must be able to reach the happy paths using visible controls and documented sample values.

### R1 PDF preview and mock download

Build one **PDF Preview** route or full-height sheet, plus small mock Save and Share overlays. Match the selected single-branch snapshot and filters from the originating screen.

| Entry | Sample PDF content |
| --- | --- |
| Reports 13 | Selected Sales, Profit, Outstanding EMIs, Stock or Tax summary with specified data range/snapshot time and same values as the report |
| Stock 19 | Filtered Stock list with showroom, branch and snapshot date |
| Contract Detail 28 | One installment statement showing terms, paid history, remaining balance and schedule |
| Customer Profile 31 | One customer statement with authorized sample transactions and masked identity details |
| Investment 44 | Pool balances, applicable period, capital totals and separate tax summary where relevant |

Preview shows the document title, showroom, Saddar branch, relevant period, page count and **As of [sample date/time]** for cached data. Build the preview as local UI rendered from fixture data. Use **Save PDF** and **Share** in the simulated owner path. Save opens a mock location picker with cancel, simulated success and failed save/retry, and the screen labels the result as simulated. Share opens a local mock sheet and returns after dismiss. In Demo show sample preview and an explanation for disabled Save and Share. If no data snapshots exist, show the appropriate unavailable/retry state. No OS picker, filesystem writes, native sharing, actual PDF generation or print integration is required in this UI pass. Posted sale invoices and collection receipts are later-release documents.

### Sample fixture consistency

Use fixed synthetic records with stable identifiers and a fixed clock around **10 Dec 2026**. Keep separate fake-owner and Demo sessions. Create one fixture showroom such as **Sample Motors**, a Demo label such as **Showroom Pulse Demo**, one branch **Saddar**, and users **Ali Demo** and **Sara Demo** with masked identity/contact data. Use bikes like Honda CG125 and Honda CD70. Keep identifiers, status, amounts and back links consistent between Stock, Contract, Customer, Home, Reports and PDF preview. Compute visible counts from the fixtures rather than baking unmatched screen labels into the UI.

A sample contract may reuse the design figures **Rs 1,28,000 gross**, **Rs 38,000 upfront** and **Rs 90,000 verified remaining over six Rs 15,000 EMIs**. Render the full sample schedule. Show capital and tax as separate figures. Reports update using local data when the range changes. Display exact report values with PKR grouping. Simulated pull-to-refresh changes the mock load state and timestamp; it never presents fake remote status without the preview context.

### Build sequence and acceptance

1. **Foundation.** Locate or scaffold the Android Flutter project and establish the theme, official logo, shared widgets, fixture models and navigation shell.
2. **Entry and access.** Make Splash, Welcome, Demo, mock sign-in/recovery, pairing, workspace/access states and PIN setup/unlock functional.
3. **Read-only workspace.** Build Home, Alerts, Reports, More, Settings, Privacy and the seven read-only inventory/customer/financial screens. Wire every visible relevant control to mock actions.
4. **PDF and alternate states.** Connect all five preview entry points. Include loading, empty, filtered no results, offline cached/no-cache, retry, validation, access denied and revoked states appropriate to each screen.
5. **Verify.** Run Flutter analyze and widget tests from the mobile project. Run on an available Android emulator or device, or build a debug APK and report which runtime checks remain. Keep device-specific settings and local build output out of the repository.

Acceptance includes complete Demo navigation and exit, mock login and lock, typed pairing and mock scan fallback, single branch/owner scope, search and filters, tab/back preservation, stale or missing sample data, preview export and retry, and no R3 write actions. Check compact layouts, keyboard handling, long names, masked identities, larger text and reduced motion. Use deterministic widget tests for the entry paths and PDF launch from all five screens. Add or use golden comparisons if the mobile project has a golden test setup. Verify the prototype opens with networking disabled.

Deliver the working Flutter UI, a short mobile README with run steps and fixture credentials, the implemented screen-ID list, known deliberate differences from the exports and the actual verification results. Leave Firebase integration and real data wiring for the next implementation phase.

## End of master prompt
