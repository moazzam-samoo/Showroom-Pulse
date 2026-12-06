# Showroom Pulse Mobile Design System

Version 2.0 · White theme · Android-first

Use this specification for the mobile Figma library and Flutter mobile handoff. The Figma prompt defines the individual screens and prototype links. Use the implementation plan for permissions and release scope. [Figma prompt](mobile-figma-ui-ux-prompt.md) · [Multi-branch and mobile plan](../plans/multi-branch-sync-mobile.md#7-mobile-app) · [Owner journey](../plans/multi-branch-user-journey.md)

## 1. Brand and visual hierarchy

- Use the original Showroom Pulse mark on the Splash, Welcome and Sign In screens and the launcher icon. Preserve the navy and sky-blue motorcycle detail, proportions and original colors. Give the logo at least 8 dp of clear space and verify it under launcher masks. [Official SVG](../../assets/app_logo.svg) · [JPEG preview](../../assets/app_logo.jpeg)
- Keep the canvas, navigation, form fields, overlays and buttons pure white. Use a light tint of the Windows card navy on cards. Use typography and spacing to establish hierarchy. Place the title and relevant branch first, followed by the primary amount or outcome and next permitted action.
- Use a single column on phones. A plain row and a divider work for normal list data. Use a card for a balance, a record summary or a group that must be read together. Limit each section to one dominant action.
- Use a 24 dp rounded outline icon grid, with a consistent 2 dp line and 20 dp icons in compact rows. Use labeled icons for status and actions. Use bike thumbnails in Stock where supplied and a neutral bike placeholder otherwise. Use initials for customer list avatars. Keep entry, finance and reporting screens primarily typographic.

## 2. Foundation tokens

Set up one mobile `Color` collection for White. Alias semantic variables to these three primitives. The existing Windows theme remains a source reference for the card surface and cyan accent. [Windows theme](../../lib/app/core/theme/app_theme.dart#L49) · [Windows colors](../../lib/app/core/constants/app_colors.dart#L14)

| Primitive | Value | Use |
| --- | --- | --- |
| `color/white` | `#FFFFFF` | Canvas and white control surfaces |
| `color/navy` | `#0F172A` | Windows card surface source, mobile ink and control outlines |
| `color/cyan` | `#06B6D4` | Limited selection and progress accents |

| Semantic variable | Value | Usage |
| --- | --- | --- |
| `surface/canvas` and `surface/control` | White | Screen, Android system bars, navigation, input, dialog and sheet |
| `surface/card` | Navy 6% over white (flattened `#F1F1F2`) | Record/KPI cards and grouped summaries |
| `surface/selected` | Navy 8% over white (flattened `#ECECEE`) | Selected card or restrained inset press feedback |
| `text/primary` and `icon/default` | Navy | Labels, amounts, icons and titles |
| `text/secondary` | Navy 76% over surface | Supporting labels, metadata and timestamps |
| `border/subtle` | Navy 12% over surface | Decorative dividers and card edges |
| `border/control` | Navy 60% over white or card | Meaningful input edges and outlined auxiliary controls |
| `action/fill` and `action/ink` | White and navy | Primary, secondary and destructive control surfaces and text |
| `border/focus` | Navy, 2 dp with 2 dp surface gap | Visible focus or active input treatment |
| `accent/selected` | Cyan | Short selection underline, chart highlight and progress track detail |
| `overlay/scrim` | Navy 32% over underlying view | Scrim behind white dialogs and bottom sheets |

Set opacity on a component's fill layer. Keep labels, images, badges and borders separate. Use navy labels and a visible navigation marker in selected states. Status and chart information stays readable without cyan. Use labels, line or marker shape and tables to distinguish chart series. Test at least **4.5:1** for regular text and **3:1** for large text and meaningful edges, including over tinted surfaces. Use navy or approved derived navy for any small supporting text. Disabled uses a pale outline and a readable navy label or explanation when a user can resolve the condition. Retain original colors in the provided logo and actual record images. Derive all UI shades from the three primitives.

### Type, spacing and sizing

| Text style | Roboto size / line height | Weight |
| --- | --- | --- |
| Display | 28 / 34 | 700 |
| Page title and key amount | 24 / 30 | 700 |
| Section | 18 / 24 | 600 |
| Label and action | 16 / 22 | 500–600 |
| Body | 14 / 20 | 400 |
| Body emphasis | 14 / 20 | 600 |
| Supporting and navigation | 12 / 16 | 400–500 |

- Use tabular numerals when available. Trailing-align amounts in comparable rows, wrap long labels and show the full amount in review, detail and export.
- Publish `space/4`, `/8`, `/12`, `/16`, `/24`, `/32` and `/48`. Use 16 dp page gutters and card padding, 24 dp between sections and 4 dp fine alignment. Keep the scroll body flexible.
- Use `radius/8` for buttons and fields, `radius/12` for cards and `radius/16` for sheets and dialogs. Prefer flat surfaces with a divider. Use minimal depth for overlays when the scrim is insufficient.
- Keep interactive targets at least 48 × 48 dp. Default field height is 56 dp and action height is 48 dp or taller. Start with a 56 dp app bar and a 64 dp navigation bar above the system inset. Allow height to grow at large text sizes.

## 3. Layout, navigation and release scope

Base phone frames use **390 × 844**. Verify 360 and 430 dp widths, keyboard open, system bars and safe insets, large text and long names. Use adaptive single-column layouts below 600 dp. Show tablet list/detail at 800 dp for Home, Stock and Installments. Preserve reading order, access scope and motion behavior across sizes.

| Release or role | Shell and scope |
| --- | --- |
| R1 owner | **Home · Reports · More**. Home links to Stock, Installments and Alerts. More links to Stock, Installments, Customers, Investment, Settings and Account & Privacy. Design 01–16 and read-only 19–20, 27–28, 30–31 and 44. Owner PDF downloads are available on 13, 19, 28, 31 and 44. Live data is scoped to one branch. |
| R2 | Windows branch/staff operations. Use Windows W1–W6 and applicable phone waiting or owner read-only states. |
| R3 owner, manager and sales/cashier | **Home · Stock · Sales · Installments · More**. Show role and branch-authorized actions and details. |
| R3 recovery | **Home · Collect · Customers · More**. Show assigned work and recorded/pending collections. |
| R3 accountant | **Home · Reports · More**. Show approved sections and exports within read-only scope. |
| R4 and R5 | Subscription lifecycle on phone, Windows-based renewal, later iOS layouts and Urdu/RTL review. |

A work header carries the active branch and compact sync status. Single branch is a label. Multi-branch allows choosing assigned scopes. A write started from All Branches first asks for a specific authorized branch. Details show their record's branch. If a scope change intersects with unsaved work, offer the supported save-draft or discard path.

Use scrollable forms, visible labels and a bottom action area above safe inset and keyboard. Back restores filters, search and scroll. Short choices use a sheet and longer forms use a full-height view. Return focus on overlay dismissal and announce load, validation and recorded outcomes. Use start/end spacing for later RTL and test mixed-direction amounts and identifiers.

## 4. Component library

Use editable Auto Layout with icon and optional slots. Define Default, Pressed, Focused, Disabled, Loading, Selected, Error and applicable permission variants. Avoid representing state through opacity or color alone.

| Component | Visual and behavior contract |
| --- | --- |
| App bar, bottom navigation, branch picker | White, with navy title and labels. Show selection through label weight, shape and a small cyan indicator. Branch picker includes fixed, selectable, combined and cached contexts. |
| Primary button | White fill, 1.5 dp navy outline, navy medium or bold label. Use one per decision. Loading keeps the same dimensions and accessible action text. |
| Secondary, text and destructive buttons | White fill with a thinner navy outline for secondary. Text actions omit the outline. Destructive uses an explicit verb, icon and record detail in its confirmation. Press feedback stays inset over the white fill. |
| Input, search, amount and code | White surface with meaningful outline and visible label. Amount uses decimals as allowed. PIN and six-digit pairing code are distinct. Display field-level error and retain typed data after retry. |
| Card, KPI, record and list row | Card uses 6% navy fill and 16 dp internal spacing. Routine rows sit directly on white. Maintain a consistent title, relevant amount, supporting detail and state order. |
| Filter, tabs and date range | White surface with navy labels. Selected items use a cyan mark and selected label or navy tint. Keep current query filters visible. |
| Badge, banner, sync and toast | Short text plus icon. Put status where it explains an action or a result. A toast is appropriate for routine saves. Finance, access and sync outcomes also belong on the record. |
| Stepper and timeline | Text identifies current, completed, upcoming or blocked stages. Use cyan on the progress indicator and navy for the label. Timelines include branch/time and actor where useful. |
| Sheet, dialog, empty and permission | White overlay with navy scrim. Include title, decision and return path. Empty, no results, offline no-cache, denied, revoked, expired and retry variants use different copy. |
| App Lock, scanner, secure viewer and receipt | Hide business content before unlock. QR has permission/denied/manual fallback. Authorized document viewer handles expired and revoked states. Receipt distinguishes provisional, posted and excess review in its share preview. |
| PDF preview and save | White preview with title, branch, dates, page count and one **Save PDF** outlined action. **Share** is secondary. A cached copy shows **As of** with its last verified timestamp. Provide progress, empty, no-cache, save failed, saved, authorized read-only and Demo preview variants. |

### Sync and transaction states

Use the same three-color components across the states. Keep connectivity in the header and transaction result on the record.

| State | Icon and UI content |
| --- | --- |
| Synced | Cloud check and latest successful sync where freshness matters |
| Offline | Cloud-off, last verified timestamp if cached, plus any locally available action |
| Draft | Document icon, draft reference and Resume or permitted resolution |
| Waiting for branch PC | Clock, branch, submitted time and refresh status |
| Cash received · Pending sync | Clock and receipt, physical amount and provisional reference alongside last verified contract balance |
| Posted | Check, final branch, amount, time and reference |
| Needs attention | Alert icon, specific reason and next permitted action |
| Read-only | Lock, authorized scope, reason and timestamp |
| Demo | Sample icon, persistent **Demo · Nothing is saved** and **Exit Demo** |

## 5. Motion system

Publish `Motion` variables and a motion example page in Components. The screen inventory assigns them to each route. Animate one meaningful element or content group at a time.

| Token | Timing | Movement |
| --- | --- | --- |
| `motion/reveal` | 160 ms ease out | Fade, optional 4–8 dp entrance shift on the first panel |
| `motion/push` | 220 ms ease out | Fade plus 8–12 dp directional movement, reversed for back |
| `motion/step` | 200 ms ease in-out | One grouped wizard content transition with stable header and action area |
| `motion/sheet` | 240 ms ease out | Bottom-up overlay with scrim fade and reversed close |
| `motion/update` | 120–160 ms ease out | Crossfade changed text, card content or list rows while keeping position |
| `motion/confirm` | 180 ms ease out | Reveal the acknowledged result and a single icon |
| `motion/press` | 80–120 ms | Inset feedback on the original control |
| `motion/reduced` | Instant to 100 ms | Static or fade only, with static skeleton for loading |

Figma uses Smart Animate only where layers have stable semantic names and layouts. A button displays progress while waiting and reveals its result after acknowledgement. Avoid decorative loops, count-up money and motion on every row. Make reduced-motion flows reach the same screen and information. For Flutter handoff, map reduced motion to the platform accessibility preference.

## 6. Forms, amounts and work rules

- Money uses PKR lakh grouping such as **Rs 1,00,000**, decimal input up to two paisa digits where supported and full values on review and receipts. Preserve leading zeros and separate engine from chassis. Use **10 Dec 2026** and Asia/Karachi business dates where appropriate.
- Write readable English with **installment**, **contract**, **EMI**, **collection** and **Borrowed Capital**. Mobile shows the current Cloud plan, period, status and applicable allowances. Billing prices, buying and plan changes belong on Windows. Expiry guidance says **Renew from your showroom's Windows app**.
- Review sensitive changes with branch, record, amount and consequences. Retain fields after a recoverable error and prevent repeat submission while the current action is in progress. Keep all confirmation text visible in reduced-motion variants.

| Work flow | Pattern |
| --- | --- |
| Sale | Bike → Customer → Payment Plan → Witnesses → Papers → Review. Show tax and gross plus amount due today and remaining installment balance. Save a draft offline and show a final invoice after posting. Show a changed quote or stale bike before retry. |
| Collection | Separate last verified balance from pending cash. Use a provisional device receipt after an offline cash entry. Show both contract and receiving branches when different, then update to posted or excess under review. |
| Stock transfer | Display From, To, At-cost value, typed identifiers and timeline. Receiving checks the identifiers and the inter-branch due stays separate from drawer cash. |
| Cash, expense and approval | Show expected, counted and difference separately. Use the correct route for direct save or approval. Record the reason and outcome on history. |
| Tax | Start with Apply Taxes and the editable rule list. Default rule editor is name and rate. Group specialized pricing, registration and scope under Tax options. Show any rule-driven preview or validation clearly. Keep receipt tax snapshots stable and show liability separately from profit or cash. |
| Access, privacy and media | QR camera permission only at Scan QR, with typed fallback. Type identifiers. Mask sensitive information in lists, fixtures and shared previews. Gate document viewing and handle cache expiry, sign-out and revocation. Account deletion explains the effect on account, devices and business records. |
| R1 PDF download | **Download PDF** → preview → Android save picker → **PDF saved** with **Open**. Share returns to preview. Use Push for preview, Update for progress or retry and Confirm for a completed write. Preserve the chosen filters on cancel and back. Include showroom, branch, applicable period and data date inside the PDF. Demo previews show a sample mark and keep save/share unavailable. [R1 PDF scope](../plans/multi-branch-sync-mobile.md#r1-mobile-pdf-downloads) |

Installment fixture for prototype review uses Rs 1,00,000 price, Rs 10,000 markup, Rs 18,000 sample tax, Rs 20,000 down, **Rs 38,000 due today** and **Rs 90,000 remaining** over six Rs 15,000 EMIs. Use the same branch, customer and figures across Review, Invoice and Contract. Treat the rate/base as sample inputs.

## 7. Figma handoff and system-only prompt

Use the pages and IDs in the [Figma delivery guide](mobile-figma-ui-ux-prompt.md#figma-pages-components-and-prototype-delivery) so the pilot and later layouts stay distinguishable. Validate Welcome, Owner Home, Stock, New Sale Review and Collect Payment first. Check all 46 families, read-only variants, linked W1–W6 handoff, state overlays, keyboard-safe entry, contrast, responsive widths and reduced motion. Use the official icon and six R1 Demo screenshots on Store Listing. [Store assets](mobile-figma-ui-ux-prompt.md#store-listing-assets)

Paste this brief separately when building the shared Figma library first.

> Build a Showroom Pulse mobile component kit from white #FFFFFF, Windows card navy #0F172A and Windows cyan #06B6D4. Canvas, fields, sheets, dialogs and buttons use white. Use the Windows navy at 6% opacity over white on card fill layers only. Primary buttons use a 1.5 dp navy outline and navy label. Use cyan for short selected and progress indicators. Use Roboto, 16 dp page gutters, 12 dp card corners and minimum 48 dp targets. Build editable semantic variables and components with Default, Pressed, Focused, Disabled, Loading, Selected, Error and permission variants where applicable. Use icon and wording for each record/sync state. Demonstrate Reveal, Push, Step, Sheet, Update, Confirm and Press with the durations in this system, plus a static or very short fade for Reduce Motion. Use the supplied Showroom Pulse logo and create 360, 390 and 430 dp examples of Welcome, Owner Home and Stock. Use this library for all frames in the main Figma prompt.
