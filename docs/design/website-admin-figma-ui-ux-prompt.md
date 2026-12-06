# Showroom Pulse Website Admin Figma UI UX Prompt

Attach the [official Showroom Pulse logo](../../assets/app_logo.svg), the [website design system](website-design-system.md) and the [public website prompt](website-figma-ui-ux-prompt.md) to your design tool. Paste everything between **Start of prompt** and **End of prompt**. This brief covers the private workspace that publishes product downloads and website content.

## Start of prompt

Design **Showroom Pulse Website Admin**, a private web panel at `/admin`. Its main job is uploading and verifying a Windows installer, then publishing one release record for the public Download page, release notes and the Windows update check. The team also manages Android's Google Play link and availability, website content and media, previews the Firebase plan catalog, and reviews publish activity.

Deliver editable Figma screens, a reusable admin component library and linked prototypes. Showroom licenses, plan pricing edits, payment verification and Cloud approvals are operated in the existing Windows **Showroom Pulse Admin** tool. The website's Plan Preview shows the public catalog in read-only mode.

### Visual design

Use the public website's visual system. Use the original Showroom Pulse mark and label the workspace **Website Admin**.

| Primitive | Value | Use |
| --- | --- | --- |
| White | `#FFFFFF` | Canvas, navigation, fields, sheets and buttons |
| Windows navy | `#0F172A` | Headings, text, control outlines and card tint |
| Cyan | `#06B6D4` | Selected indicators and progress |

- Tint card fills with **6% navy over white** (approximately `#F1F1F2`). Use a white fill with a **1.5 px navy outline** for primary actions. Use a thinner outline or text for secondary actions. Pair Draft, Ready, Published and Withdrawn with an icon and readable status label.
- Use **Roboto**, rounded outline icons, 16 px base padding, 8 px field and button radius and 12 px card corners. Use 28–32 px for page titles, 20–24 px for sections and 14–16 px for inputs and body. Use tabular figures for versions, file sizes and progress. Prefer flat rows and dividers for records and one dominant action per decision.
- Design desktop at **1440 × 900** and validate 1280 px. Start with a 224 px desktop sidebar. Use a menu drawer at 768 px and show key flows at 390 px with stacked fields or responsive rows. Keep footer actions above the keyboard and safe area. Use 44 px minimum targets, visible keyboard focus and accessible file-picker controls.
- Top bar has the workspace name, **View website** and account menu. Sidebar has **Dashboard**, **Windows Releases**, **Android**, **Website Content**, **Media**, **Plans Preview**, **Activity** and **Settings**. Show **Support** when the public contact form is enabled. Keep breadcrumbs, list filters and scroll position on back.
- V1 uses an authorized owner account. Design editor and publisher variants for later team access, plus session expired and access denied. Resolve permissions before presenting private drafts. Preserve server-saved drafts on session expiry and show the status of unsaved edits.

### Screen-by-screen inventory

Draw all **18 screen families** and their applicable states. Use the IDs as layer names and use the actual screen title in the UI.

