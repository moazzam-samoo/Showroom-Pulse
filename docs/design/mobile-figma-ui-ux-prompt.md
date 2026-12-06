# Showroom Pulse Mobile Figma UI UX Prompt

Attach the [official logo](../../assets/app_logo.svg) or [JPEG preview](../../assets/app_logo.jpeg) and the [mobile design system](mobile-design-system.md) to your design tool. Paste everything between **Start of prompt** and **End of prompt**. The brief covers **46 mobile screen families**, their states and subflows, and six Windows companion frames with a Pay / Renew variant. [Release plan](../plans/multi-branch-sync-mobile.md#7-mobile-app)

## Start of prompt

Design **Showroom Pulse**, an Android-first app for motorcycle showroom owners and staff in Pakistan. Deliver editable Figma screens, a reusable component library, and linked interactive prototypes. Core work includes checking showroom activity, finding a bike or customer, tracking installments, and managing sales, collections and branches in later releases. Preserve the supplied logo's motorcycle mark, proportions and colors. Show the mark with **Showroom Pulse** on Splash, Welcome and Sign In. Use the compact mark for the launcher icon.

### Visual direction

Use a single white-first mobile theme with three base colors.

| Color | Value | Use |
| --- | --- | --- |
| White | `#FFFFFF` | Every page canvas, system bars, fields, sheets, dialogs and button fills |
| Windows card navy | `#0F172A` | Text, icons, outlines and the source color for card tint |
| Windows cyan | `#06B6D4` | Selected indicators, progress and occasional chart highlights paired with navy text |

Fill cards with **6% navy over white** (approximately `#F1F1F2`). Use 8% for pressed or selected surfaces where a second level is needed. Set opacity on the fill only so the card content remains fully legible. Use 12% navy for decorative dividers and 60% or deeper for an outline that defines a control. Derive shades from the three base colors. Preserve original colors in the official logo and any supplied product photos.

Give primary buttons a **white fill, 1.5 dp navy outline and navy label**. Keep a white base fill when pressed and show inset feedback. Secondary buttons use a thinner outline. Low-priority actions use navy text. Give a primary action emphasis through placement, width and weight. Use one primary button per decision. Use an icon, label and reason to make status and destructive actions clear. Avoid gradients, colored page backgrounds, multicolored status badges, heavy shadows and nested card grids.

Use **Roboto** throughout. Type sizes and line heights in dp are 28/34 display, 24/30 page title or key figure, 18/24 section, 16/22 field or button, 14/20 body and 12/16 supporting text. Use tabular figures in money columns, 16 dp page gutters and card padding, 12 dp card corners, 8 dp button and field corners, and rounded outline icons. Use a single-column phone layout with simple rows for routine items. Use cards to group meaningful amounts or a record summary. Display bike thumbnails where the data or synthetic demo provides them. Use a neutral outline placeholder where a photo is unavailable.

### Layout, navigation and accessibility

- Design the base phone at **390 × 844** logical units. Verify 360 and 430 dp widths, an open keyboard, large text, safe areas and 48 dp minimum targets. Make 800 dp tablet examples for Home, Stock/Bike Detail and Installments/Contract Detail.
- **R1 owner navigation** is **Home · Reports · More**. Home links to Stock and Installments and opens Alerts from the bell. More gives access to Stock, Installments, Customers, Investment, Settings and Account & Privacy. The live R1 owner uses one branch. Design 01–16 and read-only variants of 19–20, 27–28, 30–31 and 44. Staff invitation, multiple workspace and staff-role examples belong to later prototype paths.
- **R3 roles**. Owner, manager and sales/cashier navigation uses **Home · Stock · Sales · Installments · More**. Recovery uses **Home · Collect · Customers · More**. Accountant uses **Home · Reports · More**. Show authorized destinations. Resolve branch and role before presenting protected records or deep links.
- Show the branch and compact sync status on work screens. Use a fixed label when only one branch is available. Later branch picking has an **All Branches** read-only scope. Select a permitted branch before starting a write and keep the record branch visible on detail. Protect a draft when its context changes.
- Keep visible labels, screen-reader names, a visible focus outline and inline errors. Place bottom actions above the keyboard and system inset. Back restores search, filters and list position. Preserve typed input on retry. Provide a discard or save-draft decision where appropriate. Keep business data hidden while locked, revoked or verifying a workspace change.
- Use concise English, **Rs 1,00,000**, **10 Dec 2026**, and terms such as **installment**, **contract**, **EMI**, **collection** and **Borrowed Capital**. Show operational amounts and the current Cloud plan status. Keep subscription prices, purchase and renewal actions on Windows. Expiry copy reads **Renew from your showroom's Windows app**.
- Request camera permission only when the user taps **Scan QR** for pairing. Manual pairing is always offered. Type CNIC, engine and chassis numbers. Use the system dialer for calls and system share for reminders or receipts. Viewer access for existing documents depends on release, role and branch.

### Motion and prototype rules

Use motion to show entry, a change of screen or a state transition. Link every family with an entry and a back, success or recovery route. Annotate the trigger, motion, duration and destination in Figma.

| Motion | Use |
| --- | --- |
| **Reveal** | Dissolve over 160 ms. Optionally rise 4–8 dp once for an entry panel. Reveal the whole layout together. |
| **Push** | Fade with an 8–12 dp forward offset over 220 ms for details or entry screens. Reverse on back and restore parent state. |
| **Step** | Smart Animate over 200 ms for a wizard. Keep the header, progress and action area stable as the body moves. |
| **Sheet** | Bottom-up over 240 ms with a subdued navy scrim. Cancel reverses motion and returns focus to the trigger. |
| **Update** | Crossfade affected rows, values, results or state labels over 120–160 ms. Keep layout and scroll position stable. |
| **Confirm** | Reveal the acknowledged outcome and one icon over 180 ms. Pair it with explicit text. |
| **Press** | Use an inset feedback state for 80–120 ms. Progress stays within the same control width and announces what is happening. |

Start-up and transactions advance when authorization, data or a recorded outcome is available. Motion is feedback. For **Reduce Motion**, use an instant change or a fade up to 100 ms with no sliding, scaling, counting or animated skeleton. Avoid loops and decorative delays. A scanner frame can use a single brief focus indicator.

Use a labeled state for **Synced**, **Offline**, **Draft**, **Waiting for branch PC**, **Cash received · Pending sync**, **Posted**, **Needs attention**, **Read-only** and **Demo**. Distinguish authorized cached data from offline with no cache, an empty list from no search results, and a locally recorded payment from a verified balance. Preserve the last sync, branch, receipt reference and next permitted action where useful. Build first-loading, retry, validation, empty, disabled, denied and revoked variants where applicable. Use **Demo · Nothing is saved** and **Exit Demo** on all Demo routes.

### Screen inventory

Create one editable base frame per screen ID. The ID is a Figma label. Add the listed sheets, wizard steps and state variants as frames or component variants.

#### Entry, access and owner workspace

| Screen | Layout and flow | Motion and feedback |
| --- | --- | --- |
| **01 · Splash** | Official mark centered on white. First launch → 02. Returning authorized user → 10 → 11 or authorized last route. Pending access → 09. A startup error offers Retry and authorized cached entry if available. | Reveal the logo once and Push to the resolved route. Fade in only the retry region on failure. |
| **02 · Welcome** | Logo and one line explaining Cloud access. **Sign In** → 05, **Enter Pairing Code** → 03, **View Demo** → 04. Privacy → 16 public policy variant. | Reveal the choices together. Push to sign-in/pair and Sheet to Demo. |
| **03 · Enter Pairing Code** | Two options, **Scan QR** and **Type code**. Scan asks for camera permission on tap. Type six digits from Windows, valid for 10 minutes. Request → 09, or approved summary of workspace, branch and role → 10. Include wrong, used, expired, denied camera and offline states. **Sign in instead** → 05. | Update scanner/keyboard panels and errors in place. Stop camera on exit. Confirm the approved summary, then Push. |
| **04 · Demo Mode** | Sheet explains sample data. **Start Demo** → 11 in R1 read-only mode, including all four read-only lists. **Exit Demo** clears the demo session → 02. Use synthetic local data. | Sheet in/out. Reveal the Demo shell and banner as one set. Fade back to Welcome. |
| **05 · Sign In** | Email, password, show/hide and **Sign In** → 08, 09 or 10 as applicable. **Forgot password?** → 06. First login uses a connection. Show invalid, blocked, rate-limited and network states inline. | Press and keep in-button progress. Update errors. Push after access is resolved. |
| **06 · Password Recovery** | Email → **Send reset link** → generic confirmation, even for an unknown account. Resend and **Back to Sign In** → 05. | Confirm in place. Update resend availability. Reverse Push on return. |
| **07 · Accept Invitation** | Later staff route. Show showroom, inviter, branch and role. **Accept** → 09 or 10. Expired offers the contact-owner route. Already accepted leads to sign-in or authorized scope. | Reveal summary. Update the result banner and Push on acceptance. |
| **08 · Choose Workspace** | Authorized showroom rows show branch/role. Skip picker for one eligible workspace. Offline labels cached freshness. **Not connected yet** → 03. Include offline Windows edition and access-removed variants. Choose → 09 or 10. | Reveal choices once. Update selection and Push once verified. |
| **09 · Device Access** | Device name, requested access, **Request access** where applicable, pending instructions, Refresh status and Switch account → 05. Approved → 10. Denied or revoked offers recovery guidance. | Update status card. Confirm decision. Remove protected content immediately when access is lost. |
| **10 · App Lock** | PIN setup, confirmation and unlock. Include optional biometrics and PIN fallback, wrong PIN, temporary lockout and sign-in recovery. Unlock → authorized last route or 11. | Step between setup and confirmation. Update validation without shake. Reveal protected content after successful unlock. |
| **11 · Home** | Today’s Sales, Available Cash and Due EMIs. Stock → 19, Installments → 27, bell → 12. R3 adds branch overview → 17, role shortcuts and Needs Attention → 35. Recovery variant shows assigned work and verified/pending totals. | Reveal summary groups once, Update figures when scope or freshness changes, Push to drill-down. |
| **12 · Alerts** | Date groups with unread and resolved markers. Due EMI → 28, later transfer → 23, approval → 34. Empty state and read/unread. | Update read markers. Push to record and preserve list position on back. |
| **13 · Reports** | Date filter and branch scope where allowed. Sales, Profit, Outstanding EMIs, Stock and Tax. Each chart has a labeled table/list equivalent. **Download PDF** opens a preview of the selected report and filters. | Sheet filters, Update results, Push to the PDF preview. |
| **14 · More** | R1 links to Stock 19, Installments 27, Customers 30, Investment 44, Settings 15 and Account & Privacy 16. Later show eligible work, branch administration and account shortcuts from the route map below. | Update selected navigation indicator. Push on a row and retain scroll on back. |
| **15 · Settings** | Profile, lock → 10, notifications, device and subscription summary. Account & Privacy → 16. Show detailed Devices 39 and Subscription 40 where available. Sign out → confirmation, pending-work recovery if needed, then 02. | Sheet confirmations. Update toggles. Fade to Welcome after sign-out. |
| **16 · Account & Privacy** | Policy, cached content, Clear cached documents and Request account deletion. Explain account/device effects and retained business records before confirmation. Show request received or retry. Welcome opens policy-only mode. | Push to policy, Sheet confirmations and Confirm the acknowledged request. |

#### Inventory, sales and collections

| Screen | Layout and flow | Motion and feedback |
| --- | --- | --- |
| **17 · Branch Overview** | Branch, sales, cash, stock, overdue and last sync. Scope picker, report → 13 and attention → 12 or 35. All Branches remains read-only. | Sheet picker, Update summary values together and Push to detail. |
| **18 · Search** | Search bikes, customers, permitted contracts and receipts. Open results → 20, 31, 28 or 26/29. Mask IDs and label limited cached results. | Focus search on open, Update results, Push to the record and restore query on back. |
| **19 · Stock** | Search maker/variant, engine or chassis. Row shows model, year, price, status and branch. Filter Available, In Transit, Sold, New and Used as applicable. Tap → 20. **Download PDF** previews the filtered Stock list. Permitted R3 **Add Bike** → 21. | Sheet filters, Update rows, Push detail or PDF and restore scroll. |
| **20 · Bike Detail** | Photo where available, identifiers, prices, papers and timeline. Gate purchase cost. In-transit shows destination and availability. Permitted R3 actions → 25 Sell, 22 Transfer or 21 Edit. | Push in. Update lifecycle state. Push into selected action. |
| **21 · Add / Edit Bike** | Branch, maker/variant, condition, year, color, typed engine/chassis, registration, prices and papers. Save → 20. Include duplicate, invalid and discard states. | Update fields/errors, Sheet discard and Confirm save. |
| **22 · Stock Transfers** | Incoming, Outgoing and In Transit. Show bike, From, To and state. **New Transfer** → choose source/destination and bike → 23. Tap existing transfer → 23. | Update segment/list; Step through new transfer and Push to detail. |
| **23 · Transfer Detail** | Requested → dispatch → in transit → type and verify identifiers → receive. Add cancel, return, offline hold and mismatch. Show transfer value and inter-branch due separately from actual cash. | Sheet confirmations; Update timeline after acknowledgment. Confirm receipt or return. |
| **24 · Sales** | Posted, Draft and Needs Attention by branch and date. Tap → 26, **New Sale** → 25 and allow a permitted draft to resume. | Update filters and result groups, Push to detail or wizard. |
| **25 · New Sale** | Six steps below. Start from 20 or 24 after branch resolution. Review → 26 as posted, draft or waiting for PC. | Step forward/back. On stale bike return to selection with valid fields preserved. Confirm only the recorded outcome. |
| **26 · Sale Detail and Invoice** | Bike, buyer, tax snapshot, gross, collection, terms and papers. Posted → PDF/share. Draft → 25 or 35. Allowed cancellation request asks for reason. | Update status and available actions. Sheet cancellation and Push PDF. |
| **27 · Installments / Collect** | Today, Overdue, This Week and All. Show customer, bike, branch, amount and due date. Tap → 28. Recovery variants offer permitted Call and reminder actions. | Update filter/rows and Push to detail. Restore filters on back. |
| **28 · Contract Detail** | Verified outstanding, schedule and posted history. Pending in its own group. **Download PDF** previews the installment statement. R3 **Collect Payment** → collection sheet and 29. Permitted discounts or completion open review. | Update verified totals after sync, Sheet collection actions and Push to statement or receipt. |
| **29 · Collection Receipt** | Reference, amount, method, date, branch pair and state. Preview/share identifies provisional, posted or excess review. Back → 28. | Confirm local record. Update the pending result on acknowledgment. Keep reference visible. |
| **30 · Customers** | Search name, phone or authorized CNIC. Mask IDs in results. Tap → 31. Permitted R3 **Add Customer** opens typed form and duplicate check. | Update results, Sheet duplicate resolution and Push to profile. |
| **31 · Customer Profile** | Contact, bikes → 20, permitted transaction details and secure document viewer. **Download PDF** previews this customer's statement with masked identifiers. Owner combined branch history is later. | Update section, Push to record, viewer or PDF and restore previous position. |

#### Cash, administration and tax

| Screen | Layout and flow | Motion and feedback |
| --- | --- | --- |
| **32 · Cash and Day Close** | Scope by branch/date. Show expected cash, counted cash, difference, inter-branch dues and close history. Count → reason when required → review → close. Cash transfer/settlement shows source, destination and amount first. | Sheet dates/confirmations, Step through count/review and Update close history. |
| **33 · Expenses** | Category/date filters. Form has amount, category, date and note. Role gets Save Expense or Submit Request. Show insufficient cash and rejected reason. | Sheet filters, Push form, Confirm posted or submitted and Update list. |
| **34 · Approvals** | Device, discount, expense and cancellation groups. Tap shows operator, branch, reason and impact. Approve/Reject asks for required reason and returns to history. | Push detail, Sheet decision and Confirm recorded result. |
| **35 · Sync Center** | Pending, Needs Attention and Synced. Row shows action, branch, reference and time. Open detail, retry same reference, resolve stale stock or review excess cash. | Update rows with inline progress. Push to resolution. |
| **36 · Audit Log** | Read-only operator, action, branch, time and reference. Filter, then open permitted event/record. | Sheet filters, Update result and Push to detail. |
| **37 · Branch Management** | Branch list and add/edit. Name, code, address, province, allowance and primary PC state. Archive includes transfer or permission blockers. | Push edit, Sheet archive and Confirm the visible outcome. |
| **38 · Staff and Roles** | Invited/Active/Revoked. Invite → select role and branch → review permissions → sent. Existing staff → edit access or revoke. | Update statuses and Step through invite. Sheet revocation. |
| **39 · Devices** | Pending and approved devices with branch, last sync and primary PC designation. Review approval, revoke or reassignment. Show any pending-sync block. | Push details, Sheet decision and Update once acknowledged. |
| **40 · Subscription** | Current plan, period, applicable allowances, trial, grace, expiry and permitted export. Expired links to cached reports if authorized. Renewal happens on Windows. | Update the status and time checked, Sheet export and Push to cached reports. |
| **41 · Suppliers** | Search supplier, show branch and recent purchases where allowed. Select → 42. Permitted Add Supplier → typed form → 42. | Update results, Sheet short form and Push to detail. |
| **42 · Supplier Detail** | Contact, scoped batches and permitted existing invoices. Tap batch → 43. Open invoice in secure viewer. | Update scope, Push to selected batch or viewer. |
| **43 · Purchase Batch** | Create/edit/detail with supplier, branch, date, unit cost, typed bike rows and existing permitted evidence. Review exact totals. Flag duplicate IDs and insufficient funds. Save → 42. | Step supplier → bike rows → review. Update validation, Confirm save. |
| **44 · Investment and Capital** | Personal, Partnership, Other and Borrowed Capital. Show invested, allocated, returned and available. Tax liability gets its own row. R1 owner can **Download PDF** for the capital summary. R3 → pool ledger or capital in/out. | Update balances, Push PDF or ledger, Sheet entry and Confirm record. |
| **45 · Tax Settings** | Branch, **Apply Taxes**, 18% preset and editable tax rules. Basic Add/Edit asks for name and rate. Put applicable pricing, registration and specialized rules in Tax options. Include disabled, preview-only, validation and remove states. | Update switch/rules. Sheet Add, Edit, Remove. Preserve list position after save. |
| **46 · Tax Activity** | Filter branch/date. Show opening/closing liability, collections, cancellations and remittances. Drill down, export or record remittance with amount, date, class and reference. | Sheet filters/remittance, Update verified totals and Confirm the entry. |

### Linked transaction subflows

Connect later-release destinations from their normal entry points. Home opens Branch Overview 17 and global Search 18. More → Work links to Stock Transfers 22, Cash and Day Close 32, Expenses 33, Suppliers 41 and Investment 44. More → Administration links to Approvals 34, Sync Center 35, Audit Log 36, Branch Management 37, Staff and Roles 38 and Devices 39. Settings links to Subscription 40 and authorized Tax Settings 45. Reports links to Tax Activity 46. Resolve role and branch before showing the link or opening it directly. Back goes to the originating path.

Create a named frame for every step. Use consistent branch and progress headers, keyboard-safe bottom actions and preserved back state.

1. **25.1 Bike.** Select available stock in the specified branch. Show price and paper status. If the bike has been sold, resolve the conflict before proceeding.
2. **25.2 Customer.** Search/select an existing customer or enter a typed new customer. Review a permitted duplicate match inline.
3. **25.3 Payment Plan.** Choose Cash or Installment. Show price, discount, tax and gross. Installments show markup, down payment, upfront tax, amount due today, the remaining balance and EMI. Keep invalid amounts and approval requests at their fields.
4. **25.4 Witnesses.** Expand optional typed witness fields. Include Continue and Skip.
5. **25.5 Papers.** Choose handover status or promised date. Open calendar as a Sheet and show validation in place.
6. **25.6 Review.** Show branch, customer, bike and exact totals. Edit jumps to the affected step and returns with the recalculated quote. **Post Sale** when the needed authority and bike lock are available. **Save Draft** offline. A submitted request can show **Waiting for branch PC** on 26. A posted sale reveals the final invoice. A stale bike or tax quote sends the user to the affected step with other fields retained.

**28–29 · Collect Payment.** Sheet opens expected amount, editable amount, method, conditional bank/wallet reference, verified balance and applicable offline allowance. Step into a review with **Contract branch** and **Receiving branch** for an other-branch collection. Confirm local or verified result → 29. Offline cash has a provisional receipt reference. Update to Posted or excess under review after sync and keep the receipt reference visible. Share preview carries the same status. A verified balance and a phone's pending amount remain separate.

**22–23 · Stock Transfer.** Step source/destination/bike → requested. Dispatch → in transit → receiver verifies typed engine/chassis → received. Add blocked offline, mismatch, cancel and return states. Make the change to stock availability and the at-cost due visible in the appropriate views.

**32–34 · Cash and approvals.** Count cash → review difference and reason → close confirmation. Expense → direct save or review request → Approve/Reject → history. Cash transfer and settlement show actual cash changes and the amount owed in separate rows.

### R1 PDF download overlay

Use one white **PDF Preview** frame across Reports (13), Stock (19), Contract Detail (28), Customer Profile (31) and Investment (44). Open from **Download PDF**. Keep a readable file title, branch, period or snapshot date and page count. Use progress while generating, then **Save PDF** as the primary outlined action and **Share** as the secondary action. Save opens the Android system file picker. Successful write → **PDF saved** with **Open**. Cancel → preview. Failed generation or save → inline reason and **Try again**. Share dismissal returns to preview, and Back restores the originating filters and scroll.

Show **As of [last verified date/time]** in the preview and on the file generated from cached data. If data is missing, show the next sync step. Include an empty selection, multi-page preview, revoked access and a synthetic **Demo preview**. Keep save and share available only in the authorized owner flow. Reuse Push for the preview, Sheet for system actions, Update for loading/retry and Confirm only after save.

**Shared sheets and overlays.** Include branch picker, date and stock filters, QR permission/denied, manual code entry, expired access, update required, discard, duplicate match, discount request, cancellation reason, transfer receive review, secure document/PDF viewer, remittance, system share, sign-out with pending work and account deletion. Connect each to its trigger and provide a cancel/back and permitted recovery path.

### Windows companion frames

Keep the existing 1280 × 720 desktop appearance. Link W3 to mobile 03. The white-first palette applies to mobile.

| Frame | Flow |
| --- | --- |
| **W1 · Upgrade to Cloud** | Settings → Cloud → free trial or offered plan → Go Online. Display Windows pricing and applicable Lifetime discount. |
| **W2 · Go Online** | Account → verification email link → trial request or paid-first choice → approval → backup/upload/totals check → Connected → W3. Include rejected, failed and resumed steps. |
| **W2b · Pay / Renew** | Supporting variant. Choose method → transaction ID and optional attachment from a Windows file → waiting → accepted or reason and resubmit. |
| **W3 · Pair a phone** | QR, matching six-digit code and 10-minute timer, New code and Allow/Deny. Show requested device, paired and expired. Phone can scan or type. |
| **W4 · Cloud & Subscription** | Plan, period, sync, phones used/allowed, revoke, export and Turn off Cloud. R1 Turn off signs the PC out and retains its local data. |
| **W5 · Branch shell** | Branch picker, All Branches read-only, operator, sync state and branch operations. New entry asks for a permitted branch. |
| **W6 · Operator PIN** | Select staff → PIN → switched operator or wrong PIN/lockout → return to W5. |

### Store listing assets

Use the official 512 × 512 icon and a 1024 × 500 feature graphic. Design six R1 screenshots using local Demo data for Home, Stock, Installments, Customers, Reports and Investment. Captions describe the current release's capabilities and use the same product vocabulary.

### Prototype data

Use the showroom **Showroom Pulse Demo**, **Saddar** for R1, **Saddar / Latifabad** for later branch flows, and customers **Ali Demo** and **Sara Demo**. Use masked identity/phone data and sample Honda CG125 and CD70 records.

- Home shows Rs 3,10,000 in sales, Rs 12,40,000 available cash and 8 EMIs due. Example sales split in the later branch view is Rs 2,10,000 and Rs 1,00,000.
- Cash invoice shows Rs 1,00,000 price plus Rs 18,000 example tax, total Rs 1,18,000.
- Installment example has Rs 1,00,000 price, Rs 10,000 markup, Rs 18,000 tax and Rs 20,000 down. Gross **Rs 1,28,000**, today **Rs 38,000**, remaining **Rs 90,000**, six EMIs of **Rs 15,000**. Match Review, Receipt and Contract Detail. The example tax rate and basis are fixtures.
- Transfer shows one CG125 at Rs 1,00,000 cost from Saddar to Latifabad with the due shown outside drawer cash.

### Figma pages, components and prototype delivery

Create **Foundations**, **Components**, **Android 01–16**, **R1 Read-only**, **Android 17–46**, **States and Overlays**, **Tablet**, **Windows Companion**, **Store Listing** and **Flow Map and Prototype**. Name editable frames with ID, screen and applicable state, for example `28 Contract Detail / R1 Read-only` and `25.6 New Sale / Review / Offline`. Publish Auto Layout components and semantic variables for colors, fills, text, spacing, radii and motion.

Create variants for navigation, branch picker, header, row, card, input, button, badge, banner, stepper, timeline, sheet, dialog, lock, receipt and empty state. Use default, pressed, focused, disabled, loading, selected, error and permission variants where relevant. Start with **Welcome, Owner Home, Stock, New Sale Review and Collect Payment** to establish the visual pattern, then build all 46 families, the R1 read-only and access variants, and the Windows handoff.

Connect these paths and their relevant retries, back and permission variants.

1. First install → Welcome → Sign In or Pairing → device approval → App Lock → Owner Home.
2. Welcome → Demo → Home → Stock/Bike Detail → Installments/Contract Detail → Exit Demo.
3. Windows trial or paid-first → Connected → W3 code → phone pairing → approved, expired code or denied camera/manual entry.
4. Signed in with no showroom → pair. Returning owner offline → App Lock → authorized cached report.
5. Later staff invite → role/branch → approval → App Lock → role Home.
6. Stock → cash sale → Review → posted invoice → PDF/share. Offline installment sale → Draft → pending branch PC → Posted or Needs Attention.
7. Contract → offline collection → provisional receipt → Posted or excess review. Other-branch version shows both branches.
8. Transfer → dispatch → typed verification → receive. Link the mismatch, cancel and return alternatives.
9. Expense → approval/rejection → history. Day Close → count → reason/review → confirmed close.
10. Subscription grace → expiry → cached view → renewed status. Settings → Account & Privacy → request account deletion → received.
11. R1 Reports → select report and dates → Download PDF → Preview → Save PDF → PDF saved → Open. Include picker cancel, cached preview, missing snapshot and retry. Reuse the same preview from Stock, Contract Detail, Customer Profile and Investment.

Hand off a frame index for 01–46 and W1–W6, a connected flow map, motion timing and reduced-motion alternatives, and a per-ID checklist for loading, failures, permissions, caching and outcomes where relevant. Check widths, prototype back paths, role scopes, tap targets and the consistency of amounts and states across each flow.

## End of prompt
