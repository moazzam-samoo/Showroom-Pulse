# Showroom Pulse Mobile Figma UI UX Prompt

Attach the [Showroom Pulse vector logo](../../assets/app_logo.svg) and, optionally, the [app logo preview](../../assets/app_logo.jpeg) to your design tool. Paste everything from **Start of prompt** through **End of prompt** as one prompt. The file specifies **46 mobile screen families** and **6 Windows companion frames**, with variants, sheets, and six steps inside the New Sale flow. The first Android release uses screens 01–16.

The design follows the [Showroom Pulse design system](DESIGN_SYSTEM.md) and the [multi-branch implementation plan](../plans/multi-branch-sync-mobile.md#7-mobile-app) and the [user journey](../plans/multi-branch-user-journey.md). Keep the desktop references optional. Use them to recognize the brand and business workflows.

![Showroom Pulse official logo](../../assets/app_logo.jpeg)

## Start of prompt

Design the complete mobile UI and UX for **Showroom Pulse**, a professional motorcycle showroom ERP for Pakistan. Deliver an editable Figma design, a component library, and linked prototypes. Also deliver six Windows companion frames for the cloud setup that the phone pairing flow depends on, and Play Store listing graphics. Start with Android phones. Design the layout and navigation so the same Flutter product can support iOS and tablets later.

Showroom Pulse is used by showroom owners, branch managers, sales staff, cashiers, recovery agents, and accountants. It manages motorcycles, customers, cash and installment sales, EMI collections, suppliers, purchase batches, branch transfers, expenses, capital, tax, and reporting. The mobile app syncs with Showroom Pulse Windows. Its daily jobs are finding a bike, seeing what is due, recording a transaction, and knowing whether the transaction has posted.

### Brand and visual system

- Use the **supplied Showroom Pulse logo** as the source of truth. The mark is a navy and sky-blue stylized S with a motorcycle front inside it. Import the original SVG as an editable vector when available. The supplied JPEG is a fallback. Preserve the proportions, colors, and motorcycle detail. Use the mark with the words **Showroom Pulse** on Splash and Sign In. A compact mark is enough for the authenticated shell. On a dark screen, place the supplied light-background asset in a clean light container with clear space. Export an app-icon safe-area preview using the same mark.
- Use a calm, practical visual style. Prioritize amounts, status, branch names, and the next action. Use realistic motorcycle thumbnails for inventory and a neutral placeholder when no photo is available. Keep entry and finance screens typographic. Reserve decorative imagery for the brand preview, if needed.
- Use **Outfit** for display headings and key figures and **Roboto** for forms, body text, and navigation. Suggested mobile scale is 28/34 for display, 24/30 for page titles, 20/26 for section titles, 16/22 for labels, 14/20 for body, and 12/16 for supporting text. Money figures use tabular numerals where supported.
- Build Light and Dark color variables, semantic status variables, text styles, spacing, radii, and elevation. Use the actual app color values below.

| Role | Light | Dark |
| --- | --- | --- |
| Background | `#F3F4F6` | `#0A0E17` |
| Surface | `#FFFFFF` | `#0F172A` |
| Elevated surface | `#F9FAFB` | `#1E293B` |
| Primary action | `#0078D4` | `#06B6D4` |
| Primary text | `#111827` | `#FFFFFF` |
| Secondary text | `#4B5563` | `#CBD5E1` |
| Border | `#D1D5DB` | `#334155` |
| Success | `#16A34A` | `#10B981` |
| Warning | `#F97316` | `#F59E0B` |
| Error | `#DC2626` | `#EF4444` |

Use accessible foregrounds on accent fills. A dark ink foreground works for bright cyan. Pair status colors with icons and text. Use an 8 dp layout grid with 4 dp for fine spacing, 16 dp screen margins, 12 dp card radii, and 16–24 dp sheet radii. Use a consistent rounded-outline icon family. Prefer large, understandable action targets and visible field labels.

### Layout, navigation and accessibility

- Design the main phone set at **390 × 844** logical units. Demonstrate key screens at **360** and **430** widths with system safe areas. Create **800 px-wide tablet examples** for Home, Stock list/detail, and Installments list/detail. Use editable text, responsive Auto Layout, and reusable component instances.
- Persistent work screens show a branch picker where the role has a choice and a compact sync indicator. Transaction headers show the specific branch. **All Branches** is a reporting scope. Opening a transaction from it starts with branch selection.
- Owner, manager, and sales staff use **Home · Stock · Sales · Installments · More**. Recovery agents use **Home · Collect · Customers · More**. Accountants use **Home · Reports · More** in read-only mode. The first owner-only release (R1, read-only) uses **Home · Stock · Installments · Customers · More**, with Investment, Reports, Alerts and Settings under More. Hide actions the role can never use. A temporarily blocked action can remain visible with a short reason and a way forward.
- Use screen readers' logical reading order, descriptions for icon-only controls, visible focus, 48 dp touch targets, and layouts that tolerate larger text. Give numeric fields the numerical keypad and keep the action accessible when the keyboard opens. Use explicit labels and error text below each field. Design undo or confirmation for consequential actions and preserve drafts on back or interruption.
- **Store-safe copy.** No frame shows prices, a plan comparison, an upgrade or **Buy** button, or a link to purchase anywhere. This includes Demo, Subscription and expiry states. Renewal copy says: “Renew from your showroom's Windows app.” Describe installment features as records: use **installment**, **contract**, **EMI** and **collection**. Do not use **loan**, **credit**, **finance** or **financing** in UI copy, labels or store graphics.
- **Permissions.** In R1 the camera is used **only to scan the pairing QR** (owner decision 2026-12-05), asked when the owner taps **Scan QR**; everything else is typed by hand, and phones can always join with email/password or the typed 6-digit code. Later releases may ask for camera access only when the user starts a scan or photo, after a short explainer screen that says why (“Scan a CNIC or engine number”). **Call** opens the phone dialer and **WhatsApp** opens the share intent, so the app needs no SMS, call log or contacts permission. There is no background location.
- Launch copy is in English. Build with localization-friendly text widths and alignment. Format money as **Rs 1,00,000** and dates as **10 Dec 2026**. Use synthetic customers and masked identifiers. Never use a real CNIC photo, customer record, bank reference, or personal phone number as design sample data.

### Roles, branch scope and connectivity

Use the branch names **Saddar** and **Latifabad** in the prototype. Owners can see aggregate and branch-level financials. Branch managers operate their own branches. Sales staff use selling prices and assigned work. Recovery agents see assigned customers and collection data. Accountants view permitted reports without write actions. Mask customer documents and limit history based on the role and branch. Show branch scope on detail and approval screens as well as the dashboard.

Design the following statuses with distinct visual components and clear next actions:

| Status | What it means and what to show |
| --- | --- |
| **Synced** | Confirmed by the backend. Show a last-sync timestamp where users need to judge freshness. |
| **Offline** | The connection is unavailable. Announce the action this screen supports. For a sale it can say “You can save a draft.” For collection it can say “You can record cash received on this device.” |
| **Draft** | A sale is saved for later. The draft carries a reference and a summary. A final invoice is available after posting. |
| **Waiting for branch PC** | The sale request is queued for the branch to process. Show the branch and time submitted. Keep retry behavior idempotent in the handoff notes. |
| **Cash received · Pending sync** | Money was physically received and recorded on the phone. Show the device receipt reference and a pending mark. Keep the last verified contract balance explicit. |
| **Posted** | The sale or payment is applied to the showroom's records. The final amount, receipt number, branch, and posting time are visible. |
| **Needs attention** | Show the reason, affected record, and the next permitted action. Include a bike sold meanwhile, an unapplied overpayment, failed photo upload, and unavailable permission. |
| **Demo** | Sample data stored on the phone only. A persistent banner reads “Demo · Nothing is saved” with **Exit Demo**. Every save shows a demo confirmation instead of posting. No real workspace data is reachable. |
| **Read-only** | Cached authorized data can be viewed, with its timestamp. Actions that require an active entitlement or branch permission show a meaningful explanation. Preserve pending collection records for sync or authorized recovery. |

Support loading, empty, saved, error, no results, permission denied, network failure, and input validation states using shared components. Prefer simple skeletons and inline status over repeated blocking dialogs. Distinguish an empty result from an offline view that lacks a cached copy.

### Screen inventory

Create a named, editable base frame for **every screen family below**, with the necessary states as variants. Use the IDs for Figma handoff only. Generated UI copy should use the English titles. All steps and subviews mentioned below must be represented in the design. Dialogs, bottom sheets, and nested steps are additional frames or variants.

#### First Android release and shared entry screens

> **R1 scope (first Play Store release, owner decisions 2026-12-04/05):** owner only, read-only. Ship 01–05, 06 (password reset), 10–16, and the read-only variants of 19–20, 27–28, 30–31 and 44. Screens 07–09 (invitations, workspaces, device approval) and every action screen come with staff and multi-branch releases. Pairing shows a QR and a 6-digit code together; the camera is used only to scan that QR. EMI reminders are local notifications on the phone.

| ID | Screen | Layout, content and actions |
| --- | --- | --- |
| 01 | **Splash** | Center the official mark and name on the brand background. Route to Welcome, Device Access, App Lock, or Home according to the session. Provide a compact recovery state with **Retry** for startup failure and an authorized offline return path where cached access exists. |
| 02 | **Welcome** | First screen for anyone who installs the app without a session. Brand header and one line: “Showroom Pulse works with a Showroom Pulse Cloud account.” Three actions in this order: **Sign In** (primary), **Enter Pairing Code**, and **View Demo**. Footer links: **Privacy Policy**. No prices, plans or purchase actions. |
| 03 | **Enter Pairing Code** | Two tabs: **Scan QR** (camera view with a frame; camera asked only here, denied state offers **Type code**) and **Type code** (the 6-digit code from the showroom's Windows app), valid for 10 minutes, with **Sign in instead**. Variants: invalid code, expired code (“Ask for a new code on the Windows app”), already used, no connection, and success that shows workspace, branch and role before **Continue**. |
| 04 | **Demo Mode** | Entry sheet explaining that the demo uses sample data on this phone and saves nothing. **Start Demo** opens the Owner Home of **Showroom Pulse Demo** with the persistent Demo banner. All first-release screens work in Demo. **Exit Demo** returns to Welcome. This also gives the Google Play reviewer full access. |
| 05 | **Sign In** | Brand header, email and password with show/hide, **Sign In**, and **Forgot password?** (reset link by email). Include a “Too many attempts, try again later” state. Show invalid credentials, blocked account, no connection, and busy states. First sign-in needs a connection. Returning offline uses the app lock and cached authorization. |
| 06 | **Password Recovery** | Email or phone field, **Send reset link**, confirmation, resend, and return to Sign In. Keep confirmation copy safe when the entered account is unknown. |
| 07 | **Accept Invitation** | Workspace name, assigned branch, role, and inviting owner. **Accept** leads to access setup. Include expired and already accepted invitation variants. |
| 08 | **Choose Workspace** | Select among authorized showrooms with name, role, and branch context. Skip the route for a user with one workspace. Include cached-workspace states and these no-access variants: **Not connected yet** (“You are not part of a showroom yet. Ask the owner for a pairing code or an invitation.” with **Enter Pairing Code**), **Offline edition** (“This showroom uses the offline Windows edition. The mobile app works with Showroom Pulse Cloud.”), and **Access removed**. None of them offer a purchase. |
| 09 | **Device Access** | New phone, device name, **Request access**, waiting for approval (“The owner has been notified”), approved, and revoked variants. Offer **Refresh status** and **Switch account**. |
| 10 | **App Lock** | PIN setup, confirmation, unlock, and optional biometric toggle. Explain fallback when a biometric is unavailable. Hide business content while locked. |
| 11 | **Home** | Owner view shows Today’s Sales, Available Cash, Due EMIs, branch cards, and Needs Attention. Manager and cashier views emphasize available bikes, drafts, due work, and role-specific quick actions. Recovery view emphasizes assigned collections and today's credited/pending totals. Show the owner read-only variant for initial launch and the Demo variant with its banner. |
| 12 | **Alerts** | Due EMIs, transfer, approval, and sync items grouped by date. An item opens its related authorized record. Include empty, read, unread, and resolved states. |
| 13 | **Reports** | Date and branch filters, Sales, Profit, Outstanding EMIs, Stock, and Tax summaries. Use clear KPIs and simple charts with a table or list fallback. Share PDF when permitted. Show report scope, date range, and pending-data indication. |
| 14 | **More** | Role-filtered navigation grouped by Work, Cash & Accounts, and Account. Use readable labels with short subtitles only when they clarify the destination. |
| 15 | **Settings** | Profile, app lock, theme, notification choices, device, and subscription summary (current plan and status only, e.g. “Trial: 12 days left” or “Sync paused: renew from your showroom's Windows app”; never a price). Provide secure sign-out confirmation with pending-work handling. Link to **Account & Privacy**. |
| 16 | **Account & Privacy** | **Privacy Policy**, “What this app stores” (customer details, CNIC and bike photos, encrypted and visible only to permitted staff), clear cached documents, and **Request account deletion**. The deletion flow explains what is removed (this user's account and devices) and what stays (the showroom's business records belong to the owner), asks for confirmation, and shows a request-received state with the web address for deletion requests. An owner variant explains that closing the workspace is done from the Windows app. |

#### Branches, inventory and sales

> **R1 read-only (owner decision, 2026-12-04):** screens 19–20, 27–28, 30–31 and 44 also ship in R1 as read-only variants: same lists and details, no add, edit, collect or sale actions. Design that variant too.

| ID | Screen | Layout, content and actions |
| --- | --- | --- |
| 17 | **Branch Overview** | Branch name, sales, available cash, stock, overdue EMIs, and last sync. Owner can switch branches, open the branch report, and review attention items. |
| 18 | **Search** | Search bikes, customers, authorized contracts and receipts. Group results by entity, show branch tags, and indicate limited offline results. Mask identity numbers in result rows. |
| 19 | **Stock** | Search by maker/variant, engine, or chassis. Compact motorcycle cards show image, model/year, price, status, and branch. Filters include Available, In Transit, Sold, New, and Used. Authorized users see **Add Bike** (not in the R1 read-only variant). |
| 20 | **Bike Detail** | Photos, exact identifiers, selling price, dealer/customer papers, and lifecycle timeline. Show purchase cost to authorized roles. Actions include **Sell**, **Transfer**, and **Edit** where allowed. In-transit bikes have a clear availability message. |
| 21 | **Add / Edit Bike** | Maker, variant, condition, color, year, engine/chassis, registration, purchase and selling prices as permitted, photos, and paper promises. Include camera review, vehicle-identifier verification, duplicate identifier, and unsaved changes. |
| 22 | **Stock Transfers** | Incoming, outgoing, and in-transit segments. Rows show model, branch direction, expected receiver, and status. **New Transfer** is available to permitted roles. |
| 23 | **Transfer Detail** | Timeline for Requested, Dispatched, In Transit, Received, and Returned or Cancelled. Show source, destination, engine/chassis, at-cost value, and any inter-branch amount due. Design dispatch and verified receive confirmations, identifier mismatch, offline hold, and return. Keep stock movement and actual cash settlement separately labeled. |
| 24 | **Sales** | Posted, Drafts, and Needs Attention filters. Sale cards show bike, buyer, date, paid/upfront amount, and branch. **New Sale** starts the wizard. |
| 25 | **New Sale** | One wizard with six separately designed steps documented below. Keep the branch, progress, and next action visible. |
| 26 | **Sale Detail and Invoice** | Show posted or draft status, bike, buyer, tax snapshot, gross total, cash collected or installment details, papers, and permitted witnesses. Posted sales offer **View PDF** and **Share**. Include authorized cancellation request with reason and resulting history. |

#### Collections and customers

| ID | Screen | Layout, content and actions |
| --- | --- | --- |
| 27 | **Installments / Collect** | Tabs for Today, Overdue, This Week, and All. Cards show customer, bike, due date, amount, and branch. Recovery agents can **Call**, open a reminder, or **Collect** from assigned records. |
| 28 | **Contract Detail** | Summary for total, paid, overdue, verified outstanding balance and next due date. Show schedule, payment timeline and **Collect Payment**. Include permissions for discount, waiver, and completion. Show **Pending** collection separately from posted history. |
| 29 | **Collection Receipt** | Amount, method, date, receipt reference, contract and collecting branches, and payment status. Include **Cash received · Pending sync**, **Posted**, and excess payment under review variants. The provisional receipt identifies its status in both app and share preview. |
| 30 | **Customers** | Search by name, phone or CNIC within permitted scope. Rows show name, bike, status and due amount when authorized. Include new-customer entry, no match and shared-profile match. |
| 31 | **Customer Profile** | Contact, bikes, recent transactions, outstanding installments and documents. Owner can view combined history. Branch staff see their own authorized transactions. Show masked identifiers by default and an access-controlled document viewer. |

#### Finance, approvals and administration

| ID | Screen | Layout, content and actions |
| --- | --- | --- |
| 32 | **Cash and Day Close** | Branch cash position, money in/out, cash count and difference, and close history. Owner can initiate internal cash transfer or settle inter-branch dues. Use separate lines for actual drawer cash, pending settlement, and counted difference. |
| 33 | **Expenses** | Date/category filter, amount, receipt and status. Form includes amount, category, date, note and photo. Show **Submit Request** or **Save Expense** by role. Include insufficient available cash and rejected request with reason. |
| 34 | **Approvals** | Device access, discount, expense and sale cancellation. Each request shows operator, branch, amount and reason. **Approve** and **Reject** include the relevant impact and require reason where appropriate. |
| 35 | **Sync Center** | Queue by Pending, Needs Attention, and Synced. Each row shows operation type, branch, time, and next action. Include duplicate retry protection, failed attachment upload, sale draft conflict, and excess payment review entry points. |
| 36 | **Audit Log** | Read-only list of operator, action, branch, timestamp, and record reference. Add filters for time, branch, and action. |
| 37 | **Branch Management** | Branch list and add/edit detail variants. Fields include branch name, code, address, province, and primary PC status. Include archive, restricted access, and pending transfers that require attention. |
| 38 | **Staff and Roles** | Staff list, invited/active/revoked statuses, invite form and branch assignment. Show role summary, branch scope, and confirmation before role changes. |
| 39 | **Devices** | Approved and pending devices, associated branch, last sync, and primary-PC label. Include approval, revoke, and primary-PC reassignment with a clear pending-sync check. |
| 40 | **Subscription** | Workspace plan, period, active branch count/allowance, renewal or expiry, grace status, and export access. Show only the current plan, its period and its status. Do not show prices, a plan comparison, upgrade buttons or purchase links. Grace and expired variants say: “Renew from your showroom's Windows app.” |
| 41 | **Suppliers** | Name search, supplier cards, invoices and authorized add action. |
| 42 | **Supplier Detail** | Business/contact profile, branch-specific purchase batches and invoices. Authorized users can add a batch or review invoice evidence. |
| 43 | **Purchase Batch** | Create/edit/detail states for supplier, receiving branch, invoice, daily purchase date, cost and bike rows. Provide duplicate identifier, insufficient funds, save confirmation, and upload pending states. |
| 44 | **Investment and Capital** | Owner view of Personal, Partnership, Other and Loan pools by branch. Show invested, allocated, returned and available amounts. Include authorized capital in/out forms, confirmation, ledger history, and a separately labeled tax liability line. |
| 45 | **Tax Settings** | Branch selector, **Apply Taxes**, current rules and **Add Tax**. Basic rule requires name and rate. Put pricing mode, STRN and specialized rule fields under **Tax options**. Include the 18% preset, rule disable/remove, and preview-only case when federal registration information is missing. |
| 46 | **Tax Activity** | Opening and closing liability, collections, cancellations and remittances. Provide branch/date filters and export. Add a permitted **Record Remittance** sheet with amount, date, classification, reference, and confirmation. |

### Detailed transaction flows and overlays

**New Sale wizard.** Design six full-height step frames with a shared stepper, persistent branch header, and sticky primary action. Keep the amount due and save status visible when they affect the next action.

1. **Bike.** Search for available stock in the selected branch. Show price, papers and availability. A conflicting status sends the user back to selection with their customer details preserved.
2. **Customer.** Select an existing customer or add one. Use name, phone and optional identity/document inputs according to the current sale flow. Include camera crop, retake and manual confirmation of recognized fields. Use a defaulter indicator only where the record carries that flag.
3. **Payment Plan.** Choose Cash or Installment. Show entered price, discount, tax, and gross total. Installments also show markup, down payment, upfront tax, amount due today, remaining balance and EMI. Provide valid and invalid amounts, missing verified tax basis where applicable, and discount approval needed.
4. **Witnesses.** Optional expandable witness forms with name, contact and permitted identity photos. Include **Skip** and **Continue**.
5. **Papers.** Show handover status or promised date. Warn when an entered date is invalid.
6. **Review.** Show branch, bike, customer, collection today, gross amount, and the terms that still need review. Use **Post Sale** when a bike lock is available and **Save Draft** when the phone is offline. The state while waiting on the branch PC belongs on the Sale Detail route. An older draft that can no longer post shows **Needs Attention** and a recovery action. A posted sale enables the final invoice.

**Collect Payment.** From the contract route, use a short collection sheet. Prefill the expected installment with an editable amount. Let authorized staff choose Cash, Bank Transfer, JazzCash, or EasyPaisa and enter a reference for bank or wallet payments. Show the last verified balance, outstanding amount, amount now received, and any offline allowance relevant to the user. For collection at another branch, show **Contract branch** and **Receiving branch** before confirmation. After taking actual cash, provide a pending receipt even without internet. On sync, preserve the receipt and flag any excess for manager review. Show that the verified balance can differ from the pending phone entry.

**Additional overlays and variants.** Include branch picker, date filter, stock filters, operator switch PIN, camera permission/denied and scan review (later releases only), photo/document viewer, PDF and system share preview, discount request, sale cancellation reason, transfer receive confirmation, record remittance, inter-branch cash transfer, sign-out with unsynced work, and a reusable destructive-action confirmation. A permission denial offers the relevant recovery or request action.

### Windows companion frames

The phone pairing flow starts on the showroom's Windows app. Design these six frames at **1280 × 720** in the existing desktop style: left sidebar, the same tokens, light and dark. Name them W1–W6 on the **Windows Companion** page.

| ID | Frame | Layout, content and actions |
| --- | --- | --- |
| W1 | **Upgrade to Cloud card** | In Settings of the offline edition: benefits (phone app, branches, staff, sync), **Go Online**, and a note that the offline edition keeps working without it. Prices may appear here on Windows. |
| W2 | **Go Online wizard** | Five steps with a left stepper: 1 **Account** (showroom, owner, phone, email and password, or **Sign in**), 2 **Verify email** (“We sent a link to …”, **Send again**; moves on by itself after the click; a link, not an OTP), 3 **Free trial** (“15 days free: online copy and the phone app”, the trial length from the cloud, **Request free trial**, then “Waiting for approval”; a rejected request shows the reason and **Send again**), 4 **Upload & check** (backup progress, then a before/after totals table for stock, outstanding EMIs, cash pools and tax, and **Approve**), 5 **Connected** (**Pair a phone** opens W3). Include a failed upload with **Retry** that keeps the local data unchanged, and an offline state “Connect to the internet to see plans”. |
| W2b | **Pay / Renew** | Opened from the trial banner or W4: choose a plan (from the cloud), pay by JazzCash, EasyPaisa or bank transfer, type the transaction ID (required) and attach a receipt picture from a file (optional, no camera), then “Payment is being checked”; a rejected payment shows the reason and **Send again**. Plans list with prices (a Lifetime customer sees the discounted price next to the normal one). Banners: “Trial: N days left”, and after an unpaid trial “Sync stopped. Pay within N days or the online copy is deleted. Your data on this PC is safe.” |
| W3 | **Pair a phone / Add staff** | Choose role and branch (R1: owner phone only), then a large QR with the same 6-digit code under it, a 10-minute countdown, **New code** (renews both), and the caption “Scan this QR or type the code in the Showroom Pulse app on your phone.” Show waiting, paired (device name and role) and expired variants. |
| W4 | **Cloud & Subscription** | Settings section: plan, period, renewal date, trial days left, unpaid or expired status, **Pay / Renew**, branch allowance, devices list with primary-PC label and **Revoke**, **Export data**, and **Turn off Cloud**. The turn-off confirmation explains that this PC keeps all data and keeps working offline, phones stop syncing, and the cloud copy is kept for 90 days. |
| W5 | **Cloud app shell** | Top bar with branch picker (owner also sees **All branches**), sync indicator (Synced / 3 pending / Needs attention), current operator with **Switch**, and the offline banner. Sidebar adds Transfers, Cash & Day Close, Approvals (with a count badge), Sync Center and Audit Log. Show the **All branches** state where **New Sale** first asks for a branch. |
| W6 | **Operator PIN switch** | Dialog on a shared PC: staff list and a 4–6 digit PIN pad, wrong PIN and locked-for-a-minute states. The account stays signed in; only the operator changes. |

### Store listing assets

Create a **Store Listing** page: a 512 × 512 app icon, a 1024 × 500 feature graphic, and six phone screenshots built from Demo data (Owner Home, Stock, New Sale Review, Collect Payment, Reports, Sync Center). Captions describe record keeping for showroom staff, for example “Track stock, sales and installment collections across branches”, and say that a Showroom Pulse Cloud account is required. Follow the store-safe copy rules: no prices and no loan or credit wording.

### Prototype data

Use the workspace **Showroom Pulse Demo** and branch names **Saddar** and **Latifabad** throughout. Use fake bikes and customer names such as **Honda CG125**, **Honda CD70**, **Ali Demo** and **Sara Demo**. Mask identifiers in screenshots.

- Owner Home example. Today’s sales are **Rs 3,10,000** with Saddar at **Rs 2,10,000** and Latifabad at **Rs 1,00,000**. Available cash is **Rs 12,40,000**. There are **8 EMIs due**.
- Cash invoice example. Price **Rs 1,00,000**, example sales tax **Rs 18,000**, and total **Rs 1,18,000**.
- Installment example. Bike price **Rs 1,00,000**, markup **Rs 10,000**, down payment **Rs 20,000**, example tax **Rs 18,000**. Gross contract total **Rs 1,28,000**, upfront collection **Rs 38,000**, remaining **Rs 90,000**, and six EMIs of **Rs 15,000**. Keep tax outside the financed balance.
- Transfer example. One available CG125 moves from Saddar to Latifabad at **Rs 1,00,000** cost. Show Pending, In Transit, and Received individually. The internal movement has its own place in the branch history.

### Figma pages, components and prototype delivery

Create pages named **Foundations**, **Components**, **R1 Read-only**, **Android 01–16**, **Android 17–46**, **States and Overlays**, **Tablet**, **Windows Companion**, **Store Listing**, and **Flow Map and Prototype**. Keep all design-critical copy editable, use Auto Layout and legible layer names, and connect variable modes and component instances to the screen frames. Name base frames with their inventory number and screen title. State variants can use compact suffixes such as `/Offline` and `/Error`.

Build reusable components for navigation bar, branch picker, app header, sync indicator, status badge, KPI card, summary row, bike/customer/sale/EMI/transfer cards, search input, filter chips, amount field, labeled input, button, app lock, stepper, quote summary, timeline, permission state, sheets, dialogs, banners, and empty states. Include default, pressed, disabled, focus, loading, error, success, pending, and permission variants where they apply. Include selected/unselected tab states.

Build clickable paths for:

1. Splash → Welcome → Sign In → Device Access → App Lock → Owner Home → Reports → Branch filter.
2. Splash → Welcome → View Demo → Demo Owner Home → Stock → Bike Detail → Exit Demo → Welcome.
3. Windows Go Online wizard (free trial) → Pair a phone code → Welcome → Enter Pairing Code → Pairing success → App Lock → Owner Home (read-only) → Stock → Installments.
4. Staff phone (later release): Enter Pairing Code → Device Access waiting → Approved → App Lock → Staff Home.
5. Signed in without a showroom → Not connected yet → Enter Pairing Code.
6. Stock → Bike Detail → New Cash Sale → Review → Posted Invoice → Share.
7. Offline Installment Sale → Saved Draft → Sync Center → Posted or Needs Attention.
8. Recovery Home → Assigned Contract → Offline Collect → Pending Receipt → Posted Receipt.
9. Other-branch collection → Branch confirmation → Pending Receipt → Inter-branch amount due.
10. Outgoing Transfer → Dispatch → Incoming Transfer → Verify engine number (typed) → Receive.
11. Expense request → Owner Approvals → Approve or Reject → History.
12. Subscription grace notice → Read-only Home or Reports → Renewal status (no purchase action).
13. Settings → Account & Privacy → Request account deletion → Confirmation → Request received.

Start with high-fidelity approval frames for **Welcome, Owner Home, Stock, New Sale Review, and Collect Payment** in both themes. Then complete all 46 base frames, the six Windows companion frames, the wizard steps, and the state gallery. Hand off the frame index, flow map, token list, and annotations for branch permissions, actions that require internet, and draft/pending/posted behavior. Add an annotation for the Play Console reviewer access (Demo Mode, screen 04). Finish with a coverage checklist matched to screen IDs 01–46 and W1–W6.

## End of prompt
