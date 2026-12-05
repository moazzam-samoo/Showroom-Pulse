# Showroom Pulse Mobile Design System

Version 1.0 · Android-first · 4 December 2026

Use this specification for the mobile Figma library and the Flutter mobile screens. The Figma prompt supplies screen content and prototype paths. The implementation plan v3 supplies release scope, permissions and transaction behavior. The Windows design system supplies the shared brand. [Figma prompt](mobile-figma-ui-ux-prompt.md) · [Implementation plan v3](../plans/multi-branch-sync-mobile.md) · [Owner journey](../plans/multi-branch-user-journey.md) · [Windows design system](DESIGN_SYSTEM.md)

| Release | Mobile design scope |
|---|---|
| R0 | Platform foundation and Android build verification. |
| R1 | Screens 01–16. One showroom branch, owner-only live access, read-only work data, local Demo, and account actions. Navigation is Home · Reports · More. |
| R2 | Windows multi-branch operations. W1–W6 cover the connected setup and shell. R2 Windows operational screens have a separate design brief. |
| R3 | Screens 17–46. Multi-branch, staff roles, sales, collections, administration and tablet examples. |
| R4 | Billing lifecycle variants on mobile. Plan selection, payment and renewal actions live on Windows. |
| R5 | iOS platform adaptations and Urdu layout and bidirectional text review. |

## 1. Brand and visual hierarchy

- Use the original Showroom Pulse SVG as the master mark and the JPEG as a preview or fallback. Keep the navy and sky-blue motorcycle detail, proportions and original colors. Splash and Sign In use the mark with **Showroom Pulse**. Reserve the compact mark for the shell and icon. In Dark, use the existing light-backed mark on a light tile with at least 8 dp of padding. Verify the mark at small icon sizes and under launcher masks. [Official SVG](../../assets/app_logo.svg) · [JPEG preview](../../assets/app_logo.jpeg)
- Give the user’s next task visual priority. On a work screen, show the title and branch first, then amounts, status and the next action. Use one primary button per action group. Put lower-priority actions in a secondary row or labeled overflow menu.
- Use realistic bike thumbnails for Stock and a neutral bike placeholder for missing photos. Use initials for customer list avatars by default. Financial screens use typography, aligned figures and lightweight dividers. Alerts and status badges carry information that affects a decision.
- Draw rounded-outline icons on a 24 dp grid with a consistent 2 dp stroke. Use 20 dp icons inside chips and rows where space is constrained. Pair status icons and navigation icons with text. Provide an accessible name for every interactive icon.

## 2. Foundation tokens

Use a Figma `Color` collection with `Light` and `Dark` modes. Bind components to semantic roles. Use the same roles when mapping the design to Flutter theme values. Accent colors can be used in charts with labels and independent markers. For small text and filled controls use the foreground and background pairs below.

| `Color` variable | Light | Dark | Use |
|---|---|---|---|
| `surface/canvas` | `#F3F4F6` | `#0A0E17` | Screen background |
| `surface/default` | `#FFFFFF` | `#0F172A` | Cards, sheets, navigation |
| `surface/elevated` | `#F9FAFB` | `#1E293B` | Raised groups, input fills |
| `text/primary` | `#111827` | `#FFFFFF` | Titles, labels, values |
| `text/secondary` | `#4B5563` | `#CBD5E1` | Help and metadata |
| `text/link` | `#005A9E` | `#67E8F9` | Links and text actions |
| `border/subtle` | `#D1D5DB` | `#334155` | Dividers and card edges |
| `border/control` | `#6B7280` | `#94A3B8` | Input and control outlines when the edge is meaningful |
| `action/primary` | `#0078D4` | `#06B6D4` | Default action fill |
| `action/primary-pressed` | `#106EBE` | `#0891B2` | Pressed action fill |
| `action/on-primary` | `#FFFFFF` | `#0A0E17` | Text and icons on both primary fills |
| `action/selected-surface` | `#E8F4FD` | `#1E293B` | Selected navigation and chips, paired with `text/link` |
| `action/focus` | `#005A9E` | `#67E8F9` | 2 dp focus ring with a 2 dp surface gap |
| `action/destructive` | `#B91C1C` | `#EF4444` | Destructive confirmation fill |
| `action/on-destructive` | `#FFFFFF` | `#0A0E17` | Text and icons on destructive fill |
| `accent/success` | `#16A34A` | `#10B981` | Success accent |
| `accent/warning` | `#F97316` | `#F59E0B` | Warning accent |
| `accent/error` | `#DC2626` | `#EF4444` | Error accent |

