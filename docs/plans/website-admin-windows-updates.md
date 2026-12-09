# Showroom Pulse Website, Admin and Windows Updates

**Implementation plan · 9 December 2026**

Website se naya customer Windows setup download karega. Jo customer pehle se Windows app use karta hai usko internet milne par **Update available** dikhega. **Download & install** dabane ke baad app installer download aur verify karegi, current work safely close karegi, aur setup chalaye gi. Windows ki permission prompt aaye to user usko approve karega. Installation ke baad app apne aap khulegi jab Windows restart ki zaroorat na ho.

## 1. Current state

| Area | Repo mein abhi kya hai | Plan ka deliverable |
| --- | --- | --- |
| Website | Firebase Hosting config aur static homepage, Privacy Policy, Account Deletion aur private review route | Product site with Windows setup, Firebase plans, release notes, Help and public Play Store link when available |
| Design | `Web UI/` has 19 website and update PNGs, 15 admin PNGs and 18 admin phone HTML files. Some frames are missing and some content is wrong; see §8 | Responsive implementations based on the existing design system, after the §8 fixes |
| Trial and license requests | A new PC shows the blocked screen with its PC ID and **Copy ID**; the owner sends the ID by hand. The License Manager creates the license and the app picks it up from `licenses/<PC id>` | Request a free trial, an extension or Lifetime from the website and from the app; the License Manager lists the requests and keeps the payments (§9) |
| Windows setup | Inno Setup, Windows x64 build path, fixed AppId, existing installer license flow. Current workspace reports version **1.0.6**, build **6** | Signed, versioned setup with a verified in-place upgrade path |
| Windows update | Installer links to the website and app already has a shared shutdown path | Online checks, Settings → Updates, download, verification, install, resume and recovery |
| Admin | Website admin design and the existing Showroom Pulse Admin Windows tool for licenses and Cloud | Browser admin for releases, website content, Android status and contact requests (Phases 2–3); licenses, trials, prices and payments stay in the License Manager (§9) |

The version in the workspace is an implementation reference. Record the actual public Windows installer version before choosing the first update version. [Website prompt](../design/website-figma-ui-ux-prompt.md) · [Design system](../design/website-design-system.md) · [Admin prompt](../design/website-admin-figma-ui-ux-prompt.md) · [Installer](../../installer/setup.iss)

## 2. Architecture

```mermaid
flowchart LR
    Build["Windows release workflow"] --> Asset["Public versioned setup .exe"]
    Build --> Verified["Verified release record"]
    Admin["Website Admin"] --> Publish["Publish or withdraw"]
    Verified --> Publish
    Publish --> Catalog["Firebase public release catalog"]
    Catalog --> Site["Website Download and Release notes"]
    Catalog --> App["Windows Settings → Updates"]
    Site --> Asset
    App --> Asset
```

| Piece | Proposed home | What it does |
| --- | --- | --- |
| Public website and admin UI | Existing Firebase Hosting site, using `firebase.hosting.json` | Responsive website, private admin sign-in, existing policy and reviewer URLs |
| Public catalog | Firestore, narrow public read rules | Current Windows release pointer, published notes, public site config and Android link |
| Cloud pricing | Existing `plans/{planId}` and public trial and discount fields in `billing/config` | Windows and website use the same active Cloud plans. Existing Showroom Pulse Admin manages source pricing |
| Installer binaries | GitHub Releases on a public distribution repository containing release assets and distribution notes | Immutable link per version/build for website downloads and Windows updates. Confirm the asset downloads without GitHub sign-in. Use a separate public distribution repo if the product source repo is private |
| Artifact verification | `license_admin release` on the developer PC (§11 row 2) | Check the exact bytes and SHA-256, write and sign the Ed25519 manifest; Authenticode when the setup is code-signed (§12.2) |
| Windows updater | Small Flutter update service and a Windows install handoff | Discover, download, validate, close safely, start setup and report the outcome |

