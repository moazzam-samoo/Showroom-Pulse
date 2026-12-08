# Showroom Pulse Website Figma UI UX Prompt

Attach the [official Showroom Pulse SVG](../../assets/app_logo.svg) and the [website design system](website-design-system.md). The [Windows screenshots](../../assets/screenshots/) are visual references for the product preview. Replace any live showroom information with synthetic data before using a screenshot publicly. Paste everything from **Start of prompt** through **End of prompt** into the design tool.

## Start of prompt

Design the public **Showroom Pulse** website and its connected **Windows app update experience**. Showroom Pulse serves motorcycle showrooms in Pakistan. An owner should be able to compare plans, download the official Windows setup, find the Android companion on Google Play, and later check for updates inside the Windows app. Deliver editable Figma pages, a component library, responsive frames and clickable prototypes.

### Visual direction

Use the same three color primitives as Showroom Pulse Mobile.

| Primitive | Value | Use |
| --- | --- | --- |
| White | `#FFFFFF` | Page background, navigation, forms, dialogs and buttons |
| Windows navy | `#0F172A` | Headings, text, icons, outlines and the source for card tint |
| Cyan | `#06B6D4` | Selected navigation marker, focus companion where useful, progress and small highlights |

Use **6% navy over white** on cards (approximately `#F1F1F2`). Tint the fill layer only. Primary buttons use **white with a 1.5 px navy outline and navy label**. Make **Download for Windows** the clearest action through placement, size and weight. Use restrained navy tints for pressed and selected states. Use navy icons with readable text for errors, success and warnings. Leave gradients, saturated panels, decorative badges, floating shapes and heavy shadows out of the design.

Use **Roboto**, consistent rounded-outline icons, thin dividers and strong heading spacing. Keep the official logo in its original proportions and colors. Put the mark and name together in the header and create a favicon using the mark. Build the hero preview from recognizable Windows Dashboard, Inventory and Installments screens. Use fictional owners, masked identifiers and sample motorcycle data. Keep imagery focused on the product and the jobs it supports.

### Navigation and page structure

- Desktop header has the logo linked to Home, **Features**, **Plans**, **Releases**, **Help** and **Download**. The primary download CTA can say **Download for Windows** where it points to the Windows card. The small-screen header keeps a compact logo, Download action when it fits, and a labeled menu. Download opens the page with both platform options.
- Use a one-line breadcrumb on nested content pages, a consistent footer with Download, Install & update guide, Contact, Privacy, Account deletion and Terms, and a distinct active-page state. Keep policy links and support routes accessible from the download and failure screens.
- Design desktop at **1440 px**, tablet at **768 px** and phone at **390 px**. Validate at 360 px, 1280 px and 200% browser zoom. Use a centered content width up to 1200 px, 24 px desktop gutters and 16 px phone gutters. Stack long tables or use semantic summaries at narrow widths. Make headings, links, form errors and navigation accessible by keyboard and screen reader.
- Use concise English and familiar terms such as **Stock**, **Sales**, **Installments**, **Reports** and **Available cash**. Distinguish one-time Windows Lifetime from recurring Cloud plans. Public plan prices come from Firebase. Activate, pay and renew inside the Windows product. Describe Android access and future multi-branch or staff operations according to what has shipped. A purchased allowance and a feature's availability in the current release are separate pieces of information.
- Use **1.0.5** and `ShowroomPulse_Setup_v1.0.5.exe` as design fixtures based on the repository. Actual versions, dates, file sizes, signatures and support contacts come from published release data. Use labeled fixture values in Figma. For architecture use **Windows x64** as the current installer target. Make compatibility requirements editable and only publish approved requirements.

### Web screens

Create an editable base frame for each ID plus the listed states. Keep IDs in the Figma layer name and use the actual page title in UI copy.

