# Showroom Pulse Website & Admin UI Master Prompt

## Reference review

The [`Web UI/`](<../../Web UI/>) folder was reviewed on 9 December 2026: 19 website and Windows-update PNGs, 15 admin PNGs, 18 admin phone HTML files and the design system [`showroom_pulse_website_design_system.md`](<../../Web UI/showroom_pulse_website_design_system.md>). The full review is in the plan, [§8](../plans/website-admin-windows-updates.md#8-design-review-of-web-ui-9-december-2026).

| Reference finding | Decision for this UI build |
| --- | --- |
| Website frames exist for WEB01–WEB11 and WEB14; phone frames only for WEB01, WEB03, WEB04 | Build every page for phone, tablet and desktop from the design system; missing frames follow the same patterns |
| WEB12 Terms, WEB13 404, WEB15 Account deletion have no frame | Build them from the shared page layout |
| WEB10 Contact is a long form | Replace it with the **slide contact flow** (one question per slide) |
| WEB07 says "enter your license key"; the app has no key field | Use the real first-launch steps (below) |
| WEB01 says mobile is "planned"; the Android app exists but is not public on Play yet | Android text follows a fixture status: **coming soon** until the listing is public |
| WEB11 Privacy is a short template | Keep the live Privacy and Account deletion text **word for word**, restyle it, and add only the new parts in **Privacy policy addition** below |
| Nav says "Editions" on some frames, "Plans" on others | **Plans** everywhere |
| Admin desktop PNGs missing for WA01, WA17, WA18 | Build from their `*_mobile.html` versions and the WA03 shell |
| WA06 shows a browser `.exe` upload | First version: **Select verified installer** from a list; keep the upload states as a later variant |
| Design system points to `components/*.html`, which are not in the folder | Build the component gallery first (Part 0) |
| Design system fixtures use 1.0.5 | Use **1.0.6** (the real current version) everywhere; the admin draft is **1.0.7** |

## Start of master prompt

Build the **Showroom Pulse public website and the Website Admin as UI only**: real, responsive, navigable pages with local sample data and simulated states. **Order: Part 0 (foundation) → Part A (website) → Part B (admin).** Finish and get approval for each part before the next. Everything about Firebase, Auth, Firestore, rules, deploy, real downloads and the Windows app is **out of scope**.

### Hard boundaries

- **No backend.** No Firebase SDK or REST calls, no Auth, no Firestore, no analytics, no external API, no real form submission, no real file upload. Every "load", "send", "save" and "publish" goes through a local mock that waits ~600 ms and returns success, or a failure when a `?state=` URL flag asks for it.
- **Do not touch** `website/public/` (it is live, Google Play links to it), `firebase.json`, `firebase.hosting.json`, `firebase/`, `lib/`, `mobile/`, `tools/`. Do not deploy.
- **Work only in `website/`**, public site and admin in separate folders:

```text
website/
  package.json          npm workspace: dev:site, dev:admin, build, test
  site/                 PUBLIC WEBSITE: plain HTML + CSS + JS modules, no framework
    index.html  features/  plans/  download/  releases/  releases/detail/
    help/  help/install-update/  help/<article>/  contact/  trial/
    privacy/  terms/  account-deletion/  review/  404.html
    css/  js/  assets/
  admin/                WEBSITE ADMIN: React + TypeScript + Vite + Tailwind, base /admin/
    src/app/  src/screens/  src/components/  src/data/  src/lib/  test/
  shared/
    tokens.css          design tokens as CSS variables
    tailwind-preset.js  the same tokens for the admin
    fonts/              Roboto woff2 (400, 500, 600, 700), Material Symbols Outlined subset
    gallery/            component gallery (noindex)
  scripts/build.mjs     copies site/ + shared/ to dist/, builds admin into dist/admin/
  tests/                Playwright checks
  dist/                 generated, git-ignored
```

- `site/privacy/`, `site/account-deletion/` and `site/review/` start as **copies** of the files in `website/public/` (same text, same `review.js`), then get the new header, footer and styles. Do not change their wording, except the additions in **Privacy policy addition** (Part A).
- No external fonts, CDNs or images: everything is local. Use the logo in `website/public/assets/app_logo.svg`.
- Text is **English**, sentence case, plain and short. Currency is `Rs` with lakh grouping (`Rs 1,50,000`). Numbers, versions and sizes use `tabular-nums`.

### Design system (apply everywhere)

| Token | Value |
| --- | --- |
| Colors | white `#FFFFFF`, navy `#0F172A` (ink, outlines, focus), cyan `#06B6D4` (selection, progress), cyan-ink `#0E7490` (links), cyan-soft `#E6F8FB` (selected primary fill), card `#F1F1F2`, selected `#ECECEE`, text-secondary `#494F5D`, border-subtle `#E2E3E5`, border-control `#6F747F`. Nothing else: no gradients, no colored banners, no heavy shadows. Errors, warnings and success use a navy icon and plain text |
| Type | Roboto. Hero 48/56 bold (phone 32/40), page title 36/44 (phone 28/36), section 24/32 semibold, subsection 18/26, body 16/24, meta 14/20. Icons: Material Symbols Outlined 20–24 px, always with a visible label or `aria-label` |
| Spacing | 8, 12, 16, 24, 32, 48, 64, 80 |
| Radius | 8 buttons and fields, 12 cards and previews, 16 dialogs and sheets |
| Buttons | Primary: white fill, 1.5 px navy outline, navy label (cyan-soft fill for the main CTA). Secondary: text link in cyan-ink. One primary action per view |
| Layout | Desktop ≥ 1024 px: 1200 px container, 24 px gutters. Tablet 768–1023 px: one or two columns. Phone < 768 px: 16 px gutters, stacked cards. Reading width 680–760 px. Touch targets ≥ 44 × 44 px |
| Focus | 2 px navy ring with 2 px offset on every control; visible on keyboard use |
| Motion | reveal 160 ms, update 140 ms, sheet 220 ms, press 100 ms, confirm 180 ms; `prefers-reduced-motion`: fades ≤ 100 ms, no movement |
| Words | Stock, Sales, Installments, Reports, Available cash, Lifetime, Cloud, witness (not "guarantor") |

### Fixtures (one file per part)

`site/js/fixtures.js` and `admin/src/data/fixtures.ts` hold the same sample data; label them as samples in code comments.

- **Windows release:** 1.0.6 (build 6), 9 Dec 2026, Windows 10/11 x64, `ShowroomPulse_Setup_v1.0.6.exe`, 43 MB, a sample SHA-256. Older: 1.0.5, 1.0.4, 1.0.3 with short notes. Admin draft: 1.0.7 (build 7).
- **Cloud plans** (Monthly / 6 Months / Yearly, PKR): Basic 1,500 / 7,500 / 14,000; Pro 3,000 / 15,000 / 28,000; Max 5,000 / 25,000 / 48,000. Phones 1 / 3 / 5, branches 1 / 2 / 3, staff 2 / 5 / 10, support Standard / Standard / Priority. Free trial 15 days, Lifetime-to-Cloud discount 20%.
- **Lifetime license:** Rs 15,000, one-time, works offline.
- **License extensions:** 1 month, 6 months, 1 year with **no price yet**: show "Ask for the price" and the WhatsApp action.
- **WhatsApp:** 0323-2224008, link `https://wa.me/923232224008?text=<encoded message>`.
- **Android status:** `comingSoon` (default), `available` (`https://play.google.com/store/apps/details?id=com.showroompulse.mobile`), `unavailable`; switchable with `?android=`.
- **Screenshots:** the real Windows app screenshots in `assets/screenshots/` (Dashboard, inventory, installments, reports) and phone screenshots in `assets/screenshots/mobile/`, converted to WebP with width and height set.

### Shared components (Part 0, shown in `shared/gallery/`)

Site header (logo, nav **Features · Plans · Releases · Help**, **Download for Windows** button; phone: menu button opening a full-height sheet), footer (Download, Install & update guide, Contact, Privacy, Terms, Account deletion, © Coding District), breadcrumb, buttons (primary, secondary, icon, with icon, busy, disabled), segmented control (period switch), chip, card (plain, action, interactive), plan card, release card, platform card, step list, accordion, alert (info, warning, error with navy icon), text field with inline error, phone number field, progress bar (determinate, indeterminate), stepper, skeletons, empty state, error block with **Try again**, toast, sheet and dialog, copy-to-clipboard with "Copied" feedback, WhatsApp button, Google Play badge (official artwork, `available` state only).

**Part 0 is done when** the gallery shows every component in all its states at 360, 768 and 1280 px, keyboard focus is visible on each, and `website/public/` is unchanged.

### Part A · Public website

Every page: phone, tablet and desktop; page `<title>` and meta description; share image; a skeleton → content → error state for every block that will later be live (simulate with `?state=loading|error|empty`).

| Page | Route | Build |
| --- | --- | --- |
| **WEB01 Home** | `/` | Hero: **Your showroom, in one place.**; sub-line about stock, sales and installments on the Windows PC; **Download for Windows**, **Start free trial** (→ contact flow, Free trial chosen), **View plans**; Android line by status; version line `v1.0.6 · Windows x64`. Product preview with tabs **Overview · Stock · Installments** using the real screenshots. "Built for daily showroom work" (3 cards), "Lifetime or Cloud" (2 cards: Lifetime Rs 15,000 one-time offline; Cloud with phone app and plans from Rs 1,500/month), Android owner app strip with phone screenshots, final download band |
| **WEB02 Features** | `/features/` | Anchor chips: Stock & Procurement, Sales & Installments, Customers, Reports & Tax, Investment, **Cloud & Android** (live sync, pair a phone by QR, masked CNIC and phone, read-only phone). Each: short text, 3 checks, one screenshot or sample table. End: download band |
| **WEB03 Plans & Editions** | `/plans/` (`/editions/` → here) | **Free trial** card (15 days, **Start free trial**). **Windows Lifetime** card: Rs 15,000 one-time, offline, all modules, **Get Lifetime** (→ contact flow, Lifetime chosen). **Extend your license**: 1 month, 6 months, 1 year, "Ask for the price". **Cloud plans**: period switch, Basic/Pro/Max cards (Pro marked Popular), allowances, trial and 20% Lifetime discount note, **Set up Cloud on Windows** (→ guide anchor). States: loading, a period with no prices, no active plans, error with Lifetime still visible |
| **WEB04 Download** | `/download/` | Release card (version, file name, platform, architecture, date, size), **Download setup** (shows "Download started" and a local `#` link only), **Copy download link**, "File details" accordion (SHA-256), Release notes and How to install links. Side cards: Android (by status), "Installing on a phone? Open this link on your Windows PC", "Already installed? Settings → Updates". States: no release, error, unsupported device message on phone |
| **WEB05 Releases** | `/releases/` | Newest first, Latest badge on 1.0.6, short summary, **Read release notes**; download link only on the latest |
| **WEB06 Release detail** | `/releases/detail/?version=` | Version, date, summary, What's new, Fixes, Before updating; older version shows "This is an older version" with a link to the latest; unknown version → 404 content |
| **WEB07 Install & update guide** | `/help/install-update/` | Anchors: **Install Windows**, **Get your license**, **Update Windows**, **Set up Cloud**, **Install Android**. Get your license: open the app → it shows your PC ID → **Request free trial** in the app (or send the PC ID on WhatsApp) → the app opens by itself when approved. No license key. Troubleshooting accordions |
| **WEB08 Help center** | `/help/` | Search (filters the local article list), categories Download & install, Updates, Licensing, Cloud, Backups, Phone app; no results → Contact |
| **WEB09 Help article** | `/help/<article>/` | Two sample articles: "Installer won't open" and "My PC ID changed"; steps, related links |
| **WEB10 Contact flow** | `/contact/` (`/trial/` opens it on Free trial) | See below |
| **WEB11 Privacy** | `/privacy/` | Existing text, new shell, in-page anchors, plus the **Privacy policy addition** below |
| **WEB12 Terms** | `/terms/` | Placeholder sections (website use, installer, licensing, Lifetime, license move, payments, support) clearly marked "Draft, pending approval" |
| **WEB13 Page not found** | `404.html` | Short title, **Go to homepage**, Download, Help |
| **WEB14 Service error** | shared block | "Information temporarily unavailable", **Try again**, Help, Contact; used inline by Plans, Download, Releases |
| **WEB15 Account deletion** | `/account-deletion/` | Existing text and mail action, new shell |

**WEB10 contact flow** (no long form): full-page card with progress (**1 of 4**), **Back**, one question per slide, big tappable choices, and **Continue on WhatsApp** on every slide.

| Slide | Question | Input |
| --- | --- | --- |
| 1 | How can we help? | Chips: Free 15-day trial · Buy Lifetime (Rs 15,000) · Extend my license · Help with install or update · Something else |
| 2 | Your name and showroom? | Name; showroom (optional for Help) |
| 3 | Your WhatsApp number? | `03XX-XXXXXXX`, formatted and checked while typing |
| 4 | Depends on slide 1 | Trial / Lifetime / Extend: **PC ID** (locked with ✓ when it came in the link; otherwise "Install the app first: it shows your PC ID" + **Download for Windows**). Help / Something else: one line |
| Done | Request sent | What happens next, **Send on WhatsApp** (prefilled with topic, name, showroom, PC ID); Lifetime / Extend also show the price and payment accounts (fixtures) with "send the receipt on WhatsApp" |

**Opened from the Windows app:** `/contact/?pc=<PC ID>&topic=trial|extend|lifetime` skips slide 1 and fills the PC ID, so it is 3 slides. Build this variant too (fixture PC ID `4C4C4544-0042-3510-8050-B4C04F4E4B32`); an invalid `pc` value is ignored.

Variants: sending, offline (answers kept, WhatsApp offered), already requested, invalid number, and a hidden honeypot field. Phone: one slide fills the screen and the keyboard never hides **Continue**. Focus moves to each new question; Back keeps answers. Enter submits the slide.

### Privacy policy addition (WEB11, WEB15)

The new contact flow, the license requests and the update check collect data the live policy does not mention yet, so the policy must say so **before** the contact flow goes live (plan §12.5). In this UI phase, add the text below; keep every existing sentence as it is.

1. **WEB11, new section** after section 3, `id="requests"`, titled **"4. Website requests, Windows license and updates"** (renumber the later sections 5–7 and fix their anchors and the in-page links):
   - *Contact and license requests.* "When you use the contact flow on our website, or open it from the Windows app, we receive your name, showroom name, WhatsApp number, the topic you chose, an optional short message or city, and, for a trial, extension or Lifetime request, your PC ID. We use them only to answer you on WhatsApp and to issue or renew your license. If you tap Send on WhatsApp, your message is handled by WhatsApp under its own privacy policy."
   - *PC ID.* "The Windows app shows an ID built from your computer's hardware (the motherboard identifier). A license is tied to this ID so it works only on your showroom PC. The ID contains no personal information and no showroom records."
   - *Payments for a license.* "If you pay for an extension or Lifetime, we keep the method, amount, transaction ID and the receipt you send, to confirm the payment and to keep our accounts."
   - *Update checks.* "The Windows app checks our website for a newer version at start and about every six hours. The check reads public release information; it sends no showroom records. Like any website request, our host sees your IP address."
2. **Retention** (in the current section 4, now 5): add "Contact and license requests are kept for 90 days after they are closed; license and payment records are kept as long as the license is active and as required for our accounts."
3. **Dates:** change "Effective date" and "Updated" to **December 2026**; show a small "Draft — not live" note above the new section, marked `data-preview-only` so the production build removes it.
4. **WEB15 Account deletion:** add one line under the existing text: "To remove a contact or license request, message us on WhatsApp 0323-2224008 with your WhatsApp number or PC ID."
5. **Done when:** every new anchor works, the old text is unchanged (`diff` against `website/public/privacy/index.html` shows only the added section, the renumbering and the dates), and the page passes the same 360–1440 px checks.

**Part A is done when:** every page works at 360, 390, 768, 1024, 1280 and 1440 px without sideways scroll; keyboard-only use works; Lighthouse on phone ≥ 90 for performance and accessibility; `scripts/check-links` finds no broken link; Playwright clicks Home → Download → Copy link, Plans period switch, and the contact flow end to end; the owner approves a local preview (`npm run dev:site`).

### Part B · Website Admin

React + TypeScript + Vite + Tailwind with the shared preset; served at `/admin/`; `noindex`. A **mock data layer** (`src/data/mock/`) implements the same TypeScript interfaces the real layer will use later (`ReleaseRepo`, `ContentRepo`, `AndroidRepo`, `PlansRepo`, `ActivityRepo`, `SupportRepo`, `SessionRepo`), so wiring Firebase later changes no screen. Sign-in accepts any email with password `preview` and shows the role **Owner**.

Shell: desktop sidebar (Dashboard, Windows Releases, Android, Website Content, Media, Plans Preview, Activity, Support, Settings) + top bar (**View website**, account menu); phone: top bar with menu sheet, as in the `*_mobile.html` files.

| Screen | Route | Build |
| --- | --- | --- |
| **WA01 Sign in** | `/admin/sign-in` | Email, password with show/hide, busy, wrong password, offline, no access |
| **WA02 Password recovery** | `/admin/recover` | Email, generic "If this account exists…" confirmation, back |
| **WA03 Dashboard** | `/admin` | Current release card, Android status card, drafts needing action, recent activity, **New Windows release** |
| **WA04 Windows releases** | `/admin/releases` | Filters All / Draft / Published / Previous / Withdrawn; table (phone: cards); loading, empty, error |
| **WA05 Release details** | `/admin/releases/:id/edit` | Stepper **Details → Installer → Release notes → Review**; version, build, title, minimum supported build; duplicate version error |
| **WA06 Installer** | `/admin/releases/:id/installer` | **Select verified installer** list (file, size, SHA-256, verified time); none-yet state with "Run the release command on the developer PC"; later variant with upload states kept behind a flag |
| **WA07 Release notes** | `/admin/releases/:id/notes` | Short summary (in-app), What's new, Fixes, Before updating, as plain-text lists; live preview; saved / unsaved / saving |
| **WA08 Review & publish** | `/admin/releases/:id/review` | Previews of Download card and Windows update card; **Publish release** confirmation sheet; publishing, published, failed, conflict ("Someone published meanwhile, reload") |
| **WA09 Release details & withdraw** | `/admin/releases/:id` | File, notes, timeline, public links; **Withdraw release** sheet with reason and fallback choice |
| **WA10 Android / Google Play** | `/admin/android` | Listing URL with **Test link**, status radio (Coming soon / Available / Temporarily unavailable), live Home + Download preview, **Publish settings** |
| **WA11 Website content** | `/admin/content` | Pages list with draft / published and last updated |
| **WA12 Page editor** | `/admin/content/:page` | Structured fields (headline, sub-line, button labels, sections), desktop / phone preview toggle, Save draft, Review, Publish, discard, conflict |
| **WA13 Media** | `/admin/media` | Grid of images with alt text, where used, replace / remove (blocked while in use), invalid file and too-large states |
| **WA14 Plans preview** | `/admin/plans` | Read only: period switch, plan cards, Lifetime Rs 15,000, extensions, trial, discount, WhatsApp number, "Edit these in the License Manager" note |
| **WA15 Activity** | `/admin/activity` | Filter by action and date; detail drawer |
| **WA16 Account & access** | `/admin/settings` | Account, role Owner, session, **Sign out** confirmation; "Team roles later" note |
| **WA17 Support inbox** | `/admin/support` | The contact-flow requests: filter New / Open / Closed; detail with topic, name, showroom, WhatsApp, PC ID; **Reply on WhatsApp** (prefilled), **Mark closed** |
| **WA18 Access & recovery** | shared | Sign-in required, session expired, no permission, not found, service error, with the right action |

**Part B is done when:** every screen and state works on mocks at 360, 768 and 1280 px; the release wizard keeps its data between steps and on reload (mock stored in `sessionStorage`); Vitest covers wizard steps, field checks and the publish sheet; Playwright runs sign-in → new release → publish → withdraw; the built admin is below 300 KB gzip.

### Later (not in this prompt)

Firestore data, rules, Auth and claims, real contact submissions, real release artifacts, deploy and the Hosting switch to `website/dist`; the Windows license screens (WL01–WL05), License Manager requests (LM01–LM03) and the Windows updater screens (WU01–WU08). See the [plan](../plans/website-admin-windows-updates.md), phases 3–6.