| Frame | Layout and flow | Motion and feedback |
| --- | --- | --- |
| **WA01 · Admin Sign In** `/admin/sign-in` | Logo, email, password, show/hide, **Sign in** and **Forgot password?** → WA02. On valid access, open the permitted requested route or WA03. | Reveal once. Show button progress and inline invalid credentials, connection failure and role denied. |
| **WA02 · Password Recovery** `/admin/recover` | Email, **Send reset link**, generic request-received state, resend and Back to sign in. | Update validation in place. Confirm request received and restore focus on retry. |
| **WA03 · Dashboard** `/admin` | Current Windows release, Android availability, drafts needing action and recent publishing activity. **New Windows release** → WA05. Status cards open their corresponding screens. | Reveal summaries together. Update changed status instead of shifting the dashboard. |
| **WA04 · Windows Releases** `/admin/releases` | Version/build, platform, file verification, status, publish date and row actions. Filters are Draft, Published, Previous and Withdrawn. Open row → WA09. **New release** → WA05. | Update table results; preserve filters and scroll. Include loading, empty and retry. |
| **WA05 · Release Details Form** `/admin/releases/{id}/edit` | Fields for version, build, compatibility, release title and Windows x64. Stepper shows **Details → Installer → Release notes → Review**. Save draft and continue → WA06. | Step between stages. Update required fields, duplicate version and save error at their controls. |
| **WA06 · Upload & Verify Installer** `/admin/releases/{id}/installer` | Drop an approved setup file or **Choose file**. Show filename, optional size, transferred progress and verification. Retry, cancel and replace where available. Verified file → WA07. | Update progress in place. Use distinct Uploading, Verifying, Verified, Interrupted and Verification failed states. |
| **WA07 · Release Notes Editor** `/admin/releases/{id}/notes` | Edit What’s new, Fixes, Before updating and known issues. Show public release notes and the short in-app summary. **Review release** → WA08. | Update preview, with saving, saved, unsaved and retry variants. |
| **WA08 · Review & Publish** `/admin/releases/{id}/review` | Summarize verified file, version and release data. Preview public Download, release detail and the Windows update panel. Authorized **Publish release** shows a confirmation. Editor variant shows review and owner publishing requirement. | Sheet confirmation. Keep the action busy during publication. Confirm the acknowledged live state or offer recovery after failure. |
| **WA09 · Release Details & Distribution** `/admin/releases/{id}` | Status, file details, publish date, release notes, public links and timeline. Draft resumes its incomplete step. Live version offers **View download page** and **Withdraw release** with reason and scope. | Reveal details, Sheet withdrawal and Update the badge after confirmation. |
| **WA10 · Android / Google Play** `/admin/android` | Edit the official listing URL and choose **Coming soon**, **Available** or **Temporarily unavailable**. Test the link, preview Home and Download CTA and **Publish settings**. | Update preview, with invalid/missing URL, checking, saved and publish-failed variants. |
| **WA11 · Website Content** `/admin/content` | List Home, Features, Editions copy, install/update guide, Help/FAQs, Contact, Privacy and Terms. Show last updated and draft/published state. Select a page → WA12. | Update filters and preserve row focus on back. |
| **WA12 · Page Editor** `/admin/content/{page}` | Edit structured fields like Home headline, product preview, download button labels and help sections. Choose asset via WA13. Desktop/phone preview → Save draft → Review changes → Publish. | Update draft preview. Sheet publish/discard confirmation. Show version conflict and retry. |
| **WA13 · Media Library** `/admin/media` | Search screenshots, feature images and social images. Upload, preview, add alt text and see where each asset is used. Select back to WA12 or review a replacement/removal. | Update file progress and rows. Sheet details/confirmation. Show empty, invalid file, interrupted and asset-in-use states. |
| **WA14 · Firebase Plans Preview** `/admin/plans` | Read-only **Monthly**, **6 Months** and **Yearly** selector. Show actual active category cards, price, phone/branch/staff allowances and support tier. Show trial/discount when configured, last successful read and Refresh. | Update filtered cards. Include loading, unavailable period, empty catalog and Firebase retry. |
| **WA15 · Activity Log** `/admin/activity` | Filter by actor, action and date. Show published or withdrawn releases, listing settings, content publication and account actions. Open details with timestamp and changed item. | Update filters. Open details in a drawer and restore focus on close. |
| **WA16 · Account & Access** `/admin/settings` | Account, current role, session, sign-out. Add team invite and access-change states if later roles are enabled. | Sheet confirmation. Update signed-out or changed-access state after acknowledgement. |
| **WA17 · Support Inbox** `/admin/support` | Optional when the public contact form is enabled. Filter New, Open and Resolved. Open sender, topic, optional version and message. Assign or resolve when permitted. | Update the row and detail. Show empty, restricted and failed-update states. |
| **WA18 · Access & Recovery** | Shared full-page variants for sign-in required, expired session, permission denied, missing record and temporary service error. Actions are **Sign in again**, **Go to dashboard** or **Try again** as applicable. | Reveal state once and restore the permitted destination after recovery. |

### Core workflow · Upload and publish a Windows release

1. **Create draft.** Open Windows Releases and select **New release**. Enter version/build, architecture, compatibility and release title. Duplicate version offers a link to the matching release. Save the draft and keep its last-saved time visible throughout the wizard.
2. **Upload installer.** Select the approved, versioned `.exe` using the file picker or drop zone. Show actual bytes transferred where known and clear Cancel, Retry and Replace actions. A canceled or interrupted transfer keeps the release draft accessible.
3. **Verify installer.** Show Uploading, Verifying and Verified as distinct states. Surface the file identity, checksum or publisher when available and show the plain-language reason for failed verification. Review becomes available for a verified artifact.
4. **Write release notes.** Edit the public summary, changes and fixes plus any installation notes. Show a side-by-side public notes preview and shorter Windows Update message. Mark all previews with **Draft preview**.
5. **Review and publish.** Show the public Download card, release details and Windows **Update available** preview for a compatible older install. Confirm destinations. Publish one verified release record that supplies both the public website and Windows updater. If the publish acknowledgement fails, show **Check publish status** before another attempt. A failed new publication keeps the existing public release available.
6. **Check live release.** Show Published, time, actor, version and links to the Download page and Release Notes. Show the publish in Activity.
7. **Withdraw.** Release details → **Withdraw release** → reason and impact → confirm. Show which download and future update offer is affected. Current installations keep their installed version. The public page offers an available verified version when applicable or shows an unavailable state with help. A validated newer release restores the update offer.