| ID and route | Layout and flow | Motion and feedback |
| --- | --- | --- |
| **WEB01 · Home** `/` | Header → product hero below with **Your showroom, in one place.**, **Download for Windows**, Android access and **View plans**. Preview includes Overview, Stock and Installments tabs. Below the hero show three concrete showroom jobs and an edition overview. | Reveal copy and preview together. Update the product preview only when a tab changes. Secondary sections appear normally during scroll. |
| **WEB02 · Features** `/features` | Group Stock & Procurement, Sales & Installments, Customers, Reports & Tax and Investment. Use a short task-driven description and one relevant screenshot per group where it adds clarity. Relevant edition details → WEB03. End with Download → WEB04. | Use anchor links for sections and Update on filters if used. Keep active section indicator labeled. |
| **WEB03 · Plans & Editions** `/editions` | Keep **Windows Lifetime** in its own one-time section. **Cloud plans** has a Monthly / 6 Months / Yearly control, active category cards from Firebase, a compact allowance comparison, and the trial and eligible Lifetime discount when configured. See the catalog section below. **Set up Cloud on Windows** → WEB07 Cloud setup section, **Get Windows setup** → WEB04 and **Lifetime pricing** → verified offer or WEB10. Cover loading, missing period, zero active plans and Firestore failure. | Reveal headings once. Update cards and amounts on period change in place. Keep the selector and keyboard focus stable. |
| **WEB04 · Download Showroom Pulse** `/download` | Two platform cards. **Windows** shows setup, architecture, version, date and optional size/verification details, with **Download setup**, Release notes and How to install. **Android** shows the companion app, owner access requirement, and **Get it on Google Play** when its public listing is available. Before publication show **Coming soon** and link to setup or help. Provide Windows unsupported device, no release, failed download and retry states. | Update Windows to **Download requested** on browser handoff. Android opens the official listing. Keep platform focus and copy-link status distinct. |
| **WEB05 · Releases** `/releases` | Newest-first timeline with version, date, a short change summary and **Read release notes** → WEB06. Show one clear latest indicator and a path to WEB04. Older notes remain readable. Old installer downloads appear only for versions explicitly made available. Include loading, empty and retry. | Reveal rows together. Update pagination or retry results while keeping position. |
| **WEB06 · Release detail** `/releases/{version}` | Version and date, concise summary, **What’s new**, **Fixes**, and **Before updating** or known issues when present. **Download latest setup** → WEB04. If this is an older release, label the displayed version and link to the current release. Unknown version → WEB13. | Update release data in place and render skeletons at stable height. Keep release links usable directly from Windows update notifications. |
| **WEB07 · Install & update guide** `/help/install-update` | Anchor sections **Install Windows**, **Update Windows**, **Set up Cloud** and **Install Android**. Windows install → WEB04 → setup → launch/license. Update → Windows Settings → Updates → Check for updates, or WEB04 for manual setup. Set up Cloud → Windows Settings → Cloud → Go Online → choose a plan or eligible trial. Android → Google Play → sign in or enter the Windows pairing code. Add troubleshooting for missing files, permission, updates and pairing. | Update the active section. Expand troubleshooting on request. Preserve keyboard focus and jump-link targets. |
| **WEB08 · Help center** `/help` | Search approved articles if enough content exists. List Download & Install, Updates, Licensing, Cloud and Backups. Article links open WEB07 or WEB09. No results offers Clear search and **Contact Support** → WEB10. | Update results while keeping query visible. Expand categories only on user action. |
| **WEB09 · Help article** `/help/{article}` | Title, brief answer, ordered steps and relevant screenshot details. “Installer won’t open” and “Check for updates again” are example articles. Links go to the applicable download/release/guide or Contact. Include missing article → WEB13. | Keep content stable during in-page anchor changes. Reveal feedback after a real submission if article feedback is offered. |
| **WEB10 · Contact support** `/contact` | Display verified support channels when provided. If using a form, ask for Name, Email, Topic, Message and optional App version. Use one clear **Send message** action. Show invalid, sending, failed, sent and unavailable states. Keep business records and license codes out of the form. Offer relevant help links by topic. | Validate inline, Press to submit, Confirm sent after acknowledgement; update only the feedback region on failure. |
| **WEB11 · Privacy** `/privacy` | Use the [Showroom Pulse policy source](../../website/public/privacy/index.html). Display sections for Windows, Cloud, the phone and privacy support. Include a link to Account deletion. | Plain reading flow with in-page anchor focus. |
| **WEB12 · Terms / License** `/terms` | Plain language index and approved terms sections covering website use, installer distribution, licensing and support. Link relevant editions/help. Show published dates only from approved copy. | Plain reading flow with short disclosure movement where needed. |
| **WEB13 · Page not found** `404` | Short title and one primary **Go to homepage**. Secondary actions **Download** and **Visit Help**. Handle invalid release or help links with the correct return paths. | Reveal content once. Keep recovery actions above the fold. |
| **WEB14 · Temporary service error** | Shared failure layout for unavailable release data, plan pricing or a help route. Bring the user back to the affected action with **Try again** and Help. A pricing failure belongs inline on WEB03 with nearby information about Lifetime and Windows setup still usable. A Windows fallback download is offered only when verified. | Update the error and retry state inline. Keep header, layout and focus stable. |
| **WEB15 · Account deletion** `/account-deletion` | Use the [deletion page source](../../website/public/account-deletion/index.html). Explain how owners request deletion, what the team removes and what it retains. Show the verified support email and a request action. | No login required. The action opens an email draft addressed to support. |

