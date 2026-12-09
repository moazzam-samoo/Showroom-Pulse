# Showroom Pulse Website, Admin and Windows Updates

**Implementation plan · 9 December 2026**

Website se naya customer Windows setup download karega. Jo customer pehle se Windows app use karta hai usko internet milne par **Update available** dikhega. **Download & install** dabane ke baad app installer download aur verify karegi, current work safely close karegi, aur setup chalaye gi. Windows ki permission prompt aaye to user usko approve karega. Installation ke baad app apne aap khulegi jab Windows restart ki zaroorat na ho.

## 1. Current state

| Area | Repo mein abhi kya hai | Plan ka deliverable |
| --- | --- | --- |
| Website | Firebase Hosting config aur static homepage, Privacy Policy, Account Deletion aur private review route | Product site with Windows setup, Firebase plans, release notes, Help and public Play Store link when available |
| Design | Public website frames WEB01–WEB15, Windows WU01–WU08 and private admin WA01–WA18 | Responsive implementations based on the existing design system |
| Windows setup | Inno Setup, Windows x64 build path, fixed AppId, existing installer license flow. Current workspace reports version **1.0.6**, build **6** | Signed, versioned setup with a verified in-place upgrade path |
| Windows update | Installer links to the website and app already has a shared shutdown path | Online checks, Settings → Updates, download, verification, install, resume and recovery |
| Admin | Website admin design and the existing Showroom Pulse Admin Windows tool for licenses and Cloud | Private website publishing panel with release and site permissions |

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
| Artifact verification | Windows release workflow with a protected runner or signing service | Verify setup identity, exact bytes, SHA-256, Authenticode publisher and compatible release metadata before creating an approved artifact record |
| Windows updater | Small Flutter update service and a Windows install handoff | Discover, download, validate, close safely, start setup and report the outcome |