**Hosting cost assumption.** Keep the first version compatible with Firebase Spark within its quotas. Spark Hosting blocks Windows executable uploads. GitHub Releases is the proposed binary host. Website admin initially attaches an artifact already uploaded by the release workflow. Direct EXE upload from the browser is a later integration with a trusted upload service and scoped credentials. Confirm certificate or signing-service cost separately before enabling one-click installation. [Firebase Hosting limits](https://firebase.google.com/docs/hosting/faq-and-troubleshooting?hl=en) · [GitHub Releases limits](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases)

### Technology decision

| Component | Stack | Implementation boundary |
| --- | --- | --- |
| Public site | **HTML, CSS and browser JavaScript modules** | Keep page headings, descriptions, navigation, help and policies in HTML. Load live prices, download details and release notes from Firestore. Update the live sections in place and keep the rest of the page readable on a failed request |
| Admin | **React, TypeScript, Vite and Tailwind** (tokens preset, §6) | Build the release wizard, previews, drafts, tables and publish feedback as a client-side app mounted at `/admin/`. Use Firebase Auth, the Firestore Web SDK and typed validation at data boundaries |
| Hosting and database | **Existing Firebase Hosting, Auth, Firestore and Security Rules** | Serve `website/dist` (site + `/admin/`) from the same domain. Use Rules and transactions for permissions and publication. The initial flow can operate on Spark without a web server or Cloud Functions |
| Windows update UI | **Existing Flutter, Dart and GetX** | Reuse Settings, app startup, current Firestore REST client where suitable, and backup services. Keep network and version logic testable without Flutter UI |
| Windows install | **Inno Setup, started by a detached PowerShell wrapper** (§12.1) | Keep the existing Inno AppId. The wrapper waits for the app to exit, runs the verified setup, records the exit code or a UAC cancel, and relaunches the app as the normal user. No native helper |
| Release distribution | **GitHub Releases plus a trusted release workflow** | Build, sign, upload and verify the immutable setup before it is selectable in Admin. A protected operator CLI can perform verification and attestation first. Automate those exact steps in CI after the signing setup is ready |

Public HTML follows the implementation used by the current policy pages. The admin bundle can be deployed as static assets on Firebase Hosting. [Flutter web guidance](https://docs.flutter.dev/platform-integration/web/faq) · [Vite deployment guide](https://vite.dev/guide/static-deploy#google-firebase)

### Repository and Hosting layout

All web work lives in the existing **`website/`** folder (where the Privacy, Account deletion and reviewer pages are today), with the public site and the admin in **separate folders**. Nothing for the web goes anywhere else in the repo.

```text
website/
  README.md                 How to preview, build and deploy (site, admin, both)
  package.json              One npm workspace: scripts build, preview, test, deploy:preview
  site/                     PUBLIC WEBSITE (plain HTML, CSS, JS modules) - today's website/public/ moved here
    index.html              WEB01 Home
    features/index.html     WEB02
    plans/index.html        WEB03 Plans & Editions
    download/index.html     WEB04
    releases/index.html     WEB05
    releases/detail/index.html  WEB06 (?version=)
    help/index.html         WEB08, help/install-update/ WEB07, help/<article>/ WEB09
    contact/index.html      WEB10 contact flow (trial/ redirects here with Free trial chosen)
    privacy/index.html      WEB11 (existing text kept word for word)
    terms/index.html        WEB12
    account-deletion/index.html  WEB15 (existing)
    review/                 Private Play reviewer page (existing, untouched)
    404.html                WEB13
    css/                    site.css (uses ../shared/tokens.css), components
    js/                     data.js (Firestore REST reads), contact-flow.js, plans.js, download.js, fixtures.js
    assets/                 logo, screenshots (WebP), share image, fonts
    robots.txt, sitemap.xml
  admin/                    WEBSITE ADMIN (React + TypeScript + Vite + Tailwind), served at /admin/
    index.html
    vite.config.ts          base: /admin/
    src/
      app/                  routes, shell (sidebar, top bar, phone menu)
      screens/              WA01-WA18, one folder per screen
      components/           admin components on the shared tokens
      data/                 types, mock data layer (Phase 2), Firebase layer (Phase 3)
      lib/                  validation, formatting (PKR, dates), auth guard
    test/                   Vitest
  shared/                   USED BY BOTH
    tokens.css              design system tokens as CSS variables
    tailwind-preset.js      the same tokens for the admin
    fonts/                  Roboto woff2, Material Symbols subset
    gallery/                component gallery (noindex, Phase 0)
  scripts/
    build.mjs               copy site/ + shared/ -> dist/, build admin/ -> dist/admin/, check required pages
    check-links.mjs         link checker for dist/
  tests/                    Playwright smoke tests for the site and the admin
  dist/                     GENERATED, git-ignored: what Firebase Hosting serves
firebase.hosting.json       "public": "website/dist" (was website/public)
firebase/firestore.rules    access rules for public reads, drafts, requests and publication
```

- **Move once, keep the URLs.** Phase 0 moves `website/public/` to `website/site/` with `git mv` (history kept) and switches `firebase.hosting.json` and `firebase.json` to `website/dist`. Every URL stays the same (`/privacy/`, `/account-deletion/`, `/review/`), so the Play Console and the app links keep working. Update `website/README.md` and `docs/design/website-figma-ui-ux-prompt.md` links in the same commit.
- `scripts/build.mjs` copies `site/` and `shared/` into `dist/`, builds the admin with base `/admin/` into `dist/admin/`, and **fails** if `privacy/index.html`, `account-deletion/index.html` or `review/index.html` is missing. `dist/` and `node_modules/` are git-ignored; the npm lockfile is committed.
- Every deploy goes through `npm run build` first; `firebase deploy --only hosting` without a build is never used.
- Hosting rewrites: only `/admin/**` falls back to `/admin/index.html` (the React router); the public site keeps clean URLs and its own `404.html`. `/admin/` and `/review/` send `X-Robots-Tag: noindex` and keep the reviewer's `no-referrer` header.
- Release notes and page text are stored as structured fields or plain text, never raw HTML. One URL checker with an allowed host per use (GitHub release hosts, `play.google.com`, `wa.me`).
- Phase 2 runs the admin on mocks; Phase 3 tests it against the Firebase emulators, then on a Hosting **preview channel**, before production.
- Non-web parts stay where they are: the updater in `lib/app/core/update/`, the installer in `installer/setup.iss`, the release command in `tools/license_admin/`.

## 3. Public website

Use the existing product mark, white background, navy text and outlines, light navy cards and cyan accents. Use synthetic showroom screenshots and keep the download action visible on phone and desktop.

| Page | Content and user action |
| --- | --- |
| **Home** `/` | Hero with Windows product screenshot tabs for Overview, Stock and Installments. **Download for Windows** and **View plans**. Show Android availability and concise sections for key showroom tasks |
| **Features** `/features/` | Procurement and stock, cash and installment sales, customer records, reports and tax, investment, and the current Cloud and Android features |
| **Plans & Editions** `/plans/` (`/editions/` redirects here) | Separate one-time Windows Lifetime from recurring Cloud plans. Monthly, 6 Months and Yearly selector, active plans sorted by Firebase order, PKR total per period, trial and eligible Lifetime discount. Display branch and staff limits alongside the features actually shipped. Keep sample pricing in design and tests |
| **Download** `/download/` | Windows version, date, architecture, verified installer size, **Download setup**, **Release notes** and **How to install**. On phone, keep a copyable Windows link. Android card points to the official Play listing when available, otherwise shows **Coming soon** or **Temporarily unavailable** |
| **Releases** `/releases/` and release detail | Published notes newest first, with version, fixes, compatibility and known issues. Keep older notes available. Enable old installer links only for versions approved for distribution |
| **Help and Contact** `/help/`, `/help/install-update/`, `/contact/` | Fresh install, licensing, Windows updates, manual recovery, Cloud setup, backups and mobile pairing. Contact is the step-by-step flow in §9 (free trial, Lifetime, extension, help) with WhatsApp 0323-2224008 at every step |
| **Policies** `/privacy/`, `/account-deletion/`, `/terms/` | Preserve existing public policy URLs and published content. Publish Terms once approved. Keep Android's store and in-app links working |
| **Errors** | Missing page, unavailable catalog and temporary service error with retry. Show a compatible fallback download only when it is still approved |

Protect the existing reviewer route and headers during Hosting deploys. Keep the **Google Play** button independent of Windows release publication. Use the Android listing URL only after public availability is verified. [Website Figma flows](../design/website-figma-ui-ux-prompt.md) · [Google Play listing links](https://developer.android.com/distribute/marketing-tools/linking-to-google-play#linking-to-a-store-listing)

## 4. Website Admin

> Built in **Phase 2** on mock data and connected in **Phase 3** (§6). Signing and artifact upload stay on the developer PC (`license_admin release`); the browser only selects a verified artifact and publishes. Version 1 has one account (the owner) with the `websitePublisher` claim; editor roles come later.

Firebase Auth authenticates the editor. Firestore Rules enforce an explicit website role assigned by a trusted admin tool. Direct navigation to `/admin/` can load the login screen. Access to draft data and writes requires a valid role. Give the `websiteEditor` permission to edit drafts and the `websitePublisher` role permission to publish or withdraw. Existing showroom, reviewer, licensing and Cloud authorities retain their own permissions. Keep GitHub credentials and signing keys in the release workflow or managed signing service. [Firebase custom claims](https://firebase.google.com/docs/auth/admin/custom-claims)

| Admin area | Scope |
| --- | --- |
| Sign-in, recovery and dashboard | Auth, expired or denied access, latest Windows and Android status, draft releases and activity |
| Windows Releases | Draft, verified artifact selection, release notes preview, publish, previous versions and withdraw. Show upload and validation status from the workflow |
| Android | Manage official Play URL and Coming soon / Available / Unavailable states with a preview |
| Website Content | Draft and publish Home, Features, Editions copy, Guides, FAQs and Contact with structured sections and a desktop/phone preview. Policies changes require publisher review |
| Media | Attach approved screenshots and alt text. Start with image assets uploaded through the website release workflow. Add direct upload and replacement when asset storage and permissions are ready |
| Plans Preview | Read-only view of current public Firebase plans, trial and discount. A price edit goes through the existing Showroom Pulse Admin workflow |
| Activity and Access | Track actor, timestamp, target, previous and new state, and withdrawal reason. Expose role and sign-out. Team invite UI and support inbox can follow the core release panel |

### Release publication

1. Build the exact Windows x64 release. Use one version input for Flutter build metadata, the runner, and Inno Setup. The visual version is for display and the numeric build increases with each release.
2. Code-sign and timestamp the setup if a certificate exists (§12.2). `license_admin release` uploads the versioned setup to the distribution repository, reads the public file back, checks version, architecture, size and SHA-256 (and Authenticode when signed), signs the Ed25519 manifest and writes the artifact record. Verify a fresh install and the in-place upgrade before promotion.
3. In Admin, select **New release**, attach the verified artifact, add short and full notes and preview Website Download, Release Notes and the Windows **Update available** state.
4. **Publish release** atomically writes the published projection, channel pointer and audit record. Require the expected pointer revision to stop simultaneous publishers from overwriting each other. Acknowledgement failure reloads the live pointer before retry. A failed draft or publish leaves the current release available.
5. Confirm the live website and a supported older app see the same release. To withdraw, enter a reason and atomically remove the offer or select a previously verified public fallback. The installed newer build remains installed. A fix for affected installations ships as a newer build.

### Proposed Firestore contract

| Document | Access and fields |
| --- | --- |
| `windows_release_drafts/{releaseId}` | Editor/publisher only. Title, status, draft notes, artifact reference, revision and timestamps |
| `windows_release_artifacts/{releaseId}` | Publisher can read. Trusted verification workflow writes immutable approved artifact fields. Include application ID, version/build, x64, minimum supported Windows version, minimum installed build for in-app upgrade if needed, URL, size, SHA-256, expected signer identity, signed metadata, verification time and build reference |
| `windows_releases/{releaseId}` | Public published projection with release date, short notes, full notes and distribution status. Keep drafts private. Publish fields are copied from the approved artifact |
| `windows_release_channels/stable-x64` | One public pointer with active release ID, revision, published timestamp and optional withdrawal reason. Website and Windows resolve the same pointer. Use atomic writes with the corresponding projection and audit event |
| `site_public/android`, `site_public/{page}` | Public approved Android availability and page fields. Private drafts in a separate collection |
| `site_publish_audit/{eventId}` | Append-only for publishers. Require server timestamps, correct actor and corresponding public change. Keep admin activity off public pages |
| `windows_release_artifacts/{releaseId}.manifest` + `.signature` | The Ed25519-signed manifest (app ID, version, build, x64, URL, size, SHA-256, `minSupportedBuild`); the app checks the signature with the built-in update key before it trusts any other field (§11 row 1) |
| `billing/config` (existing, public read) | Adds `lifetimePricePkr`, `extensions` (`monthly`, `sixMonths`, `yearly`), `whatsapp`, `autoApproveTrials`, `history` (§9) |
| `contact_requests/{id}` | Create only (anyone; one open per WhatsApp number via `contact_request_locks/{phone}`), fields and lengths checked, no read; admin reads and closes (§9) |
| `license_requests/{requestId}` + `license_request_locks/{pcId}` | Created together by an anonymous or owner login; the creator reads its own status; one pending per PC; private admin data in `…/private/admin`; admin approves or rejects and removes the lock (§12.3, §12.5) |

Use restrictive rule matches for these collections. Release publication must bind to an artifact approved by the trusted verifier. Validate the normalized URL against the chosen distribution repository, its expected asset name and allowable HTTPS redirect hosts. Use signed release metadata that Windows verifies with a trusted update key independent from license signing. When the setup is code-signed, also check Authenticode and the approved publisher independently of the displayed metadata (§12.2). Keep the installation link unavailable for invalid, withdrawn or incompatible artifacts. [Firestore rule validation](https://firebase.google.com/docs/firestore/security/rules-conditions) · [Microsoft Authenticode verification](https://learn.microsoft.com/windows/win32/seccrypto/using-signtool-to-verify-a-file-signature)

## 5. Windows app update flow

1. **Discover.** After the normal app startup, check in the background when the release endpoint is reachable. Propose a check at startup, then at most every six hours while the app is active. Retry with backoff after failures and trigger a debounced check when connectivity returns or the app resumes. **Settings → Updates → Check for updates** is always available on demand. An offline, timed-out or malformed response leaves daily work available and is shown separately from **Up to date**.
2. **Offer.** Compare the installed build with the published compatible release. Show the **Dashboard update pill** (§12.8) and the full card in Settings with old → new version, size, notes and **Download & install**. Offer **Not now**. Show the manual download page if an upgrade prerequisite blocks the in-app update. Lifetime/offline and Cloud editions use the same public Windows release feed without signing into Cloud.
3. **Download.** After the click show progress or an indeterminate state, with Cancel until setup starts. Stream to a temporary per-user update directory, enforce safe filenames and size limits, and verify complete bytes, SHA-256, trusted metadata and the expected Authenticode signer when the setup is code-signed (§12.2). Clean up partial or invalid files and offer retry. A first release can restart failed transfers from zero.
4. **Prepare.** Prompt the user to save open work. Wait for active sale, restore, backup or other writes to finish. Create and verify a pre-update backup through the existing backup/checkpoint flow. Choose backup coverage based on migration risk and retain it separately from ordinary cleanup. If backup or graceful database close fails, keep setup from starting and show a clear recovery path. The current `AppShutdown` closes Isar as a best effort, so the update path needs an observable close success.
5. **Install.** Follow the single handoff design in §12.1: the app writes `update_job.json`, starts the PowerShell wrapper and closes; the wrapper waits for the process to exit, re-checks the file hash, runs the setup (UAC if per-machine), writes `update_result.json` (exit code, cancelled, time) and relaunches the app as the normal user in every case. Preserve per-user vs per-machine installs, shortcuts and local data; no forced reboot.
6. **Confirm.** Handle setup exit status, UAC cancellation, failure and a restart-required result distinctly. After launch, verify the installed version/build and successful startup before showing **Updated to …**. A canceled install shows the actual installed version and gives a retry path. Retain a local diagnostic log and the manual download link.

**One-time bootstrap.** PCs that have a build without the updater install the first updater-enabled setup from the website. Future versions appear automatically when those PCs get internet. Test the bootstrap from the oldest Windows build that is still supported.

**Data and recovery.** Upgrade in place and validate normal Isar migrations before publishing. Keep the files in `Documents/ShowroomPulse` or the legacy data location, app settings, Windows license and Cloud state. Avoid uninstalling as part of an update. A forced app kill can interrupt showroom writes, so the updater needs a guarded shutdown path. Standard recovery is retrying the verified setup or installing a newer fix. If a schema change prevents opening the old app, an explicit support-led recovery uses a compatible backup and coordinates with the existing Cloud publish hold. [Backup service](../../lib/app/core/services/backup_service.dart) · [Shutdown helper](../../lib/app/core/utils/app_shutdown.dart) · [Inno Setup command-line options](https://jrsoftware.org/inno-setup/documentation/topic_setupcmdline.htm) · [Inno Setup exit codes](https://jrsoftware.org/inno-setup/documentation/topic_setupexitcodes.htm)

## 6. Implementation phases

Order set by the owner (9 December 2026): **website UI first, then the admin UI, then connect both**, then the license requests and the Windows updater. Phases 1 and 2 use fixture data only and change nothing live; Phase 3 is the first one that writes to Firebase.

```mermaid
flowchart LR
    P0["0 · Foundation"] --> P1["1 · Website UI"] --> P2["2 · Admin UI"] --> P3["3 · Connect"]
    P3 --> P4["4 · Trial & license requests"] --> P5["5 · Windows updater"] --> P6["6 · Pilot & launch"]
```

### Design system rules for every phase

Source: [`Web UI/showroom_pulse_website_design_system.md`](../../Web%20UI/showroom_pulse_website_design_system.md). The public site and the admin take their values from **one tokens file**, never hard-coded.

| Area | Rule |
| --- | --- |
| Colors | Only the 16 tokens: white `#FFFFFF`, navy `#0F172A`, cyan `#06B6D4`, cyan-ink `#0E7490`, cyan-soft `#E6F8FB`, card `#F1F1F2`, selected `#ECECEE`, text-secondary `#494F5D`, border-subtle `#E2E3E5`, border-control `#6F747F`, focus `#0F172A`. No gradients, no colored banners: errors, success and warnings use a navy icon and plain text |
| Type | Roboto (self-hosted woff2, 400/500/600/700). Hero 48/56 (phone 32/40), page title 36/44 (phone 28/36), section 24/32, subsection 18/26, body 16/24, meta 14/20. `tabular-nums` for versions, sizes, prices, progress. Material Symbols Outlined icons 20–24 px, always with a label |
| Layout | Desktop ≥ 1024 px: container 1200 px, gutter 24 px, checked at 1280 and 1440. Tablet 768–1023 px: one or two columns. Phone < 768 px: gutter 16 px, stacked cards, checked at 360 and 390. Reading width 680–760 px. Touch targets ≥ 44 × 44 px. Spacing scale 8/12/16/24/32/48/64/80 |
| Shape and depth | Radius 8 (buttons, fields), 12 (cards, previews), 16 (dialogs, sheets). Flat: card tint or 1 px border, no heavy shadows. Focus ring 2 px navy with 2 px offset on every control |
| Buttons | Primary: white fill, 1.5 px navy outline, navy label (selected/primary CTA may use cyan-soft fill). One primary action per view |
| Motion | reveal 160 ms, update 140 ms, sheet 220 ms, press 100 ms, confirm 180 ms; `prefers-reduced-motion` → ≤ 100 ms fades, no movement |
| Voice | Sentence case; words **Stock, Sales, Installments, Reports, Available cash, Lifetime, Cloud**. Android text follows the Android status (WA10): "coming soon" until the Play listing is public, then **Get it on Google Play** |
| Missing in `Web UI/` | The `components/` sticker sheets (alert, button, card, typography) the design system points to. Phase 0 builds them as the component gallery |

### Phase 0 · Foundation

- Move `website/public/` → `website/site/`, add `website/package.json`, `scripts/build.mjs` and point Hosting at `website/dist` (URLs unchanged, §2).
- `website/shared/tokens.css` (CSS variables) and `website/shared/tailwind-preset.js` made from the same tokens, so the public site (plain CSS) and the admin (Tailwind, like the `Web UI` admin HTML) can never drift.
- Self-hosted Roboto and Material Symbols subset; favicon, share image, `robots.txt` (disallow `/review/`, `/admin/`), `sitemap.xml`.
- Component gallery `website/shared/gallery/` (served at `/_gallery/`, not linked, `noindex`): header with phone menu, footer, breadcrumb, buttons, chips, segmented control, card, release card, plan card, alert, form field, stepper, progress bar, skeleton, sheet, empty and error states.
- **Done when:** the gallery matches the design system at 360, 768 and 1280 px, keyboard focus is visible on every control, and the existing live pages are untouched.

### Phase 1 · Website UI (fixtures, responsive)

Static HTML/CSS/JS pages with the §8 content fixes, filled from one `fixtures.js` (plans Basic/Pro/Max, Lifetime Rs 15,000, extensions, release 1.0.6, Android status). Shown on a Firebase Hosting **preview channel**, not the live site.

| Step | Pages | Notes |
| --- | --- | --- |
| 1.1 | Shared shell: header, phone menu, footer, breadcrumb | Nav: Features · Plans · Releases · Help; **Download for Windows** always visible |
| 1.2 | WEB01 Home, WEB02 Features, WEB03 Plans & Editions | Home hero tabs (Overview, Stock, Installments) with real app screenshots; Plans period switch, Lifetime card with live price, 15-day trial card |
| 1.3 | WEB04 Download, WEB05 Releases, WEB06 Release detail | Phone: **Copy download link**; release detail at `/releases/detail/?version=` |
| 1.4 | WEB07 Install & update guide, WEB08 Help center, WEB09 Help article | Correct first-launch steps (§8): request trial in the app, no license key |
| 1.5 | WEB10 Contact flow (slides) | §9 slides, progress, Back, WhatsApp 0323-2224008 at every step, all variants (sending, offline, sent, invalid number, already requested) |
| 1.6 | WEB11 Privacy, WEB12 Terms, WEB15 Account deletion | Restyle only: the live Privacy and Account deletion text stays word for word (Google Play links to them) |
| 1.7 | WEB13 404, WEB14 Service error, loading skeletons | Every live block has loading, empty and error states |

- Frames missing in `Web UI/` (WEB12, WEB13, WEB15, the contact slides, phone and tablet versions, §8) are built straight from the design system and the gallery components, then shown to the owner on the preview link.
- **Done when:** every page passes at 360, 390, 768, 1024, 1280 and 1440 px with no sideways scroll; Lighthouse ≥ 90 for performance and accessibility on phone; keyboard-only use works; links checked; the owner approves the preview link.

### Phase 2 · Admin UI (fixtures, responsive)

React + TypeScript + Vite + Tailwind (tokens preset) at `/admin/`, running on a **mock data layer** with the same TypeScript types Phase 3 uses. Desktop: sidebar layout as WA03; phone: the WA `*_mobile.html` layouts (top bar + menu sheet).

| Step | Screens |
| --- | --- |
| 2.1 | Shell: sidebar, top bar, phone menu, toasts, sheets; WA01 Sign in, WA02 Password recovery, WA18 Access & recovery states |
| 2.2 | WA03 Dashboard, WA04 Windows releases |
| 2.3 | Release wizard: WA05 Details → WA06 Installer (first version: **Select verified artifact**, §8) → WA07 Release notes → WA08 Review & publish; WA09 Release details & withdraw |
| 2.4 | WA10 Android / Google Play, WA14 Plans preview (read only, incl. Lifetime and extensions) |
| 2.5 | WA11 Website content, WA12 Page editor with desktop/phone preview, WA13 Media library |
| 2.6 | WA15 Activity log, WA16 Account & access, WA17 Support inbox (the WEB10 contact requests: read, reply on WhatsApp, close) |

- Desktop PNGs missing for WA01, WA17 and WA18 are built from their `*_mobile.html` versions and the WA03 shell.
- **Done when:** every screen and its states (loading, empty, error, saving, conflict) work on mocks at 360, 768 and 1280 px; Vitest covers the wizard steps and form checks; the admin bundle is `noindex` and below 300 KB gzip.

### Phase 3 · Connect website + admin + Firebase

| Step | Work |
| --- | --- |
| 3.1 | Firestore contract of §4 and §9 (`windows_release_*`, `site_public/*`, `site_drafts/*`, `site_publish_audit`, `contact_requests`, `billing/config` new fields) and **rules first, with emulator tests** in `firebase/rules_test` |
| 3.2 | **Done:** `UpdateManifest` (showroom_license), `update-keygen`, `release` (dry run by default, `--publish` uploads + reads back + writes the verified artifact). Release artifacts: public repo for setups, `license_admin release` (version from `pubspec.yaml`, ISCC, SHA-256, Ed25519 manifest with `update_signing.key`, upload to GitHub Releases, write `windows_release_artifacts`) — signing keys never leave the developer PC (§11) |
| 3.3 | Public site reads live data over Firestore REST (plans, `billing/config`, release channel, release, Android status), **no fixture fallback in production**: a failed read shows "Current plans unavailable" / the service error, and Download only offers a release that is already verified and published (§12.6); fixtures exist only in preview builds; contact flow writes `contact_requests` (App Check + honeypot) |
| 3.4 | Admin: Firebase Auth sign-in, `websitePublisher` claim set by `AuthAdmin`, Firestore SDK; drafts, publish and withdraw as transactions with the expected revision; page content, Android status, support inbox, activity |
| 3.5 | License Manager Plans tab edits `lifetimePricePkr`, `extensions`, `whatsapp`, `autoApproveTrials` (with history) |
| 3.6 | **Ready, waiting for the owner check** (steps in website/README.md). Deploy: preview channel → owner check → production; publish the new rules; check `/privacy/`, `/account-deletion/`, `/review/` and the Play links still work |

- **Done when:** a price changed in the License Manager shows on the website within a minute; a release published in the admin shows on Download and Releases; a contact sent from a phone appears in WA17; every rules test passes.

### Phase 4 · Trial and license requests

WL01–WL05 in the Windows app (redesigned blocked screen and Settings → License with website links, no Firebase writes from the app, generic PC ID fix; §12.7), LM01–LM03 in the License Manager (requests, history, payments ledger, move license, follow-up list, Windows notification), offline license payments in `billing_log`. **Done when:** a new customer goes from the app's blocked screen through the website to a running 15-day trial without typing the PC ID, and an extension or Lifetime payment shows in LM03.

**Status (2026-12-10):**
- **Done:** WL01–WL05 (blocked screen with website/WhatsApp links and a check every minute; trial days left, no trial grace, Extend / Buy Lifetime links), LM01 (Requests tab: approve/reject website requests), LM02 (Move license: same plan and end date on the new PC, the old PC gets a suspended copy, moves in the last 12 months counted; the detail shows license type, Cloud plan of the same PC and the showroom's payments), LM03 (Payments tab: `PaymentLedger` reads `billing_log` `license_paid`, `paid`, `paid plan started`; totals per Pakistan month, licenses and Cloud apart; Renew records method and TID).
- **Done too:** WL04 prices (Settings → License reads `billing/config`: extension prices, Lifetime, WhatsApp; offline it says prices show online), the follow-up list (Requests → Follow up: free trials ending within 3 days, WhatsApp follow-up with the Lifetime link and PC ID), and a Windows notification in the License Manager when a new website request arrives (checked every 2 minutes while it is open).
- **Left for the owner:** the end-to-end check (blocked screen → website → Approve → app opens; an extension or Lifetime payment in Payments).

### Phase 5 · Windows updater

WU01–WU08 on the real Settings shell (new **Updates** category), the **Dashboard update pill** (§12.8), update service (check, download, SHA-256 + manifest signature, checkpoint before update), installer changes (`AppMutex`, silent relaunch as the normal user, `update.log`), one version source. **Done when:** an older updater-enabled build installs a newer one published from the admin, and the app reopens on the new version with the same data.

**Status (2026-12-10):** built and tested in code: `UpdateService` (check, download, SHA-256 + signature, pre-update checkpoint, guarded close), the PowerShell wrapper of §12.1 (tested for real with a fake setup: exit 0, exit 5, changed file, a path with a space and an apostrophe), the Dashboard pill and Settings → Updates, `AppMutex`, one version source (`lib/app/core/app_version.dart`, checked by a test and by `license_admin release`). Owner decisions: Lifetime gets all updates free; the launch version is the oldest supported build. **Left:** the real end-to-end run (install the launch build, publish a newer one, update from the pill) and the clean Windows 11 / SmartScreen test for §12.2.

### Phase 6 · Pilot and launch

Two or three real showrooms on the pilot build; fresh install and upgrade on Windows 10 and 11 (Windows Sandbox); withdraw drill; then the public launch and the Play listing switch to **Available** in WA10.

### First tickets

- [ ] **P0** tokens.css + Tailwind preset + component gallery.
- [ ] **P1** shell + Home + Plans + Download on the preview channel.
- [ ] **P1** contact flow slides with all variants.
- [ ] **P2** admin shell + Dashboard + release wizard on mocks.
- [ ] **P3** rules and emulator tests for the new collections, then the REST reads on the site.
- [ ] **P3** `license_admin release` and the first verified artifact (1.0.6) on the public releases repo.

## 7. Verification

| Area | Cases to cover |
| --- | --- |
| Website | Direct URLs, download without login, current and archived releases, no release, Firebase timeout, download host unavailable, old file withdrawn, Play status variants, active/inactive and missing-period plans, keyboard/mobile usage, working policy and reviewer routes |
| Admin and rules | Anonymous, ordinary owner, reviewer and editor denied for privileged actions. Publisher can promote a verified artifact only. Changed metadata rejected. Duplicate version, bad URL, wrong hash, missing signature, canceled upload, draft resume, competing publish, lost acknowledgement, atomic withdrawal and audit trail |
| Windows discovery | Offline startup, internet returning, timeout and retry, same/older/newer build, version ordering such as 1.0.9 vs 1.0.10, unsupported OS or architecture, unsupported upgrade baseline, Lifetime and Cloud entitlements, app remains usable while checking |
| Windows download | Slow or interrupted network, cancellation and reattempt, partial downloads, disk full, incorrect byte size or SHA-256, rejected redirects, invalid signature, unexpected publisher, revoked release before handoff, concurrent clicks and multiple startup checks |
| Windows setup | Windows 10/11 x64. Existing machine-wide and per-user installs. Graceful tray exit, database busy, backup failure, setup verification after download, UAC denied then retried, nonzero setup exit, restart required, helper interruption, safe relaunch and accurate version confirmation |
| Business data and recovery | Before/after inventory, customers, sales, installments, settings, license and Cloud sync compare. Upgrade legacy data directory and schema. Existing offline license after successful update. Verify backup recovery and Cloud hold. Withdraw a version and publish a higher fixed version |
| End-to-end | Publish **N+1** from Admin. Check **N+1** appears on the website and in older eligible Windows **N**. On **N**, click **Download & install**, approve UAC if shown, and verify the app reopens on **N+1** with existing data. Stop the offer in Admin and verify a fresh check drops it |

## 8. Design review of `Web UI/` (9 December 2026)

### Screen inventory

| Family | Delivered | Missing |
| --- | --- | --- |
| Website desktop | WEB01–WEB11, WEB14 | **WEB12 Terms**, **WEB13 Page not found**, **WEB15 Account deletion** |
| Website phone | WEB01, WEB03, WEB04 | WEB02, WEB05–WEB15 phone; no tablet frame at all |
| Windows update | WU01, WU04, WU06, WU07, WU08 | **WU02 Checking**, **WU03 Up to date**, **WU05 Downloading / Verifying**, plus a new **WU05b Backing up** state (step 4 of §5) and the **Dashboard update pill** with all its states (§12.8) |
| Admin desktop | WA02–WA09, WA10 (file is named `Google Play.png`), WA11–WA16 | **WA01 Sign in**, **WA17 Support inbox**, **WA18 Access & recovery** (only phone HTML exists) |
| Admin phone | WA01–WA18 as HTML | none |
| New flows (§9) | none | **WEB10 Contact flow** (replaces the form), **WL01–WL05** Windows license screens, **LM01–LM03** License Manager requests and payments |

Rename `Google Play.png` to `WA10 · Android Google Play.png` so every frame follows the ID scheme.

### Content to fix before implementation

| Screen | Problem | Fix |
| --- | --- | --- |
| All website pages | The nav says **Editions** on some pages and **Plans** on others | Use **Plans** everywhere; the page title stays **Plans & Editions** |
| All pages with arrows | `Settings → Updates` renders as a missing glyph (WEB07, WEB09, WU04) | Use a font with the arrow, or an icon |
| WEB01 Home | The Cloud card says "Mobile and multi-branch sync are planned for future release"; the Android app is built but not public on Play yet | Tie the text to the Android status (WA10): "Android owner app coming soon" until the listing is public, then **Get it on Google Play**; multi-branch stays "coming". Add **Start free trial** next to **Download for Windows** |
| WEB02 Features | No Cloud and Android section; says "guarantor" where the app says **witness** | Add **Cloud & Android** (live sync, pair a phone by QR, masked CNIC and phone). Use the app's words |
| WEB03 Plans | **Lifetime pricing** links to nothing and no Lifetime price exists in Firebase | Show the live `billing/config.lifetimePricePkr` (Rs 15,000 at launch, §9) with **Get Lifetime** → contact flow. Show the 15-day free trial as its own card |
| WEB04 Download | Size 68.4 MB is a sample; the real 1.0.6 setup is about 43 MB | Always take size and SHA-256 from the verified artifact |
| WEB07 Install guide | Step 3 says "Enter your Lifetime license key or sign in to your Cloud account". The app has no license key field: it shows the PC ID | Step 3: open the app → **Request free trial** (WL01) or send the PC ID → the app opens by itself when the license is issued. Cloud is set up later in **Settings → Cloud** |
| WEB10 Contact | A long form (Name, Email, Topic, Version, Message); no WhatsApp; no trial, extension or Lifetime | Replace with the step-by-step **WEB10 Contact flow** in §9 (one question per slide, 2–4 slides, WhatsApp at every step) |
| WEB11 Privacy | A short template ("pending approved legal copy") | Keep the **live** `/privacy/` text: Google Play links to it. Restyle only |
| WU01–WU08 | The frame shows a made-up app (Overview / Stock / Sales / Installments; Settings → Showroom profile, Licensing & Cloud, Backups) | Draw on the real shell: Dashboard, Procurement, Inventory, Sales, Installments, Customers, Investment, Reports, Settings; Settings has Profile, General, Financial, Inventory, Database, License, Cloud and a new **Updates** |
| WU04 / WU06 | Two buttons (**Download update**, then **Install update**) while the plan intro promises one **Download & install** | Keep one **Download & install**; WU06 becomes the confirmation sheet ("The app will close; a backup is made first") shown after the download is verified |
| WA06 Upload | Shows a browser upload with a transfer bar. §2 says Spark Hosting blocks `.exe` and the first version only attaches an artifact the release workflow already uploaded | First version: **Select verified artifact** (list from `windows_release_artifacts`); keep the upload frame for the later phase |
| WA10 Android | The fixture URL is `pk.sh…` | Use `https://play.google.com/store/apps/details?id=com.showroompulse.mobile` |
| WA03 / sidebar | **Support** is in the nav, but WA17 is optional | Hide **Support** until the contact form is live |
| WA16 Access | "Team roles (V1 Owner-only)" is right | Keep; one owner account, custom claim `websitePublisher` |

## 9. Missing flows: free trial, extension, Lifetime and payments

The business flow the owner wants: a customer downloads the app from the website, asks for a free trial on the website or on WhatsApp, gets **15 days**, later asks from the app (or by message) to extend or to buy **Lifetime**, and every payment is recorded in the License Manager.

```mermaid
flowchart LR
    App["WL01 blocked screen: PC ID + Request on website"] -->|"opens /contact/?pc=…"| Web["WEB10 Contact flow"]
    Ext["WL04 Settings → License: Extend / Buy Lifetime"] -->|"opens /contact/?pc=…&topic=…"| Web
    Web --> Req["license_requests"]
    Web -->|"Send on WhatsApp (prefilled with the PC ID)"| WA["WhatsApp 0323-2224008"]
    WA --> LM
    Req --> LM["License Manager: Requests (LM01)"]
    LM --> Lic["licenses/<PC id> signed license"]
    LM --> Pay["Payments ledger (LM03)"]
    Lic --> Open["App opens by itself (WL02 → dashboard)"]
```

| Screen | Where | What it does |
| --- | --- | --- |
| **WEB10 · Contact flow** `/contact/` (also `/trial/`, which opens it on **Free trial**) | Website | Onboarding-style, not a form: see **Contact flow** below |
| **WL01 · First launch** | Windows (the existing `UnauthorizedApp` screen, redesigned; §12.7) | PC ID with **Copy**, WhatsApp number 0323-2224008 with **Open WhatsApp**, **Request on website** (opens `/contact/?pc=<PC ID>&topic=trial` in the browser, PC ID filled in), **Check again**. No form in the app |
| **WL02 · Waiting** | Windows, same screen after the website opened | "Waiting for approval", checks `licenses/<PC id>` every minute and on **Check again**; opens the app by itself as soon as the signed license is there. A rejection is told on WhatsApp (the app sends nothing, so it reads no request status) |
| **WL03 · Trial days left** | Windows, Dashboard banner + Settings → License | "Free trial: N days left", **Extend** and **Buy Lifetime** |
| **WL04 · Extend or buy Lifetime** | Windows, Settings → License | Shows the prices from `billing/config` and the PC ID; **Extend** / **Buy Lifetime** open `/contact/?pc=<PC ID>&topic=extend` or `topic=lifetime` on the website. Payment (JazzCash / EasyPaisa / bank, TID, receipt) is done on the website's Done slide and WhatsApp; the developer records it in LM03 |
| **WL05 · Expired (read only)** | Windows | Data stays readable, writes blocked (existing read-only mode). Same website links as WL04 |
| **LM01 · Requests** | License Manager (new tab) | Trial, extension and Lifetime requests with PC ID, showroom, contact, payment proof. **Approve** creates or renews the signed license (15 days for a trial, the paid period, or Lifetime), **Reject** with a reason, **WhatsApp** opens the chat |
| **LM02 · Showroom history** | License Manager | One showroom: licenses issued, trials used, payments, Cloud plan |
| **LM03 · Payments** | License Manager | One ledger for offline licenses (extension, Lifetime) and Cloud (already in `billing_log`): date, showroom, kind, amount, method, TID, recorded by; totals per month |

### Owner decisions (9 December 2026)

| Decision | Value | Where it lives |
| --- | --- | --- |
| Lifetime price | **Rs 15,000** at launch, changeable any time | `billing/config.lifetimePricePkr`, edited in the License Manager **Plans** tab next to the Cloud prices. Website, app (WL04) and LM01 read it live; a request keeps the price shown when it was sent, and a price edit keeps the old value in `billing/config.history` (like `plans/<id>.history`) |
| WhatsApp | **0323-2224008** (`https://wa.me/923232224008`), changeable | `billing/config.whatsapp`, also edited in the Plans tab. Website, app and License Manager build the link from it; nothing hard-coded |
| Trial approval | **Manual** now; automatic later | `billing/config.autoApproveTrials` (default `false`). When `true`, a valid first request per PC and per WhatsApp number gets 15 days without the developer; this needs a trusted signer (the private key never leaves the developer PC), so it starts as the nightly GitHub job (`license_admin`) or a Cloud Function on Blaze |
| Extension periods | **1 month, 6 months, 1 year**; prices set by the owner and changeable | `billing/config.extensions` = `{ monthly, sixMonths, yearly }` in PKR (0 = not sold), edited in the Plans tab like the Cloud periods; reuse `BillingPeriod` from `packages/showroom_domain`. The start date follows the existing `renewalBase` rule: from the current end date while the license is valid or in grace, from today once it is read-only (§12.4) |

### Contact flow (WEB10)

One question per slide, a progress bar (**1 of 4**), **Back**, big tappable choices, and **Continue on WhatsApp** at every step. Nothing asks more than the step needs.

| Slide | Question | Input |
| --- | --- | --- |
| 1 | **How can we help?** | Choice chips: **Free 15-day trial** · **Buy Lifetime (Rs 15,000)** (live price) · **Extend my license** · **Help with install or update** · **Something else** |
| 2 | **Your name and showroom?** | Two short fields (showroom optional for Help) |
| 3 | **Your WhatsApp number?** | One field, Pakistan format `03XX-XXXXXXX`, checked as you type |
| 4 | Trial / Lifetime / Extend → **Your PC ID** (filled and locked with a ✓ when opened from the app; otherwise "Install the app first: it shows your PC ID" with **Download for Windows**, and the request is saved without it); Help / Something else → **Tell us in one line** | One field or **Skip** (Help only) |
| Done | **Request sent** | What happens next + **Send on WhatsApp** (opens `wa.me/923232224008` with topic, name, showroom and **PC ID** prefilled). Lifetime / Extend also show the price and the payment accounts from `billing/config` with "send the receipt on WhatsApp". From the app: "Go back to Showroom Pulse: it opens by itself once approved" |

**Opened from the app** (§12.7): `?pc=<PC ID>&topic=trial|extend|lifetime` skips slide 1, fills the PC ID (format checked; a bad value is ignored, never trusted for anything but the request) and asks only name + showroom and WhatsApp: **3 slides**.

Variants: sending, offline (keeps the answers and offers WhatsApp), already requested (one open request per WhatsApp number), invalid number, and the phone layout (one slide fills the screen, the keyboard does not hide **Continue**). Focus moves to each new question; Back keeps the answers. The answers go to `contact_requests/{id}` (create only, rules check fields and lengths); a trial request is matched later with the PC's `license_requests` by WhatsApp number (LM01 shows them together).

**Data.** `license_requests/{requestId}` (with the `license_request_locks/{pcId}` reservation, §12.3): create-only for a signed-in (anonymous) user, readable by its creator, fields checked by the rules (kind `trial` / `extend` / `lifetime`, PC ID format, text lengths, no extra fields), one open request per PC; read and decide only by the developer (admin credentials in the License Manager). A trial is given once per PC and once per WhatsApp number (like `trials/pc_…` for Cloud). Offline license payments go to `billing_log` with `kind: license`. Spam: rules, locks, honeypot and App Check in monitor mode only (§12.5); Spark is enough.

**Split of the two admin tools.** The **License Manager** (Windows, private keys on the developer PC) keeps everything about showrooms: licenses, requests, trials, plans, prices and payments. The **Website Admin** (browser) only handles releases and website content; its Plans page stays read only. Signing keys never go to the browser.

## 10. Other gaps in this plan

- **Minimum version.** Add `minSupportedBuild` to the channel: an older build sees **Update required** (still opens read only for data safety), for a security or data-format fix.
- **Admin app updates.** The License Manager has its own setup (`installer/license_manager_setup.iss`); it updates by hand, not through the public catalog.
- **Version shown in the app.** Settings shows the installed version and build from one source (the pubspec version) so WU01 and support use the same number.
- **Download count.** Optional: count clicks on **Download setup** in Firestore (no personal data) to see how many new customers arrive.
- **Social preview and favicon.** One share image and favicon for WhatsApp and Facebook links to the site.
- **Developer alert.** Spark has no server to message the developer. The License Manager polls `license_requests` and `contact_requests` and shows a Windows notification and a count on the Requests tab; the **Open WhatsApp now** button on the Done slide reaches the developer at once.
- **Follow-up list.** LM01 also lists trials ending in 3 days and expired trials, each with a WhatsApp button and a prefilled reminder, so a trial turns into a sale.
- **Lead without a PC.** A website request has no PC ID yet. LM01 links it to the app's request when the same WhatsApp number arrives, and shows "Website request, app not opened yet" until then.
- **Privacy text.** The website now collects name, showroom, city and WhatsApp number. Add this to `/privacy/` (what, why, how long), and remove old contact and license requests after 90 days in the nightly cleanup job.
- **Spam.** App Check in monitor mode (enforcement would also block the Windows, Android and reviewer clients, §12.5), a hidden honeypot field, one open request per WhatsApp number and per PC in the rules, and length limits on every field.
- **Rules tests.** `firebase/rules_test` cases for `contact_requests` and `license_requests`: anyone can create a valid one, nobody can read, update or delete except the admin, extra fields and long text refused.
- **Language.** Most owners read Roman Urdu. Optional: a Roman Urdu version of the contact flow and the WL screens.

## 11. Technology review

What the plan assumed, what is true in this repo and on Firebase Spark, and the change.

| # | Topic | Problem | Change |
| --- | --- | --- | --- |
| 1 | **Code signing** | The updater refuses any setup without a trusted Authenticode signature. A code-signing certificate costs about USD 200–400 a year (OV/EV) and Microsoft's Trusted Signing is not open to individuals in Pakistan, so phase 3 would never ship | Phase 1 trust = an **Ed25519-signed release manifest** (version, build, URL, size, SHA-256) checked with an update public key built into the app, plus the SHA-256 of the downloaded bytes. A separate `update_signing.key` in `%USERPROFILE%\.showroom_pulse` (never the license key). Authenticode becomes a later extra that also quiets SmartScreen. Ed25519 proves the file is ours; it does **not** satisfy Windows publisher trust (SmartScreen, Smart App Control) — see §12.2 |
| 2 | **Who verifies and publishes** | A separate "trusted verification workflow" service and editor/publisher roles are a lot of moving parts for one developer | A `license_admin release` command on the developer PC: reads the version from `pubspec.yaml`, builds, runs ISCC, hashes, signs the manifest, uploads the setup to GitHub Releases and writes `windows_release_artifacts` with the service account. The browser admin (Phases 2–3) only selects that verified artifact and publishes or withdraws it; one owner account, editor roles later |
| 3 | **Binary host** | Firebase Hosting refuses `.exe` and new Cloud Storage buckets need Blaze; the source repo is private | A **public** repo only for setups (for example `showroom-pulse-releases`) with GitHub Releases. Downloads redirect to `objects.githubusercontent.com` / `release-assets.githubusercontent.com`; allow exactly these hosts. Size limit 2 GB per file is far above 45 MB |
| 4 | **One version number** | `pubspec.yaml` (1.0.6+6), `installer/setup.iss` (`AppVersion`) and `backup_service.dart` (`'appVersion': '1.0.6'`) are edited by hand; the app cannot tell its build to the updater | `pubspec.yaml` is the only source. The release command passes `/DAppVersion=` to ISCC and the app reads its version with `package_info_plus` (or a generated `app_version.dart`). Backups use the same value |
| 5 | **Install handoff** | The plan asked for a native helper; the installer has no `AppMutex` and `[Run]` uses `skipifsilent` | Settled in **§12.1**: a detached PowerShell wrapper waits for the app, runs the setup, records the exit code or UAC cancel, and relaunches the app as the normal user; `AppMutex=ShowroomPulseInstance.win.mutex` |
| 6 | **Backup before update** | A full `.showroompulse` backup with media can be hundreds of MB and slow | Use a **checkpoint** (database only, `CheckpointService`) marked `before_update_<version>` and kept out of the weekly cleanup; media files are not touched by an update |
| 7 | **Public site data** | The Firestore Web SDK adds about 100 KB to every public page | Public pages read the few public docs with the Firestore **REST** API (`plans`, `billing/config`, `windows_release_channels/stable-x64`, the release, `site_public/android`) like the License Manager does; the SDK only in the admin (Phase 3) |
| 8 | **Spark quota** | 50,000 reads/day free | About 6 reads per website visit and 2 per app check every 6 hours: 1,000 PCs ≈ 8,000 reads/day plus visits. Cache the release pointer in the page for 10 minutes and in the app until the next check |
| 9 | **Requests from Windows** | App Check has no Windows provider, so a request written by the app cannot prove it comes from the app | Settled by §12.7: the app writes nothing. It opens the website with the PC ID in the link; the website (anonymous login) writes `license_requests`. A forged PC ID only gives a license to that PC, and every trial is approved by hand |
| 10 | **Same PC ID on two PCs** | The PC ID is the motherboard UUID. Cheap boards report generic values (`03000200-0400-0500-0006-000700080009`, all `F`, all `0`), so two shops could share a license or trial | Keep a deny list of known generic UUIDs; for those, build the ID from UUID + BIOS serial + system drive serial (same format). Old licenses keep working. Test with the listed values |
| 11 | **License move to a new PC** | Help mentions "license transfer" but no flow exists | LM02 **Move license**: revoke the old PC's license, issue the same plan and end date for the new PC ID, log it. Terms say how often this is free |
| 12 | **Expired license and updates** | Read-only mode blocks writes; an update is not a business write | Updates are allowed on an expired or read-only license so a fix can always arrive |
| 13 | **PC and phone versions** | A newer PC can publish records an older phone app cannot read. The current rules do not accept a `minPhoneBuild` field on `workspaces/<ws>` and the phone has no check | **Separate follow-up**, not in this launch, as long as the Windows sync format stays compatible. When needed: a rules change on the workspace update, the PC writing `minPhoneBuild`, and an Android-side check that asks for a Play update |
| 14 | **Admin sign-in (Phase 3)** | Firebase Auth MFA needs Identity Platform (Blaze) | Spark: one developer account, long password, `websitePublisher` claim set by `AuthAdmin`, email enumeration protection on. MFA when the project moves to Blaze |
| 15 | **Search and sharing** | No `robots.txt` or sitemap; `/review/` and `/admin/` must stay out of search | `robots.txt` (disallow `/review/`, `/admin/`), `sitemap.xml` for public pages, page titles and descriptions with the words owners search ("motorcycle showroom software", "installment software Pakistan"), share image for WhatsApp |
| 16 | **Tests and CI** | Only rules and Dart tests exist | Website: a link checker and Playwright smoke tests (Home → Download, Plans with the emulator, contact flow). Updater: Dart tests with a local HTTP server (good file, wrong hash, bad signature, redirect to a wrong host, cut download). Installer: a silent upgrade from the oldest supported setup in Windows Sandbox before each release. GitHub Actions `windows-latest` can build Flutter and run ISCC (Inno Setup from Chocolatey) once signing keys stay off CI (the manifest is signed on the developer PC) |

The Technology decision table in §2 stays, with these changes: public pages use REST, not the SDK (7); release verification and signing run on the developer PC, publishing in the browser admin (2); the Windows install handoff is the installer itself, not a native helper (5); trust is the Ed25519 manifest first, Authenticode later (1).

## 12. Review decisions (gaps closed, 9 December 2026)

An external review of this plan found six gaps; each was checked against the code and is settled here. **These rules win over any earlier sentence in this plan.** Phases 0–2 (UI only) can start now; 12.3, 12.5 and 12.6 must be done before Phase 3 goes live; 12.1 and 12.2 before Phase 5.

### 12.1 One install handoff design (before Phase 5)

No native helper and no "setup runs, nobody watches". One design:

1. The app downloads and verifies the setup (SHA-256 + Ed25519 manifest), makes the `before_update_<version>` checkpoint, writes `%LOCALAPPDATA%\ShowroomPulse\update_job.json` (target version, setup path, SHA-256, app exe path, app PID).
2. It starts a **PowerShell wrapper** detached through `cmd /c powershell …` with no double quotes (the same path `AppRestarter` uses; PowerShell started detached by itself does nothing), then closes Isar and exits through `AppShutdown`.
3. The wrapper (not elevated): `Wait-Process -Id <pid>` (timeout 60 s) → re-checks the file's SHA-256 → `Start-Process <setup> -ArgumentList '/SILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS /LOG=<path>' -Wait -PassThru`. Setup asks for admin itself (`PrivilegesRequired=admin`), so Windows shows UAC.
4. It writes `update_result.json`: `exitCode` from the process, or `cancelled: true` when `Start-Process` fails with Win32 error **1223** (UAC declined), or `error` text; plus the time.
5. It **always** relaunches the app as the normal user (the wrapper is not elevated, so the app is never started as administrator): after success the new version, after a cancel or failure the old one.
6. On start the app reads `update_result.json` once: success + installed version = target → WU07 **Updated to …**; cancelled → WU08 "Install was cancelled, Try again"; non-zero exit → WU08 with the code and the Inno log path. Then the job files are removed.

Installer changes: `AppMutex=ShowroomPulseInstance.win.mutex` (the `windows_single_instance` plugin appends `.win.mutex`), keep `CloseApplications=force`, and leave the `[Run]` launch as `postinstall skipifsilent` (the wrapper relaunches, so the app never starts twice). Tests: wrapper with a fake setup that exits 0, exits 5, and a cancelled elevation; app reads each result.

### 12.2 Code signing and Windows trust (before Phase 5)

- **Ed25519 manifest + SHA-256** proves to the app that the setup is the approved file. It does **not** give Windows publisher trust: unsigned setups get the SmartScreen warning, and **Smart App Control** (Windows 11, on for some clean installs) can block unsigned apps outright.
- Decision: **unsigned builds are for the pilot only.** Before the public launch, test the setup and the installed app on a **clean Windows 11 with Smart App Control on** and on Windows 10 with SmartScreen default. If either is blocked, buy a code-signing certificate (or a signing service the owner is eligible for) before launch. With a certificate, Authenticode + expected publisher is checked **in addition to** the Ed25519 manifest.
- Owner decision needed: budget for a certificate if the clean-PC test fails.

### 12.3 Trial request status and duplicates (before Phase 3 goes live)

- `license_requests/{requestId}`: fields `pcId`, `uid` (the anonymous login), `kind`, contact, `status` (`pending` / `approved` / `rejected` / `cancelled`), `reason`, timestamps. The **creator can read its own request** (`resource.data.uid == request.auth.uid`), so the website's Done slide can show pending, approved or the rejection reason; only the admin can change `status`.
- **One pending request per PC:** a fixed reservation doc `license_request_locks/{pcId}` (`requestId`, `uid`) is created in the **same batch** as the request; the rules require `!exists(lock)` and `getAfter(lock).data.requestId == requestId`. The admin's approve or reject deletes the lock in the same commit as the status change. Same idea per WhatsApp number for website trials (`contact_request_locks/{phone}`).
- A license is only issued for a **PC ID that came in the app's link** (`?pc=`, shown in LM01 as "from the app") or that the developer confirmed on WhatsApp; a PC ID typed by hand is marked "typed" in the approve dialog.
- Rules tests: create own request, read own, cannot read others, second pending for the same PC refused, admin approve removes the lock.

### 12.4 Extension dates, trial grace and payment safety (before Phase 4)

- **Start date** of a paid extension = the existing `renewalBase` (`tools/license_admin/lib/showroom_repository.dart`): from the current end date while valid or in grace (late payers get no free days), **from today** once the license is read-only. The plan follows the code.
- **Grace:** today every license gets 15 writable days after expiry (`LicensePolicy.graceDays`). Owner decision needed: does a **free trial** also get the 15-day writable grace? Recommended: **no** — a trial license carries `trial: true` and goes read-only on its last day (needs a field in `packages/showroom_license` and tests; paid licenses keep the grace).
- **One payment, one credit:** approving a payment writes, in one version-checked commit, the license change, the `billing_log` line and a guard doc `payment_tids/{method}_{tid}` with `mustNotExist`; each approve dialog has its own `paymentId` (as Cloud Mark paid already does). Tests: same TID twice, double click on Approve, retry after a lost reply — exactly one license change and one ledger line each time.

### 12.5 Privacy, private data and spam (before Phase 3 goes live)

- The `/privacy/` update (contact flow collects name, showroom, city, WhatsApp number, optional PC ID; why; kept 90 days) is **published before** the contact flow goes live.
- Receipts, TIDs and admin notes never sit in a doc the requester can read: they go to `license_requests/{id}/private/admin` (admin only). The requester's doc holds only what the website's Done slide shows.
- **App Check:** Firestore enforcement applies to the whole database, and the Windows app (no App Check provider), the Android app and the reviewer page would be refused. So App Check runs in **monitor mode only** until every client sends tokens; spam is handled by the rules (locks above, field and length checks), the honeypot field and a per-number limit. Turning enforcement on is a separate, tested step.

### 12.6 No sample data in production (before Phase 3 goes live)

- `fixtures.js` / `fixtures.ts` are bundled only in **preview** builds (`npm run build -- --preview`); the production build fails if a fixture import is found.
- Live read failed → "Current plans unavailable" / WEB14 with **Try again**; never sample prices.
- Download offers only a release that is **verified and published** in `windows_release_channels/stable-x64`; if none can be read, show the error and the Help link, never a sample file.

### 12.7 License requests go through the website (owner, 9 December 2026)

The app never fills a form and never writes to Firebase for a license. It shows what the customer needs and opens the website.

- **Blocked screen (WL01, today's `UnauthorizedApp` in `core/license/unauthorized_screen.dart`):** logo, "This PC needs a license", the **PC ID** with **Copy**, **Request on website** (primary; opens `https://showroompulse.web.app/contact/?pc=<PC ID>&topic=trial` in the default browser), **Open WhatsApp** (`wa.me/923232224008`, message prefilled with the PC ID), **Check again**. The number and the site address come from `billing/config` when online, with the build's values as fallback.
- **Settings → License (WL03–WL05):** the same PC ID card; **Extend** and **Buy Lifetime** open the website with `topic=extend` / `topic=lifetime`.
- **Website:** the link fills the PC ID, skips the "How can we help?" slide, asks name + showroom and WhatsApp, saves `license_requests` and ends with **Send on WhatsApp** (prefilled with everything, PC ID included).
- **Approval:** the developer approves in LM01; the app finds `licenses/<PC id>` on its next check (every minute while blocked, and on **Check again**) and opens by itself.
- Tests: the link is built with the PC ID URL-encoded; a bad `pc` value on the website is ignored; the blocked screen opens the browser and WhatsApp through one launcher seam.

### 12.8 Dashboard update pill (owner, 9 December 2026)

A small pill at the top right of the Dashboard header (like an editor's "Update available" button), one control that changes state; nothing pops up by itself. Settings → Updates keeps the full card with the same states.

| State | Pill | Click |
| --- | --- | --- |
| No update | hidden | — |
| Available | **Update available · Download & install** (cyan-soft) + small ✕ (hide until the next version) | starts the download |
| Downloading | **Downloading 45%** with a thin progress line; **Cancel** on hover | cancel |
| Preparing | **Preparing…** (SHA-256 check and the pre-update backup) | — |
| Ready | **Restart to update** (primary) | saves, closes the app; setup installs (Windows UAC, then the installer's own small "Installing…" window) and the app reopens (§12.1) |
| Updated | **Updated to 1.0.7 · See what's new** + ✕ | opens `https://showroompulse.web.app/releases/detail/?version=1.0.7` in the browser; the pill goes away after the click, ✕ or 7 days |
| Failed / cancelled | **Update failed · Try again** (or "Install cancelled") | retries from the step that failed; the details are in Settings → Updates |

The actual install can only run after the app closes (Windows cannot replace a running program's files), so **Installing** happens between **Restart to update** and the reopen. The pill comes from one `UpdateService` state shared with Settings. A sale or backup still running keeps **Restart to update** disabled with "Finish the current sale first".

### Release decisions to confirm before implementation

- Public GitHub distribution repository and optional custom domain.
- Code-signing certificate budget if the clean Windows 11 Smart App Control test fails (§12.2).
- Whether a free trial gets the 15-day writable grace (recommended: no, §12.4).
- What Lifetime includes: all future updates, or updates for a fixed time; and how often a license move to a new PC is free (§11 row 11).
- Oldest supported setup and migration path, plus exact Windows OS versions for the pilot.
- Website publishing accounts, public Play availability and approved terms.
- The first prices for the 1-month, 6-month and 1-year extensions (periods, Lifetime Rs 15,000, WhatsApp 0323-2224008 and manual trial approval are decided, see §9).