### WEB01 hero art direction

Create a clean **5/7 column split** within the site grid. The left side has **Your showroom, in one place.** in two balanced lines at desktop size. Use supporting copy **Manage motorcycle stock, record sales and track installment payments from your Windows PC.** Place **Download for Windows** → WEB04 first and a quieter **View plans** → WEB03 link beside or beneath it. Below the action row, show the official **Get it on Google Play** badge in the published Android variant. In the pre-release variant use **Android coming soon** as plain supporting text. Give the hero generous white space and keep the primary CTA visible before scrolling on phone.

The larger right column shows a sharp Windows product preview in a white app-window frame with a thin navy border. Use the existing app screenshot layout and recognizable UI details. Anchor the frame inside a single light navy-tinted surface. Use a short cyan underline for the selected **Overview · Stock · Installments** preview tab. Overview shows sales and due EMIs from a synthetic showroom. Stock shows actual bike names and availability. Installments shows a due date and an outstanding amount. Keep the preview dimensions stable across tabs. Make the tabs keyboard-accessible and use editable labels. If Android is published, its variant may include a small companion-phone preview of the same showroom beside the desktop view. Give the phone preview its own row on narrow widths so the Windows information stays legible.

On phones stack copy, actions, preview tabs and screenshot. Reframe the product image around its primary information when the whole Windows frame becomes too small to read. Use one grouped 160 ms entrance fade and a 120–160 ms preview crossfade on tab selection. Keep previews click-driven and use the reduced-motion state for both entrance and selection. Review desktop and phone **Windows-first** and **Android available** variants.

### Cloud plan catalog and Figma fixtures

Create a Cloud plan selector, a reusable category card and a comparison grid in WEB03. On desktop arrange up to three category cards side by side when they fit. On mobile show the period control followed by stacked cards in published order. A card shows its name, the **total price for the selected period in PKR**, owner phones, branch allowance, staff login allowance and support tier. Use **per month**, **per 6 months** or **per year** as the period label. A billing period switches the same category cards to that period. A category without a price for that period stays out of that period's results. Only valid, active Firebase categories appear. Use the configured order and let the section grow or shrink as the catalog changes.