Use a unique file per published version/build. Keep previous release records and their distribution status readable. Link **Draft**, **Uploading**, **Verifying**, **Ready to publish**, **Publishing**, **Published**, **Previous**, **Withdrawn** and **Failed** variants. Distinguish a validated file from a published release at every step.

### Core workflow · Configure Android availability

Open **Android** → paste the official Play Store listing → **Test link** → preview Home and Download → publish the correct availability. **Coming soon** shows plain website copy, **Available** shows the official **Get it on Google Play** action, and **Temporarily unavailable** offers installation help. Windows download stays accessible throughout. Android package upload and review occur in Google Play Console. Use a Figma placeholder for the public listing until its URL is supplied.

### Core workflow · Publish website content

Open Website Content → choose a page → edit a draft → select approved media → preview at desktop and phone widths → review changed sections → publish. Show whether a change affects Home, Help or another public route. Confirm only after the draft's public version is saved. Show which pages use an image before replacement or removal. Use fictional showroom samples for screenshots and approved copy for policies. The Plans page supports editing its surrounding public copy; its price and allowance cards use the Firebase catalog.

### Prototype fixtures and data handoff

- Use **1.0.5 / build 5** as the sample published Windows version and **1.0.6 / build 6** as the sample draft. Use `ShowroomPulse_Setup_v1.0.6.exe`. Mark example file size, hash, publisher, date and Google Play URL as fixtures until real release data is supplied.
- Map version/build, platform/architecture, compatibility, release notes, artifact reference, verification outcome, publish time and distribution status to the shared release view. WA08 uses the draft. WEB04, WEB06 and WU04 use the final compatible published release.
- Use the existing website's fixture prices for WA14. **Basic Rs 1,500 / 7,500 / 14,000**, **Pro Rs 3,000 / 15,000 / 28,000**, **Max Rs 5,000 / 25,000 / 48,000** in Monthly / 6 Months / Yearly order. Source the displayed catalog from `plans/{planId}` and public trial/discount fields in `billing/config`. Use synthetic emails and fictional showroom data in the prototype.

### Components and motion

Build reusable shell/sidebar, breadcrumb, sign-in form, alert, summary tile, record table, filter, stepper, release form, upload region, verification card, preview drawer, status label, confirmation, activity log, empty state and recoverable-error components. Use default, selected, focused, disabled, loading, valid, invalid, failed and success variants where appropriate. Keep status readable using text, icon and position.

Use **Reveal** at 160 ms for first entrance, **Update** at 120–160 ms for status and previews, **Step** at 200 ms for wizard transitions, **Sheet** at 200–240 ms for overlays and **Confirm** at 180 ms after a verified result. Use an instant change or a fade of at most 100 ms for reduced motion. Keep focus and actionable status text available through transitions. Use progress only while a real operation is pending.

### Figma pages and prototype handoff

Create **Foundations**, **Admin Components**, **Admin Desktop**, **Admin Responsive**, **Upload & Publish States**, **Public / Windows Preview** and **Prototype & Handoff**. Use Auto Layout, editable fields and published variables. Include 1440, 768 and 390 px examples for key paths.

1. Sign in → Dashboard → New release → Upload/Verify → Release Notes → Review → Publish → public Download and Windows Update previews.
2. Upload interrupted → Retry → verification failure → Replace → verified. Include distinct publish failure and check-current-status paths.
3. Live release → Withdraw with reason → distribution outcome → Activity Log.
4. Android Coming soon → enter listing → verify the link → publish Available → public Play Store badge preview.
5. Edit Home section → choose media → desktop/phone preview → publish → public Home.
6. Firebase Plans Preview → switch period → inspect active plan → retry a failed catalog read.
7. Session expires during a draft → sign in again → permitted draft. Open a separate editor-only publish review.
8. Optional Support Inbox → open a request → resolve → activity entry.

Deliver all WA01–WA18 screens, relevant variants, responsive examples, a screen index, linked flows and recovery paths. Include the purpose and duration of animations, target permissions, the live release and catalog data mapping, and acceptance notes for the upload and publish states.

## End of prompt