Status variables come in pairs. Apply the foreground to the icon and label together. Use the documented pair for inline errors, chips and banners. Underline links in long text. Give charts a labeled legend and a readable table or list.

| `status/{tone}/foreground` and `/surface` | Light foreground / surface | Dark foreground / surface |
|---|---|---|
| `neutral` | `#475569` / `#F1F5F9` | `#E2E8F0` / `#273449` |
| `info` | `#075985` / `#E0F2FE` | `#A5F3FC` / `#164052` |
| `success` | `#166534` / `#DCFCE7` | `#A7F3D0` / `#12372D` |
| `warning` | `#92400E` / `#FEF3C7` | `#FDE68A` / `#412C14` |
| `critical` | `#991B1B` / `#FEE2E2` | `#FECACA` / `#461F28` |
| `demo` | `#5B21B6` / `#F3E8FF` | `#E9D5FF` / `#342451` |

Contrast targets are at least 4.5:1 for normal text and 3:1 for large text and meaningful control boundaries. Test the rendered combinations, including images under text, Android system bars, outline focus and both themes. Disabled controls use neutral styling and a clear explanation when the user can resolve the missing prerequisite.

### Type, spacing and sizing

| Text style | Family | Size / line height | Weight |
|---|---|---|---|
| `Display` | Outfit | 28 / 34 | 700 |
| `Title/Page` | Outfit | 24 / 30 | 700 |
| `Title/Section` | Outfit | 20 / 26 | 600 |
| `Amount/Key` | Outfit | 24 / 30 | 700 |
| `Label` | Roboto | 16 / 22 | 500 |
| `Body` | Roboto | 14 / 20 | 400 |
| `Body/Emphasis` | Roboto | 14 / 20 | 600 |
| `Caption` | Roboto | 12 / 16 | 400 |
| `Navigation` | Roboto | 12 / 16 | 500 |

- Define Figma number variables `space/4`, `/8`, `/12`, `/16`, `/24`, `/32` and `/48`. Use an 8 dp base grid with 4 dp fine alignment, 16 dp page gutters, 16 dp card padding and 24 dp between sections. Allow all rows to grow vertically.
- Use `radius/8` for input and button corners, `radius/12` for cards, and `radius/16` or `/24` for dialogs and sheets. Use pill radii for chips and status badges. Use surface contrast and borders for cards, with restrained elevation for menus, dialogs and sheets.
- Use 48 × 48 dp minimum targets, 48 dp minimum control height and 56 dp default field height. Use 56 dp as the app bar baseline and 64 dp as the bottom navigation baseline before the system inset. Icons may be visually smaller. Allow headers and navigation to grow or adapt at larger font sizes.
- Favor tabular numerals where supported for balances, receipts and aligned rows. Align comparable amounts to the trailing edge. Allow a long amount and its label to use separate lines. Show full amounts in review, detail, receipts and exports.

## 3. Responsive layout and navigation