**Hosting cost assumption.** Keep the first version compatible with Firebase Spark within its quotas. Spark Hosting blocks Windows executable uploads. GitHub Releases is the proposed binary host. Website admin initially attaches an artifact already uploaded by the release workflow. Direct EXE upload from the browser is a later integration with a trusted upload service and scoped credentials. Confirm certificate or signing-service cost separately before enabling one-click installation. [Firebase Hosting limits](https://firebase.google.com/docs/hosting/faq-and-troubleshooting?hl=en) · [GitHub Releases limits](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases)

### Technology decision

| Component | Stack | Implementation boundary |
| --- | --- | --- |
| Public site | **HTML, CSS and browser JavaScript modules** | Keep page headings, descriptions, navigation, help and policies in HTML. Load live prices, download details and release notes from Firestore. Update the live sections in place and keep the rest of the page readable on a failed request |
| Admin | **React, TypeScript and Vite** | Build the release wizard, previews, drafts, tables and publish feedback as a client-side app mounted at `/admin/`. Use Firebase Auth, the Firestore Web SDK and typed validation at data boundaries |
| Hosting and database | **Existing Firebase Hosting, Auth, Firestore and Security Rules** | Serve one static site and one admin bundle from the same domain. Use Rules and transactions for permissions and publication. The initial flow can operate on Spark without a web server or Cloud Functions |
| Windows update UI | **Existing Flutter, Dart and GetX** | Reuse Settings, app startup, current Firestore REST client where suitable, and backup services. Keep network and version logic testable without Flutter UI |
| Windows install | **Inno Setup and a small Windows-native handoff helper** | Keep the existing Inno AppId. Use Windows APIs to validate the installer signature, run the approved setup and report its result |
| Release distribution | **GitHub Releases plus a trusted release workflow** | Build, sign, upload and verify the immutable setup before it is selectable in Admin. A protected operator CLI can perform verification and attestation first. Automate those exact steps in CI after the signing setup is ready |

Public HTML follows the implementation used by the current policy pages. The admin bundle can be deployed as static assets on Firebase Hosting. [Flutter web guidance](https://docs.flutter.dev/platform-integration/web/faq) · [Vite deployment guide](https://vite.dev/guide/static-deploy#google-firebase)

### Repository and Hosting layout

```text
website/
  public/                  Existing HTML pages, new public routes, shared CSS and JS
  admin/                   React source, TypeScript config, Vite config and npm lockfile
  scripts/                 Assemble and verify the Hosting output
  dist/                    Generated Hosting output with public files and admin bundle
firebase.hosting.json      Hosting configuration and Firestore rules path
firebase/firestore.rules   Access rules for public reads, drafts and publication
lib/app/core/update/       Proposed Dart release model, update service and download tracking
windows/                   Windows-specific signature and setup handoff
installer/setup.iss        Inno Setup script for fresh installs and upgrades
```

- Copy `website/public/` to `website/dist/`, then build Vite with base `/admin/` into `website/dist/admin/`. Assert that policy HTML, assets and the reviewer page exist before deploying. Keep the build output ignored and commit the admin npm lockfile for reproducible builds.
- Emit real HTML entries for Home, Features, Editions, Download, Help, Contact and policies. Use public JavaScript modules for Firebase reads. Start with a shareable release detail URL on a real HTML page such as `/releases/detail/?version=1.0.7`, so direct links survive reloads. Load pricing and release data only on pages that display them.
- Scope the Hosting React fallback to `/admin/**`. Keep the existing clean URLs, application-level 404, public policy pages and private review headers. Add `noindex` for admin routes. Firebase Auth and Firestore Rules still decide which protected data a signed-in browser may access.
- Treat editor text and release notes as structured fields or plain text. Reuse one URL validator for configured public destinations, with an explicit allowed host per use. Keep the release verifier's credentials out of the public site and admin bundle.
- Run Admin against Firebase emulators for writes. Preview the Hosting build before production and test admin publishing against an emulator or staging Firebase project. On production deploy, publish the required Rules and verify the public paths, admin route reload and approved release visibility using the existing Hosting site.

## 3. Public website

Use the existing product mark, white background, navy text and outlines, light navy cards and cyan accents. Use synthetic showroom screenshots and keep the download action visible on phone and desktop.

| Page | Content and user action |
| --- | --- |
| **Home** `/` | Hero with Windows product screenshot tabs for Overview, Stock and Installments. **Download for Windows** and **View plans**. Show Android availability and concise sections for key showroom tasks |
| **Features** `/features/` | Procurement and stock, cash and installment sales, customer records, reports and tax, investment, and the current Cloud and Android features |
| **Plans & Editions** `/editions/` | Separate one-time Windows Lifetime from recurring Cloud plans. Monthly, 6 Months and Yearly selector, active plans sorted by Firebase order, PKR total per period, trial and eligible Lifetime discount. Display branch and staff limits alongside the features actually shipped. Keep sample pricing in design and tests |
| **Download** `/download/` | Windows version, date, architecture, verified installer size, **Download setup**, **Release notes** and **How to install**. On phone, keep a copyable Windows link. Android card points to the official Play listing when available, otherwise shows **Coming soon** or **Temporarily unavailable** |
| **Releases** `/releases/` and release detail | Published notes newest first, with version, fixes, compatibility and known issues. Keep older notes available. Enable old installer links only for versions approved for distribution |
| **Help and Contact** `/help/`, `/help/install-update/`, `/contact/` | Fresh install, licensing, Windows updates, manual recovery, Cloud setup, backups and mobile pairing. Start with support email. Add a form and inbox once real delivery and spam handling are implemented |
| **Policies** `/privacy/`, `/account-deletion/`, `/terms/` | Preserve existing public policy URLs and published content. Publish Terms once approved. Keep Android's store and in-app links working |
| **Errors** | Missing page, unavailable catalog and temporary service error with retry. Show a compatible fallback download only when it is still approved |

Protect the existing reviewer route and headers during Hosting deploys. Keep the **Google Play** button independent of Windows release publication. Use the Android listing URL only after public availability is verified. [Website Figma flows](../design/website-figma-ui-ux-prompt.md) · [Google Play listing links](https://developer.android.com/distribute/marketing-tools/linking-to-google-play#linking-to-a-store-listing)

## 4. Website Admin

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
2. Sign and timestamp the setup and Windows executables where applicable. Upload the versioned setup to the distribution repository. The verification workflow reads back the public file, checks version, architecture, size, SHA-256 and Authenticode, then writes a trusted artifact record. Verify a fresh install and the in-place upgrade before promotion.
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

Use restrictive rule matches for these collections. Release publication must bind to an artifact approved by the trusted verifier. Validate the normalized URL against the chosen distribution repository, its expected asset name and allowable HTTPS redirect hosts. Use signed release metadata that Windows verifies with a trusted update key independent from license signing. Check Authenticode authenticity and the approved publisher independently of the displayed metadata. Keep the installation link unavailable for invalid, withdrawn or incompatible artifacts. [Firestore rule validation](https://firebase.google.com/docs/firestore/security/rules-conditions) · [Microsoft Authenticode verification](https://learn.microsoft.com/windows/win32/seccrypto/using-signtool-to-verify-a-file-signature)

## 5. Windows app update flow

1. **Discover.** After the normal app startup, check in the background when the release endpoint is reachable. Propose a check at startup, then at most every six hours while the app is active. Retry with backoff after failures and trigger a debounced check when connectivity returns or the app resumes. **Settings → Updates → Check for updates** is always available on demand. An offline, timed-out or malformed response leaves daily work available and is shown separately from **Up to date**.
2. **Offer.** Compare the installed build with the published compatible release. Show a small **Update available** action in the app shell and the full card in Settings with old → new version, size, notes and **Download & install**. Offer **Not now**. Show the manual download page if an upgrade prerequisite blocks the in-app update. Lifetime/offline and Cloud editions use the same public Windows release feed without signing into Cloud.
3. **Download.** After the click show progress or an indeterminate state, with Cancel until setup starts. Stream to a temporary per-user update directory, enforce safe filenames and size limits, and verify complete bytes, SHA-256, trusted metadata and expected Authenticode signer. Clean up partial or invalid files and offer retry. A first release can restart failed transfers from zero.
4. **Prepare.** Prompt the user to save open work. Wait for active sale, restore, backup or other writes to finish. Create and verify a pre-update backup through the existing backup/checkpoint flow. Choose backup coverage based on migration risk and retain it separately from ordinary cleanup. If backup or graceful database close fails, keep setup from starting and show a clear recovery path. The current `AppShutdown` closes Isar as a best effort, so the update path needs an observable close success.
5. **Install.** A small helper starts before app exit and waits for the running process to close. Re-check the live release status and verification before setup handoff. Start the verified Inno Setup installer for the same AppId, install scope and directory. Preserve per-user vs per-machine installs, desktop shortcuts and local data. Use an unattended wizard after consent with no forced reboot. Per-machine installs surface Windows UAC, and declining it returns a canceled state. Run the app again under the normal desktop user after a successful install.
6. **Confirm.** Handle setup exit status, UAC cancellation, failure and a restart-required result distinctly. After launch, verify the installed version/build and successful startup before showing **Updated to …**. A canceled install shows the actual installed version and gives a retry path. Retain a local diagnostic log and the manual download link.

**One-time bootstrap.** PCs that have a build without the updater install the first updater-enabled setup from the website. Future versions appear automatically when those PCs get internet. Test the bootstrap from the oldest Windows build that is still supported.

**Data and recovery.** Upgrade in place and validate normal Isar migrations before publishing. Keep the files in `Documents/ShowroomPulse` or the legacy data location, app settings, Windows license and Cloud state. Avoid uninstalling as part of an update. A forced app kill can interrupt showroom writes, so the updater needs a guarded shutdown path. Standard recovery is retrying the verified setup or installing a newer fix. If a schema change prevents opening the old app, an explicit support-led recovery uses a compatible backup and coordinates with the existing Cloud publish hold. [Backup service](../../lib/app/core/services/backup_service.dart) · [Shutdown helper](../../lib/app/core/utils/app_shutdown.dart) · [Inno Setup command-line options](https://jrsoftware.org/inno-setup/documentation/topic_setupcmdline.htm) · [Inno Setup exit codes](https://jrsoftware.org/inno-setup/documentation/topic_setupexitcodes.htm)

## 6. Implementation order

| Phase | Tasks | Done when |
| --- | --- | --- |
| **0 · Release foundation** | Inventory distributed versions and install modes, choose public asset repo, decide signing setup, unify version/build and prepare Windows VM snapshots | A signed, versioned EXE can be downloaded publicly and verified against the expected publisher and hash |
| **1 · Release catalog and public launch** | Add Firestore catalog and rules. Implement shared layout, Home, Download, Releases, Plans, Help, policies and Play Store availability. Provide the first verified setup | New customers can install from the site and active Cloud plans match the Firebase catalog |
| **2 · Website admin** | Add sign-in and roles, release workflow, artifact attestation, preview, publish, withdraw, audit, Android settings and public page editor | An authorized publisher can ship and withdraw a release, and a failed draft cannot change the public download |
| **3 · Windows updater** | Add update service, Settings UI, shell notice, safe download and validation, backup, shutdown, Inno helper and restart/recovery | An older updater-enabled build downloads and installs a signed newer build via the same published record the website shows |
| **4 · Pilot and rollout** | Test an allowlisted pilot environment, verify Windows 10/11 and existing data, publish as stable, exercise withdrawal and support instructions | A clean install and upgrade both pass from the public website, and production release publication and recovery are documented |
| **5 · Admin expansion** | Add direct uploads where an approved upload service exists, richer media tools, optional support inbox and team management | File permissions, approvals, usage references and support delivery are verified |

### Implementation tickets for the first launch

- [ ] **Release foundation.** Record the latest shipped build and download size. Confirm the distribution repo and signer. Build and verify one installer from a single version input. Store the artifact's public URL and verification fields in the staging release catalog.
- [ ] **Website shell.** Build the static pages, shared layout and responsive styles. Integrate active Firebase plans, Android availability and the published Windows release. Make fresh installer download, direct notes links and Help work in a browser without sign-in.
- [ ] **Publish path.** Add and test the Firestore Rules. Build `/admin/` sign-in, dashboard, Windows Releases and the release wizard. Implement Admin draft editing, verified artifact selection, atomic publish, withdrawal and activity. Add Android settings, plan preview and website content editing after the publish path works end to end.
- [ ] **Updater bootstrap.** Implement Flutter checks, download and verification, then the Windows handoff. Validate shutdown, installer results, normal-user relaunch and upgrade with existing data. Ship the first updater-enabled Windows installer on the website.
- [ ] **Release drill.** From Admin publish a newer pilot build. Check the installed bootstrap build sees and installs it. Verify the website exposes the same version, and test recovery for a canceled or withdrawn update. Promote only through the verified stable-release flow.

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

### Release decisions to confirm before implementation

- Public GitHub distribution repository and optional custom domain.
- Code-signing publisher, certificate or managed signing service, and key ownership.
- Oldest supported setup and migration path, plus exact Windows OS versions for the pilot.
- Website publishing accounts, public Play availability and approved terms.
