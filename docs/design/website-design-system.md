# Showroom Pulse Website Design System

Version 1.0 · Public website and Windows Updates handoff

Use this system with the [website Figma prompt](website-figma-ui-ux-prompt.md). It shares the primitives of the [mobile design system](mobile-design-system.md). The Windows update companion uses the existing [desktop design system](DESIGN_SYSTEM.md) for its shell. Use the public website for product information, live plan comparison, Windows and Android downloads, releases and help.

## 1. Brand and visual hierarchy

- Use the official Showroom Pulse motorcycle mark in its original proportions and colors. Pair it with the product name in the header. Use the mark in the favicon with clear space. Verify visibility on white and in small browser tabs. [Official SVG](../../assets/app_logo.svg) · [JPEG preview](../../assets/app_logo.jpeg)
- Keep the canvas white and the product explanation brief. On Home, lead with the showroom task, Windows CTA and a useful product preview. On Download, give Windows and Android a clearly labeled platform card and the appropriate action. On Help and Release notes, lead with the content the user opened.
- Limit cards to grouped information, such as a platform download, a plan or a release. Use lines, section spacing and short labels for routine items. The Windows product preview gets a simple border and product-accurate proportions. Remove live showroom/customer data from public screenshots. Approved Google Play badge artwork keeps its original colors in the published Android state. [Google Play branding](https://developer.android.com/distribute/marketing-tools/brand-guidelines)
- Use a consistent 20–24 px rounded-outline icon set with a 2 px stroke. Add visible labels to actions and meaningful accessible names to icon-only controls. Use text and icon shape to distinguish outcomes.

## 2. Palette, typography and spacing

Publish the website variables in one white-theme Figma collection. Everything in the interface derives from the three primitives. Approved product screenshots and the logo retain their own colors.

| Token | Value | Use |
| --- | --- | --- |
| `color/white` | `#FFFFFF` | Page canvas, header, footer, fields, buttons and overlays |
| `color/navy` | `#0F172A` | Primary ink, icons, focus, button outlines and card tint base |
| `color/cyan` | `#06B6D4` | Small accent, selection marker and progress |
| `surface/card` | Navy at 6% over white, `#F1F1F2` | Installer panel, grouped feature content and release summaries |
| `surface/selected` | Navy at 8% over white | Pressed inset, selected state and small highlight surfaces |
| `text/secondary` | Navy at 76% over its surface | Version metadata, hints and descriptions |
| `border/subtle` | Navy at 12% over its surface | Decorative dividers and thumbnail borders |
| `border/control` | Navy at 60% or deeper | Meaningful edge of input and secondary action |
| `border/focus` | Navy, 2 px with 2 px offset | Keyboard focus on light surfaces |
| `overlay/scrim` | Navy at 32% over the page | Drawer or dialog background |

Set opacity on fills and dividers so foreground text and icons retain contrast. Use navy as the text color for links and cyan for secondary indicators with a navy shape or label. Use 4.5:1 contrast for normal text and 3:1 for large text and meaningful edges.

| Roboto style | Desktop size / line height | Phone size / line height | Weight |
| --- | --- | --- | --- |
| Hero | 48 / 56 | 36 / 44 | 700 |
| Page title | 36 / 44 | 30 / 38 | 700 |
| Section | 24 / 32 | 22 / 30 | 600 |
| Card or article subsection | 18 / 26 | 18 / 26 | 600 |
| Body and control | 16 / 24 | 16 / 24 | 400 or 600 for emphasis |
| Supporting and metadata | 14 / 20 | 14 / 20 | 400–500 |

Use tabular numerals for versions, file sizes and progress values where supported. Let filenames wrap. Use 8, 12, 16, 24, 32, 48, 64 and 80 px spacing variables. Use 8 px button/field corners, 12 px cards and 16 px overlay corners. Use 16–24 px padding within substantial cards. Reserve large spacing for separate sections and avoid using it between related labels.

## 3. Responsive structure

| View | Layout |
| --- | --- |
| Desktop `≥ 1024 px` | Frame at 1440 px, validate at 1280 px. Center content up to 1200 px with 24 px gutters. Header uses full navigation and Download. Home hero uses a 5/7 column balance between copy and product preview. |
| Tablet `768–1023 px` | Frame at 768 px. Use one or two columns depending on readable minimum width. Switch the header to the compact menu when links no longer fit. |
| Phone `< 768 px` | Frames at 390 and 360 px. Use 16 px gutters and stacked cards/comparisons. Keep section navigation, Download and Help discoverable. Put the installer facts and action above secondary details. |
| Long-form content | Limit article/policy measure to approximately 680–760 px. Place related actions after the relevant section. Allow headings, filenames and release comparisons to wrap. |

Use targets at least 44 × 44 CSS px on touch devices. Reflow at 200% zoom. Ensure interface controls remain usable in compact headers and browser tabs with narrow widths. Skip to content moves focus to the main region. Mark current navigation accessibly. On client-side route changes, set the document title and place focus at the primary heading where needed. Focus returns to the opener after dismissing menus, dialogs and disclosures. Preserve query and scroll position on returning to release and help lists.

## 4. Core components

Use editable Auto Layout components with reusable icon and content slots. Build responsive instances for the widths above. Document which fields are optional. Use explicit selected, disabled, pressed, focused, pending, error and success variants when applicable.

| Component | Contract |
| --- | --- |
| Header / mobile menu | White surface, logo left and Download in a stable position. Active nav combines a visible marker and label emphasis. Menu closes on selection or Escape. |
| Footer / breadcrumb | Plain links for Download, install help, contact and policies. Breadcrumb appears on nested pages, wraps cleanly and supports direct landing. |
| Primary button | White fill, 1.5 px navy outline, navy medium or bold text and stable dimensions when busy. Use the primary action once per decision. |
| Secondary button / link | White with a thinner outline for secondary action. Use an underlined navy link in prose. Use anchor links for navigation and buttons for actions. Give external targets meaningful labels. |
| Hero preview and screenshot tabs | Left-aligned headline and CTA, with a Windows preview framed in a light navy-tinted surface. Overview, Stock and Installments tabs have a cyan keyline and stable preview dimensions. Stack CTA, tabs and cropped previews on small screens. Add a published Android companion view where it fits. Provide readable image descriptions and keyboard navigation. |
| Windows installer summary | Version, platform, architecture, release date, optional file size and **Download setup**. Put file details, checksum and troubleshooting in secondary placement where applicable. |
| Android download card | Android companion summary, Cloud account requirement for live R1 data and configured **Get it on Google Play** destination. Provide published, coming soon and unavailable variants. Preserve access to the Windows card while Android is pending. |
| Release row and detail | Version, date and short summary in the list. In detail, show changes, fixes and relevant update notes. Distinguish latest and past versions with a readable caption. |
| Edition comparison | Shared row labels and two clear columns on desktop. On phone repeat the row label and edition context as needed. Use plain availability labels. |
| Billing period and Cloud plan card | Monthly, 6 Months and Yearly slots from active Firebase offers. Show category, full PKR price per chosen period, owner phones, branch allowance, staff logins and support tier. Use neutral text for eligible trial or discount information. Keep the one-time Windows Lifetime section separate. |
| Alert and progress | Navy icon, short status and next step. Use cyan progress with readable text and an accessible stage name. Expose known byte progress or an indeterminate indicator. |
| Support form and disclosure | White and navy field outline, visible labels, inline errors, preserved input and acknowledged outcome. Guide disclosure buttons keep their title and expanded state available to assistive technology. |
| Windows Updates panel | Match Settings layout, action sizes and typography. Show installed version during all checks. The shell notice opens the panel only after an applicable release is found. Keep action and error placement stable. |

## 5. Download and update state rules

| Situation | UI content and action |
| --- | --- |
| Available to download | Show official installer details and link to its release notes. Suggested display example is `ShowroomPulse_Setup_v1.0.5.exe`. Read actual file identity and metadata from the published release. |
| Browser handoff | Say **Download requested** when the browser starts handling it. Offer **Try download again** and installation help. |
| Phone browser | Show release notes and instructions to open on a Windows PC. Provide **Copy download link** and a confirmed copied state. |
| Android published | Link directly to the official Google Play listing through its approved badge or action. Add the sign-in/pairing help route. [Google Play linking guidance](https://developer.android.com/distribute/marketing-tools/linking-to-google-play) |
| Android coming soon or link unavailable | Show the corresponding text state and the Windows download and Help paths. |
| No release or temporary failure | Show the reason, Try again and contextual Help. Use **Download setup** only when a supported published artifact is available. |
| Checking / up to date | Show the installed version and checking status. A successful no-update result shows **You’re up to date** and the last check time. A failed check retains an actionable reason. |
| Update available | Show installed and available versions, **Download update**, optional size and **View release notes**. Keep **Not now** available before installation begins. |
| Downloading, verifying and ready | Show the real stage. Cancel where supported. Present **Install update** after validation and explain the app will close before setup. |
| Retry or blocked installer | Keep installed version visible and offer retry or the official download page. Show an appropriate message for connectivity, compatibility, verification or installer start failures. |
| Updated | On the next launch, show the installed version and **What’s new** once the new version is observed. |

The website and Windows panel use the same facts from the published release. Define an editable handoff map for version/build, platform/architecture, publish date, installer identifier and URL, changelog route, and optional size, verification metadata and supported system version. Display signer information or checksum only when available. Link users to approved release records and support endpoints. Keep file delivery, app discovery and license status as separate UI states.

### Plan catalog states

Size the loading placeholders to the billing control and card layout. Use the public Firebase plan data to sort active offers, select available periods and populate the cards. After a period change, announce the new selection and update the visible prices and comparison rows together. If the request fails, keep the Lifetime section, help and Windows download available and show **Try again** in the catalog. If no published plans are available, show that state in the Cloud section. Use Figma fixture values only in the library and prototype. [Catalog data and dummy plans](website-figma-ui-ux-prompt.md#cloud-plan-catalog-and-figma-fixtures)

## 6. Motion and accessibility handoff

| Motion token | Timing | Application |
| --- | --- | --- |
| `motion/reveal` | 160 ms | One-time grouped fade on a hero, panel or newly found release |
| `motion/update` | 120–160 ms | Update the result, progress label, accordion or inline error only |
| `motion/sheet` | 200–240 ms | Compact menu or dialog entry and return |
| `motion/press` | 80–120 ms | Inset feedback on the original control |
| `motion/confirm` | 180 ms | Recorded success, copied link, support acknowledgement or installed update |
| `motion/reduced` | Instant to 100 ms | Static change or simple fade without position shifts |

Use motion after the user acts or a verified result arrives. Keep page navigation immediate and reveal content with no artificial delay. Use live status text for progress and error announcements. Test keyboard traversal, menu dismissal, recovery focus, phone long-link wrapping and reduced motion. Use labeled charts and assets only when they add information.

## 7. Figma delivery and acceptance

- Cover WEB01–WEB14 and WU01–WU08, including phone and tablet adaptations, unsupported device, missing release, support form feedback and update failure examples. Document the website-to-app link destinations and how focus returns.
- Validate a Windows first install, Android Play Store handoff, hero preview tabs, plan-period switching, catalog failure/retry, archived release leading to current download, Windows up-to-date check, optional update through install and failed download recovery. Verify the same version, platform and filename appear throughout each Windows sample journey.
- Hand off tokens, components with variants, copy and placeholders, screenshot crops, title/description/social card reference, and prototype paths. Use actual published release, pricing, policy and support content before launch.

### Copy-paste prompt for the website library

> Build a responsive Showroom Pulse website component library in Figma. Use pure white #FFFFFF for canvas, controls and buttons, Windows navy #0F172A for text and outlines, and cyan #06B6D4 for selection and progress. Tint cards with 6% navy over white. Use white primary buttons with a 1.5 px navy outline, Roboto typography, a centered 1200 px container, and layouts for 1440, 768 and 390 px. Use the official product mark. Build header, footer, buttons, keyboard-accessible hero preview tabs, Windows download and Android store cards, Firebase plan cards, billing period selector, release views, help form, alerts and Windows update states. Demonstrate responsive reflow, keyboard focus, actual outcome states and reduced motion. Use the same release metadata on the public Download page and Windows Updates panel.
