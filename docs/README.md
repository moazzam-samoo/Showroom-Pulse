# Showroom Pulse: Documentation

The app's code is in `lib/` and its tests are in `test/`. Start with [`../README.md`](../README.md) for an overview, and read [`../AGENTS.md`](../AGENTS.md) for the developer and agent guide.

| Folder | What is inside |
|---|---|
| [`audit/`](audit/) | Code audit and bug-fix history |
| [`architecture/`](architecture/) | How the system is built |
| [`design/`](design/) | UI design rules |
| [`testing/`](testing/) | What tests to write when you change something |
| [`features/`](features/) | What the app does now and what is planned |
| [`project/`](project/) | Progress log and task tracker |
| [`plans/`](plans/) | Design notes for specific changes (most are already implemented) |

## Files

**audit/**
- [BUG_REPORT.md](audit/BUG_REPORT.md): full code audit (56 bugs), how each was fixed, and the commit for each fix
- [MANUAL_TEST_2026-12-03.md](audit/MANUAL_TEST_2026-12-03.md): manual test of the whole app from a fresh install (steps 1–4 done) and the bugs found (M1–M4)
- [MANUAL_TEST_2026-12-04_LICENSE.md](audit/MANUAL_TEST_2026-12-04_LICENSE.md): manual test of signed licenses and the License Manager, findings L1–L7
- [MANUAL_TEST_2026-12-04_SYNC_KEYS.md](audit/MANUAL_TEST_2026-12-04_SYNC_KEYS.md): manual test of sync keys (R0.2) through backup, restore and checkpoint; how to run the publisher tests
- [MANUAL_TEST_2026-12-06_NEW_SHOWROOM.md](audit/MANUAL_TEST_2026-12-06_NEW_SHOWROOM.md): full manual test as a brand new showroom: the offline app, the License Manager, and Cloud (Go Online, sync, pay, restore, pairing)

**architecture/**
- [SOFTWARE_ANALYSIS.md](architecture/SOFTWARE_ANALYSIS.md): complete software analysis (tech stack, modules, data flow)
- [ARCHITECTURE_REVIEW.md](architecture/ARCHITECTURE_REVIEW.md): senior engineering architecture and workflow review
- [MASTER_IMPLEMENTATION_PLAN.md](architecture/MASTER_IMPLEMENTATION_PLAN.md): master technical documentation (v3.0)

**testing/**
- [New client manual test flow](testing/client-user-flow-test.md) covers a fresh Windows install, 15-day license, ten bikes, six sales, Six Months Cloud payment and Android phone limits.
- [Mobile A–Z manual and release checklist](testing/mobile-r1-release-checklist.md) covers Windows setup, Android owner flows, PDFs, privacy and Play release validation.
- [Google Play Console submission guide](testing/play-console-submission-guide.md) covers App Content, Data Safety, reviewer access, store listing and release rollout.
- [TESTING_GUIDE.md](testing/TESTING_GUIDE.md): the tests to write for each kind of change, how to write them here, and known gaps. **Read before changing code.**

**design/**
- [DESIGN_SYSTEM.md](design/DESIGN_SYSTEM.md): design identity lock (colors, typography, components); read it before UI work
- [mobile-design-system.md](design/mobile-design-system.md): mobile brand, tokens, components, responsive layouts, transaction states and Figma handoff
- [mobile-figma-ui-ux-prompt.md](design/mobile-figma-ui-ux-prompt.md): prompt for the Figma design of the mobile app (46 screens) and six Windows cloud-setup frames
- [mobile-r1-ui-master-prompt.md](design/mobile-r1-ui-master-prompt.md): Android-only Flutter UI prototype brief with R1 screen mapping, local fixtures, read-only navigation and PDF preview flows
- [website-figma-ui-ux-prompt.md](design/website-figma-ui-ux-prompt.md) covers setup downloads, release notes, support, public policies and eight Windows update frames.
- [Public policy pages](../website/README.md) contains the Privacy Policy and Account Deletion pages with local preview and hosting steps.
- [website-design-system.md](design/website-design-system.md): shared brand, responsive layouts, components and feedback for website downloads and Windows updates
- [website-admin-figma-ui-ux-prompt.md](design/website-admin-figma-ui-ux-prompt.md): 18 private admin screens for Windows releases, Google Play, website content, media and publishing history
- [website-ui-master-prompt.md](design/website-ui-master-prompt.md): UI-only build brief for the public website (Part A) and Website Admin (Part B) in `website/site` and `website/admin`, with fixtures, the slide contact flow and no backend

**features/**
- [CURRENT_FEATURES.md](features/CURRENT_FEATURES.md): what the app can do today
- [FUTURE_FEATURES.md](features/FUTURE_FEATURES.md): roadmap

**project/**
- [PROJECT_LOG.md](project/PROJECT_LOG.md): phase-by-phase commit log
- [TASK_TRACKER.md](project/TASK_TRACKER.md): task checklist per phase

**plans/**
- [Website, Admin and Windows Updates](plans/website-admin-windows-updates.md) covers the public download site, Firebase plans, release publishing, in-app installer updates and testing.
- [dynamic-device-licensing.md](plans/dynamic-device-licensing.md): Firestore device licensing
- [export-size-analysis.md](plans/export-size-analysis.md) and [export-storage-fix.md](plans/export-storage-fix.md): why backups were 400+ MB, and the fix
- [settings-refinements.md](plans/settings-refinements.md): profile and settings changes
- [auto-comma-formatting.md](plans/auto-comma-formatting.md): thousands separators on money inputs
- [sales-tax.md](plans/sales-tax.md): sales tax on cash and installment sales (**implemented**; accountant answers in §10 still to fill)
- [multi-branch-sync-mobile.md](plans/multi-branch-sync-mobile.md): implementation plan v3 for branches, cloud sync and the mobile app (phases A, R0–R5, tests, decisions)
- [spike-s1-android-16kb.md](plans/spike-s1-android-16kb.md): Isar and Google Play's 16 KB page-size rule (result: use the `isar_community` fork)
- [spike-s2-domain-package.md](plans/spike-s2-domain-package.md): the shared pure-Dart rules package and the R0 extraction estimate
- [license-manager.md](plans/license-manager.md): the developer's License Manager app: screens, Firestore data, renewal rules, first use
- [spike-s3-sync.md](plans/spike-s3-sync.md): sync through Firestore (decision D1): data layout, push/pull flow, what the spike proves
- [spike-s4-signed-license.md](plans/spike-s4-signed-license.md): signed licenses, online renewal, grace and read-only; owner workflow and manual checks
- [multi-branch-user-journey.md](plans/multi-branch-user-journey.md): the owner's journey from the offline app to branches and the phone app (Roman Urdu)

## Where to put a new document

- An audit or a review goes in `audit/`.
- A plan for a change goes in `plans/`, named in kebab-case (for example `invoice-redesign.md`).
- Do not add Markdown files to the repo root. Only `README.md` and `AGENTS.md` belong there.