- Build the base phone at **390 × 844** logical units and verify key flows at **360** and **430** dp wide. Below 600 dp use stacked lists and full-screen details. Use the 600–1100 dp range for tablet list/detail, with 800 dp examples for Home, Stock and Installments. At wider widths use the adaptive scaffold defined in the implementation plan. Use Auto Layout with fill for containers and hug for text. Test narrow screens with the keyboard open and both system bars present. [Adaptive UI in v3](../plans/multi-branch-sync-mobile.md#61-code-structure)
- Keep the active branch and compact sync indicator on authenticated work screens. A user with one authorized branch sees the branch label. A user with a choice can tap the picker. On transaction details show the record’s branch even when the browsing scope changes. If starting a write from **All Branches**, ask for a specific permitted branch before the first step. Treat a branch change during entry as a context change and protect the draft.
- Use a scrollable form body and a bottom action area above the safe inset and keyboard. Give the scroll content enough bottom padding to keep the last field visible. Sheets with short choices can be compact. Long forms, scan review and six-step sales use full-height views. Back restores filters, selection and scroll position. On unsaved work, offer the applicable save-draft or discard action.
- At large text sizes, stack value rows, expand controls and use scrollable content. Keep labels visible for primary destinations. Preview logical reading order, focus return after sheet dismissal, progress announcements, and meaningful mobile screen-reader labels. Respect system text size, reduced motion and safe areas. Use start/end spacing for R5 and keep money, receipt IDs and engine/chassis numbers readable in mixed-direction text.

| User | Main navigation | Work visibility |
|---|---|---|
| Owner, R1 | Home · Reports · More | Read-only showroom data, Alerts from the header and account actions. |
| Owner, R3 | Home · Stock · Sales · Installments · More | Authorized branch and combined reports, approvals, administration and branch operations. |
| Branch manager | Home · Stock · Sales · Installments · More | Assigned branches, cost and profit, operations and limits configured for the role. |
| Salesman / cashier | Home · Stock · Sales · Installments · More | Selling prices and permitted branch work. Requests for actions above the role’s authority. |
| Recovery agent | Home · Collect · Customers · More | Assigned contracts and customers, permitted collection actions and pending cash totals. |
| Accountant | Home · Reports · More | Authorized reporting and permitted exports in read-only mode. |

Omit permanently unavailable destinations and protect their deep links. When an action is relevant but temporarily blocked, give the cause and a permitted route forward. Resolve both role and branch scope before rendering cost, profit, CNICs, witness documents and transaction history. Show request options only for roles allowed to submit them. [Role matrix in v3](../plans/multi-branch-sync-mobile.md#45-roles-and-permissions)

## 4. Component library

Use editable, Auto Layout components with swappable icons and optional slots. Where applicable, publish `State = Default | Pressed | Focused | Disabled | Loading | Error`, and separate `Selected` from `State`. Keep success, pending and denied variants on components that represent those outcomes. Mark optional properties clearly in Figma.

| Component set | Required variants and behavior |
|---|---|
| `Shell/App bar`, `Shell/Nav`, `Shell/Branch picker` | Entry/work/detail, navigation by role, active tab, fixed branch, one or several selectable branches, reporting scope, cached scope. |
| `Action/Button`, `Action/Icon button` | Primary, outline, text and destructive. Loading retains action width. Use a verb and object such as **Record Payment** or **Receive Bike**. |
| `Field/Text`, `Field/Amount`, `Field/Search`, `Field/Code` | Visible label, filled, focused, invalid, read-only and busy. Amount includes `Rs` where applicable. Code covers OTP and PIN with distinct purposes and timers. Search has a labeled Clear action. |
| `Filter/Chip`, `Filter/Tabs`, `Filter/Date range` | Selected and unselected, count where useful, reset and no-results behavior. Keep active filters visible when the result set updates. |
| `Data/KPI`, `Data/Summary row`, `Data/Quote` | Value, context, optional trend, scoped branches, pending exclusion note where relevant and separate totals. Text values stay selectable in implementation where appropriate. |
| `Record/Bike`, `Record/Customer`, `Record/Sale`, `Record/EMI`, `Record/Transfer` | Shared structure for leading image/icon, title, subtitle, trailing amount and state. Add branch tag, masked identifiers, unavailable photo and pending variants where relevant. |
| `Status/Badge`, `Status/Banner`, `Status/Sync indicator`, `Status/Toast` | Defined state mappings below, count, title, optional action and readable timestamp. Toasts acknowledge simple saves. Persistent changes affecting money, access or sync also remain visible on the record. |
| `Flow/Stepper`, `Flow/Timeline` | Current, complete, upcoming and needs-review steps. Timeline entries distinguish actual or scheduled events and include time, branch and actor where useful. |
| `Overlay/Sheet`, `Overlay/Dialog`, `State/Inline`, `State/Permission` | Title and action slots. Cover loading, empty, no results, offline with no cached copy, retry, expired, restricted and update required. Destructive dialogs state the affected record and branch before confirmation. |
| `Access/App lock`, `Media/Capture`, `Media/Document`, `Receipt/Preview` | Locked, setup and fallback, help and camera denied, photo review and upload pending, masked/authorized viewer, provisional and posted preview. |

Use an accessible status label for asynchronous changes. Keep field errors below their fields and provide a short error summary on Review when several fields need attention. Disable repeat submits while the same transaction is in progress. Show only actions that the current screen can complete or that lead to a concrete recovery step.

### Sync and transaction states

Use a sync indicator for connectivity and queue state and a record badge for the transaction state. Both may be shown together, such as an **Offline** header and **Posted** on a previously confirmed receipt. In longer statements or reports, label the freshness of the displayed figures.

| State | Tone and icon | What the UI shows |
|---|---|---|
| **Synced** | Success, cloud check | Connection and queue are confirmed to the last successful sync. Show the timestamp on data-sensitive routes. |
| **Syncing / Pending** | Info, circular arrows | Queue count and optional **View sync** where the route is available. Keep pending attachment state on the photo row. |
| **Offline** | Neutral, cloud off | What this route supports now and when displayed data was last verified. An uncached screen explains when it can load. |
| **Draft** | Neutral, document pencil | Local or submitted sale reference and **Edit Draft** or permitted next step. Show **Not final** on an authorized draft summary. |
| **Waiting for branch PC** | Info, desktop clock | Branch and submitted time. Posting depends on that branch. |
| **Cash received · Pending sync** | Warning, receipt clock | Amount actually received, provisional reference and last verified contract balance. The share preview carries the same pending label. |
| **Posted** | Success, circle check | Confirmed record, branch, amount, receipt number and posting time. Enable the final invoice for posted sales. |
| **Needs attention** | Critical, alert circle | Specific reason, affected record and allowed resolution. Use different actions for a sold bike, overpayment, rejected permission and failed photo. |
| **Read-only** | Neutral, lock | Authorized cached scope, timestamp and reason. Preserve pending work through the applicable protected sync or recovery path. |
| **Demo** | Demo, sample-data icon | Keep **Demo · Nothing is saved** and **Exit Demo** visible. Use local synthetic data and a distinct demo confirmation for writes. |

For lists and reports, use an empty state when the query is confirmed empty, a separate no-results state for active filters, and an offline no-cache state when data is unavailable. Display a specific blocked state for permissions, revoked access, expired membership or a required app update. Keep the work record and photo upload states independent.

## 5. Forms, amounts and writing rules

| Input or output | Pattern |
|---|---|
| PKR | Use lakh grouping such as **Rs 1,00,000**, with up to two paisa digits for amount entry. Use numeric/decimal keyboard when supported. Keep the caret stable on edit and paste. Show full exact totals on review, statements and receipts. |
| Counts and rates | Group money only. Display **2026**, **6 months**, **18%**, and plain digits for OTP, PIN and counts. Use a plain numeric input for quantities and a labeled decimal input for rates. |
| Identifiers | Preserve leading zeros, separators and relevant letter case. Make Engine number and Chassis number separate fields. Distinguish maker from variant, for example Honda and CG125. |
| Business date and time | Display **10 Dec 2026**, with local time when relevant. Show the selected date range in reports and Asia/Karachi business date for receipts and Day Close. Use explicit last verified timestamps on cached money data. |
| Validation | Mark optional witness and document fields. Explain limits next to entry, preserve text when rejecting it, and focus the first error on submit. Derive allowed limits and precision from the domain. |
| Saved feedback | Use a short toast such as **Profile updated** for routine settings changes. Put profile edits in Settings. Put financial confirmations, receipt references and approval outcomes on their record pages. |

Write concise English for launch. Use **installment**, **contract**, **EMI** and **collection** for installment records and use wording such as **Remaining balance** on money summaries. Mobile Subscription presents the current plan, period, branch allowance, status and export access. For grace and expiry use **“Renew from your showroom's Windows app.”** Keep all subscription prices, plan comparisons and purchase actions on Windows. Apply the same product language to Demo, share preview, and listing captions. [Mobile copy rules](mobile-figma-ui-ux-prompt.md#layout-navigation-and-accessibility)

## 6. Transaction patterns

| Pattern | Required content and next action |
|---|---|
| **New Sale** | Show Bike → Customer → Payment Plan → Witnesses → Papers → Review as six steps. Keep branch and progress in the header. Review shows discounted price, markup where applicable, tax, gross total, collection today and remaining balance. Show **Post Sale** when sale authority is available. Offer **Save Draft** when the phone is offline or the branch PC cannot release the bike lock. A submitted sale waiting on the PC remains visibly pending. A conflicting bike returns to selection with valid work retained. A changed quote needs fresh confirmation. |
| **Sale Detail and Invoice** | Show a draft summary or the saved invoice state. Use the stored net, per-rule tax, gross, upfront amount and receipt details for PDF and reprint. Show cancellation request and history only where allowed. Keep a historical invoice stable through later rate changes. |
| **Collect Payment** | Show last verified amount, current amount being recorded, method, conditional reference, and available offline allowance where applicable. Keep physically received cash visible in a provisional receipt, then show the verified outcome after sync. Route excess received cash to manager review with the amount and receipt reference. |
| **Other-branch collection** | Display **Contract branch** and **Receiving branch** before confirmation and on the receipt. Explain where the cash lands and where the contract balance is affected. Show that the receiving branch owes the contract branch after posting. |
| **Stock transfer** | Use clear From and To labels. Show Requested, Dispatched / In Transit, Received, Cancelled and Return states with permitted next actions. Confirm the scanned identifier before receive. State the at-cost inter-branch due separately from drawer cash. Show the bike as unavailable for sale in transit. |
| **Day Close and dues** | Display business date, branch, expected cash, counted cash and signed difference. Require a reason for a difference. Keep actual drawer cash, available capital, tax liability and amounts due visible as distinct lines. Settlement identifies cash movement or netting. |
| **Expenses and approvals** | Use **Save Expense** or **Submit Request** by role. Show purpose, amount, affected branch, impact and evidence before approval, and the decision and reason on history. Show branch cash constraints and a permitted recovery path. |
| **Tax Settings and Activity** | Lead with branch, **Apply Taxes**, rule list and **Add Tax**. Default new-tax view asks for name and rate. Keep pricing mode, registration (STRN), fixed amounts, scope and verified basis in **Tax options** or the specialist rule editor. Mark the 18% preset with the applicable `Off`, `Preview only`, or ready-to-collect state from the rules. A missing federal registration gives an actionable preview state before checkout. Give an authorized owner the route to Tax options and give other roles a route to contact the owner. Keep earlier receipts, available capital and profit separate from tax liability. Activity uses collections, cancellations and remittances. |
| **Sign-in and access** | Welcome offers **Sign In**, **Enter Pairing Code** and **View Demo**. W3 shows a QR and the same one-time 6-digit code together, valid for 10 minutes; the phone offers **Scan QR** and **Type code**. Show pending approval, unavailable connection, expired code, revoked access and successful pairing distinctly. Returning users with cached authorized access unlock through PIN or supported biometrics. |
| **Subscription and access continuity** | Active uses normal workflows. In the 14-day grace period show a banner and retain the authorized capability. After expiry show cached phone data read-only with its date, preserve pending collections and preserve permitted export access. Show renewal outcome and sync recovery separately. |

**Checkout design fixture.** Rs 1,00,000 bike price + Rs 10,000 markup + Rs 18,000 example tax = **Rs 1,28,000 gross**. With Rs 20,000 down, **amount due today is Rs 38,000** and the **remaining balance is Rs 90,000**, shown as 6 EMIs of Rs 15,000. Use the same figures and branch through Review, Invoice and Contract Detail. Treat the rate and the verified base as fixture values. [Money and tax rules](../plans/sales-tax.md#2-money-rules-the-part-that-must-never-be-wrong)

## 7. Privacy and device UI

- In R1 the camera is used only for **Scan QR** at pairing, asked when the owner taps it; when denied, **Type code** is the alternate path. In later releases, ask for camera access at scan or capture, after a one-line purpose such as **Scan a CNIC or engine number**. Provide **Open settings** and the applicable alternate path when denied. Require review of recognized text, with manual correction, retake and confirm. Use the system dialer for calls and the system share flow for reminders and receipts.
- Mask CNICs in lists, search and shareable design fixtures. Gate full documents by role and branch. Prevent business content appearing behind App Lock. Use an access-controlled document viewer with clear unavailable, expired and retry states. Design around the plan’s secure Android document screen, cache expiry and purge on revocation or sign-out. [Privacy and device rules](../plans/multi-branch-sync-mobile.md#66-security-and-privacy)
- Account & Privacy includes Privacy Policy, clear cached documents and request account deletion. Explain the effect on the user account, their devices and retained business records before confirmation. Profile and alerts in Demo use synthetic identities. Use **Ali Demo**, **Sara Demo**, **Saddar**, **Latifabad** and masked references in design and store examples.
- If signing out would interrupt pending work, show the pending count and the permitted sync or recovery path before confirmation. Keep raw identity data out of alert previews, error messages and shared screenshots.

## 8. Figma coverage and handoff

Use the page and frame names from the prompt. Build the Foundations and Components pages first. Start the design review with **Welcome**, **Owner Home**, **Stock**, **New Sale Review** and **Collect Payment** in both themes. Keep prototype screens attributable to their release and role. [Figma delivery structure](mobile-figma-ui-ux-prompt.md#figma-pages-components-and-prototype-delivery)

| Frames | Review focus |
|---|---|
| 01–10 | Brand and access, first launch, failed startup, one-time pairing, Demo isolation, sign-in and recovery, workspace selection, device and app lock. |
| 11–16 | R1 owner Home, Alerts, read-only reports, More, Settings and account deletion. |
| 17–23 | Branch overview, search, stock and bike forms, stock transfer list and lifecycle. |
| 24–26 | Sales list, all six wizard steps and draft vs posted invoice. |
| 27–31 | Assigned collection list, contract verified and pending balances, receipt sharing, customer search and profile. |
| 32–36 | Drawer and dues, expense/approval outcomes, sync resolution and read-only audit. |
| 37–40 | Branches, roles, devices, plan status and expiry. |
| 41–46 | Suppliers, batch entry, capital pools, Tax Settings and Tax Activity. |
| W1–W6 | 1280 × 720 Windows companion setup, branch shell, pairing and PIN switch. Verify shared branch names, state copy and linked handoff to phone screens. |

Keep exportable logo, app icon, and Store Listing assets named and linked to their source frames. Review the brief’s 512 × 512 app icon, 1024 × 500 feature graphic and six synthetic-data screenshots for the same colors, labels and scope as the linked prototypes. Match the screenshots to the capabilities of the release they accompany. [Store listing brief](mobile-figma-ui-ux-prompt.md#store-listing-assets)

### Review checklist

- [ ] All 46 base frames use component instances and named styles. Each applicable loading, empty, no-results, offline, blocked, pending, posted, and attention state has a named frame or component variant.
- [ ] Both themes have readable text and state colors at 360, 390 and 430 dp. Review 800 dp examples, long customer/branch names, large amounts and larger system text. Verify 48 dp targets, keyboard-safe actions, screen-reader labels and navigation order.
- [ ] R1 live owner can navigate 01–16 with the read-only shell. Demonstrate staff access, multi-branch entry and financial operations on the appropriate R3 path. Use the same branch names and fixture values across linked Windows and mobile screens.
- [ ] Show the offline sale draft, waiting PC, posted invoice and rejected bike conflict. Show offline collection recorded, provisional share preview, verified payment and excess-payment review. Confirm that the figures on summary and receipt agree with the record’s status.
- [ ] Verify branches in sales, collections, transfers, reporting and approvals. Verify role-specific field visibility and unauthorized deep links. Include access expiry, grace, disabled sync, revoked device, sign-out with pending work and account deletion variants.
- [ ] Store Listing and Demo use synthetic content and current product copy. Annotate delivery with release, role, branch, data freshness, action prerequisites and where the record lands after success or retry.

### Source notes for design review

- **R1 Demo and later Stock prototype.** The prompt links Demo to Stock and Bike Detail, while v3 assigns those screens to R3. Design the full Demo path in the R3 prototype. Demonstrate the R1 reviewer path with screens 01–16.
- **Staff device approval and combined reporting.** During R2, draw the owner decision in Windows and use the phone’s waiting state where applicable. Use the mobile Approvals route and live multi-branch views in the R3 prototype. The two-branch sample is for R3 and design fixtures. R1 live views show one branch.
- **Capital vocabulary.** Screen 44’s source inventory includes the `Loan` pool, and the prompt also sets a mobile-wide wording rule. Use **Borrowed Capital** as the proposed mobile display label for that existing pool. Keep its accounting meaning. Review the label with the owner during the screen 44 copy pass.
- **Tax plan and desktop behavior.** The older tax plan describes registration during enablement and asks users to turn taxes off before removing the last active rule. Current Windows code supports a preview without a valid STRN, requires registration to collect federal sales tax, and switches taxes off when the last enabled rule is removed. For mobile design, expose these cases visibly in Settings and confirm the final per-branch policy during the planned accountant decisions. [Tax plan](../plans/sales-tax.md) · [Current settings](../../lib/app/features/settings/presentation/widgets/tax_settings_section.dart) · [Current tax validation](../../lib/app/features/sales/domain/sales_tax_service.dart)
- **Configurable policy values.** Use the assigned offline collection limit and authorized branch scope in mockups with placeholders or named fixtures. The proposed default agent limit and related product decisions are tracked in v3. [Open decisions](../plans/multi-branch-sync-mobile.md#16-open-decisions)