Use the current public Firebase plan format as the data contract. The website reads `plans/{planId}` for `name`, active status, `order`, `prices.monthly`, `prices.sixMonths`, `prices.yearly`, `phones`, `branches`, `staff`, and `support`. Where offered, use the public values `trialDays` and `lifetimeDiscountPercent` from `billing/config` for the trial and eligible Lifetime upgrade message. Keep the list price and conditional Lifetime offer clearly labeled. Plan setup, eligibility, payment and renewal are confirmed inside Windows. When the catalog is unavailable, show **We couldn’t load current plans. Try again.** Keep pricing fixtures out of the published website.

Use the following **sample PKR prices and allowances for Figma previews only**. They match the repository's category test fixtures.

| Cloud category | Monthly | 6 Months | Yearly | Owner phones | Branch allowance | Staff logins | Support |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Basic | Rs 1,500 | Rs 7,500 | Rs 14,000 | 1 | 1 | 2 | Standard |
| Pro | Rs 3,000 | Rs 15,000 | Rs 28,000 | 3 | 2 | 5 | Standard |
| Max | Rs 5,000 | Rs 25,000 | Rs 48,000 | 5 | 3 | 10 | Priority |

Use sample values of **15-day trial** and **20% eligible Lifetime-to-Cloud discount** in prototype marketing copy. The public page uses the published values. For Lifetime show **One-time Windows license**, **Works offline**, and **Lifetime pricing** linking to support unless a price is published. In the R1 launch example label multi-branch and staff allowances as plan limits whose operations depend on the product release. Show a period test where one category is unavailable, an inactive category that stays hidden, a price update, an empty catalog and a failed fetch with retry.

### Connect platform downloads and Windows updates

The same published Windows release supplies version, platform, installer, changelog and release date to WEB04–06 and the Windows update panel. Use optional size and verification metadata when available. Use the official download page as a recovery link in Windows. Android uses its separately configured Google Play listing URL and public availability. Use official Google Play artwork in the published state and the original logo colors on that badge. [Google Play listing links](https://developer.android.com/distribute/marketing-tools/linking-to-google-play#linking-to-a-store-listing) · [Google Play branding](https://developer.android.com/distribute/marketing-tools/brand-guidelines)

**Fresh install path**. WEB01 → WEB04 → browser download → Windows setup prompts → app opens → license activation or existing authorized session → dashboard. On a phone, WEB04 still has readable release information and **Copy download link** with the instruction **Open this link on your Windows PC**. Show copy confirmation after success and a selectable link if clipboard access fails. Consider a customer arriving directly on WEB04 from a shared URL, old release note or in-app link.

**Android install path**. WEB01 or WEB04 → **Get it on Google Play** → the official Showroom Pulse listing → install/open → sign in, enter a pairing code or view Demo. On desktop the link also opens the official listing. Use a Figma prototype placeholder for the destination until a public listing is supplied. Coming-soon and temporarily unavailable states preserve the Windows download route. For R1 explain that live mobile views require a connected Cloud showroom.

**Existing-user update path**. Windows **Settings → Updates** → **Check for updates** → available → **Download update** → validated file ready → **Install update** → normal app shutdown and Windows installer → app opens → updated confirmation. Keep **Not now** available before the installer starts. Show **What’s new** via WEB06. Offline, failed fetch, interrupted download and rejected file return to a clear retry state. The in-app version comparison uses the installed version and the actual published compatible release. Keep an up-to-date check distinct from a check that failed.

### Windows update companion states

Use the existing Windows Settings sidebar and controls at **1280 × 720**, with a compact check at **800 × 600**. Name frames WU01–WU08. Use the desktop theme and shared product colors. Show a small **Update available** action in the existing shell only once a compatible release is known. Opening it navigates to the Updates section. Keep version information visible in Settings.

| Frame | Layout and flow | Motion and feedback |
| --- | --- | --- |
| **WU01 · Updates** | Show **Installed version**, last successful check and **Check for updates**. Link to latest release notes and the official download page. | Press starts WU02 and retains control size. |
| **WU02 · Checking** | Keep installed version visible. Inline **Checking for updates…**. Check resolves to WU03, WU04 or WU08. | Update progress in place with accessible announcement. |
| **WU03 · Up to date** | Confirmation of the installed current version, time just checked and a route back to release notes. | Confirm only after a successful response. |
| **WU04 · Update available** | Show installed → available version, note preview and size if published. **Download update**, **View release notes** → WEB06 and **Not now**. | Reveal the release card when available and keep focus on the next expected action. |
| **WU05 · Downloading / Verifying** | Show determinate transferred bytes when total is known, otherwise indeterminate progress. Separate **Verifying download** state. Offer Cancel before install where supported. Errors → WU08. | Update progress without moving surrounding text. Announce stage changes. |
| **WU06 · Ready to install** | Show target version, **Install update**, and **Not now**. Confirm that the app will close and instruct the user to save open work. Wait for verification and required shutdown before launching setup. | Sheet confirmation; retain the ready state when dismissed. |
| **WU07 · Updated** | After next app launch confirms the installed version, show **Updated to …** with **What’s new** and Done. If setup was canceled, show the existing version in Updates. | Confirm once, then allow dismissal. |
| **WU08 · Update problem** | Variants for offline/check failed, download interrupted, incompatible release, verification failed and installer start failed. Show a short reason and **Try again** or **Open download page**. Verification failure requires a fresh validated download before install. | Update inline status and preserve current version and usable settings. |

### Components and interaction tokens

Use reusable header, mobile menu, breadcrumb, button, text link, screenshot frame, feature row, Windows installer card, Android store card, plan card, billing-period selector, release entry, comparison, alert, form, table, disclosure, footer, Windows notice, version row, progress, confirmation and recovery components. Build default, focused, pressed, disabled, pending, success, error and selected where appropriate. Write error text and instructions in plain language near the affected field or action.

Use **Reveal** (160 ms short fade), **Update** (120–160 ms for status/details), **Sheet** (200–240 ms for menu or dialog), **Press** (80–120 ms) and **Confirm** (180 ms). Navigation loads the new page normally. Avoid blocking page transitions and repeating hero movement. Provide instant or at-most 100 ms fades for reduced motion. Match progress to the actual state. Link keyboard focus to the page heading on route changes and restore focus when closing a popover or modal.

### Figma handoff

Create pages **Foundations**, **Components**, **Website Desktop**, **Website Tablet**, **Website Mobile**, **Download & Support States**, **Windows Update**, and **Prototype & Handoff**. Use Auto Layout, semantic variables and readable layer names. Start with the Home hero and its three preview states, Plans, Download, Release Detail, Install Guide and WU04. Then draw every WEB01–WEB15 and WU01–WU08 family and its relevant states. Include the favicon, official SVG usage, crop guidance for product previews and exportable social preview art.

Link at least these flows.

1. Home → Download → browser handoff → Install Guide → first launch.
2. Mobile browser → Download → Copy download link → open on Windows.
3. Releases → old version notes → current release → Download setup.
4. Windows Check for updates → up to date. Separately link Update available → Download → Verify → Install → Updated → Web release notes.
5. Windows check offline → Retry, and failed verification → official Download page. Show cancel and return-to-app states.
6. Download setup unavailable → Help article → Contact Support → sent/error.
7. Lost release link → 404 → Releases or Download.
8. Home → View plans → Monthly / 6 Months / Yearly → compare allowances → Set up Cloud on Windows. Include an unavailable period, empty catalog and pricing retry.
9. Download → Android → Google Play → sign-in/pairing guide. Include Coming soon and return from the store.

Provide the screen index, layout specs, UI copy, metadata/verification placeholders, download and updater state diagrams, keyboard and reduced-motion variants, and testable acceptance notes for all paths. Design fixtures keep versions and filenames consistent across the website and Windows frames.

## End of prompt
