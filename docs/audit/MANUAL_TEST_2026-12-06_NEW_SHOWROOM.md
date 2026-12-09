# Manual test run, 2026-12-06 (brand new showroom, offline and Cloud)

The whole Windows app and the License Manager are tested by hand, as a brand new showroom, from empty data to Go Online, paying, a restore and pairing.
Bugs are only written down during the run. They are all fixed together at the end, test-first.

**Starting point:**
- **This PC:** no data and no settings. The old data is in `Documents\ShowroomPulse_backup_2026-12-06`, and only the PC's license was kept.
- **Cloud:** no online showrooms, trial requests, payments or logins. The License Manager has one plan (Monthly) and no trial or payment settings yet.

The phone app does not exist yet. Step 21 checks the PC side of pairing only.

**Result (2026-12-07):** steps 13–22 (License Manager and Cloud on Windows) are done. Steps 4–12 wait for the full test after the mobile app.

**Scope change (owner, 2026-12-06):** only what is new is tested now: the License Manager (B) and Cloud on the Windows app (C), with the fixes of the 2026-12-06 audit. Steps 4–12 wait for the full test of both apps after the mobile app is built (logs watched then too). Before step 13 the online data was emptied again (one leftover sim login removed); plans and the Lifetime license of this PC were kept. The PC keeps the data of steps 1–3.

## Steps

| # | Area | Status |
|---|---|---|
| 0 | Clean data, settings and cloud | done |
| **A** | **Windows app, offline** | |
| 1 | Launch: license, splash, walkthrough, first login (admin / admin123) | OK (license, walkthrough, login, empty dashboard; log clean) |
| 2 | Settings: profile, showroom info and logo, financial defaults, inventory lists, change password | OK (log clean) |
| 3 | Investment: capital injection (each pool), withdrawal, history and filters | OK (log clean; the old M1 ListTile warning no longer shows) |
| 4 | Procurement: supplier (photos, CNIC), purchase batch, cash guard, edit batch, remove a bike from a batch, bill image | postponed: full app test after the mobile app |
| 5 | Inventory: set sale prices, add single bike (new and used), edit, filters, details, delete | postponed: full app test after the mobile app |
| 6 | Sales: cash sale, installment sale, witnesses, papers, invoice PDF, sale details, delete sale | postponed: full app test after the mobile app |
| 7 | Installments: payment, partial and late payment, discount, admin complete, statements PDF | postponed: full app test after the mobile app |
| 8 | Customers: history, edit, PDF/ZIP export, delete | postponed: full app test after the mobile app |
| 9 | Sales tax: enable, taxed cash and installment sales, receipt, cancel, remittance, CSV | postponed: full app test after the mobile app |
| 10 | Reports: profit, charts, expenses (cash guard), PDF | postponed: full app test after the mobile app |
| 11 | Dashboard: KPIs, quick actions, stock card link, upcoming installments, alerts | postponed: full app test after the mobile app |
| 12 | Database: backup export, checkpoints, restart, logout, tray, exit | postponed: full app test after the mobile app |
| **B** | **License Manager** | |
| 13 | Plans tab: plans (price, days, phones), trial settings, where owners pay | OK (plans and a bank account saved; the bank way showed in Pay) |
| **C** | **Cloud on the Windows app** | |
| 14 | Settings → Cloud: Upgrade card, plans, Lifetime price | OK after N2, N4, N6 (plan cards with the free trial, Lifetime prices). 2026-12-07: plan categories Basic / Pro / Max with the Monthly / 6 Months / Yearly switch and Lifetime prices, seen on the PC |
| 15 | Go Online: account, email link, trial request | OK after N1, N5, N7, N8 (a paid plan, Yearly, paid first with a TID and a receipt). 2026-12-07: Basic paid first again after N24; the done screen (N25) shows after Send |
| 16 | License Manager → Online: Approve; the wizard uploads, compares totals, Approve, Connected | OK after N10, N11, N16 ("Payment OK, approve": Yearly paid until 6 Dec 2027; uploaded and Connected). 2026-12-07: again with Max · 6 Months paid first, uploaded, totals matched, Connected |
| 17 | Sync: indicator, a change goes online by itself, offline and back | OK 2026-12-07: capital injections went online by themselves; Offline with the internet off, Synced again when back (N14, N15, N17) |
| 18 | Cloud & Subscription: plan, trial banner, Export data | OK 2026-12-07: Your plan (MAX badge, Max · 6 Months, paid until, days left, features), top plan text, Synced, phones 0 / 5, Back up this PC (N12, N13, N18, N19) |
| 19 | Pay / Renew: TID and picture, Reject with a reason, send again, Accept | OK 2026-12-07: Renew sent (done screen N25), rejected with a reason in the License Manager, Pay again, Accepted; paid until moved on by 6 months |
| 20 | Restore a backup: the release dialog, Not now, Send | OK 2026-12-07: Back up this PC, then Database → Import of it; after the restart the dialog showed, Not now kept it held, the indicator opened it again, Send synced |
| 21 | Pair a phone: QR and code, countdown, New code, phone limit text | OK 2026-12-07 (PC side): QR and 6-digit code, countdown every second (N3), New code, phone limit; the phone side comes with the mobile app |
| 22 | Turn off Cloud (last, optional) | OK 2026-12-07: signed out, PC data untouched; with a paid plan the "Cloud is off" card shows the plan and one sign-in (Welcome back) goes straight to Connected (N23, N27) |

## What to do in each step

Steps 1–12 are the same as in [MANUAL_TEST_2026-12-03.md](MANUAL_TEST_2026-12-03.md); this time step 4 includes removing a bike from a batch. Note the totals you see in step 11 (stock, outstanding installments, cash); step 16 compares them with the cloud.

**13. Plans tab** (License Manager):
- Check the Monthly plan: price, days and **Owner phones included**.
- Under **Trial settings**, set the trial days, the delete days and the Lifetime discount.
- Under **Where owners pay**, fill in at least one way to pay (JazzCash, EasyPaisa or bank), then **Save**.

**14. Settings → Cloud:**
- The Upgrade card lists the plans, the trial length and the Lifetime discount. This PC has a Lifetime license, so it should show both prices.
- Turn off the internet, then press **Try again**: there should be a plain message.

**15. Go Online:**
- Create the account with your own email.
- Open the link in the mail. The wizard should move on by itself, without a button.
- Press **Request free trial**. The wizard then shows "Waiting for approval".

**16. Approval:**
- In the License Manager → **Online**, open the trial request and press **Approve**.
- On the PC, the wizard moves on, uploads, and shows PC and cloud totals side by side. They must match the figures noted in step 11.
- Before the upload the wizard says "Saving a backup of this PC first…", then "Backup saved: …". The file is in `Documents\ShowroomPulse\Backups\Before_Go_Online_….showroompulse` (new, audit fix).
- Every row must match exactly (to the paisa); there is no tolerance any more.
- Press **Approve**, then **Connected**.
- (Optional) Reject once first, check that the reason shows on the PC, then **Send again**.

**17. Sync:**
- The sidebar icon shows **Synced**.
- Make a sale or edit a bike price. A few seconds later the icon is Synced again, without pressing anything.
- Turn off the internet and make a change: the icon shows **Offline**.
- Turn the internet back on: within about a minute it shows Synced again.

**18. Cloud & Subscription** (Settings → Cloud):
- It shows the trial, the days left, and the banner (also on the Dashboard).
- Press **Export data**. A JSON file appears in the PDF folder.

**19. Pay / Renew:**
1. Choose a plan and a way to pay. The account details you saved in step 13 are shown.
2. Type any TID, attach a picture, and press **Send**. The screen shows "Your payment is being checked".
3. In the License Manager → **Online** → **Payments to check**, press **View receipt**, then **Reject** with a reason.
4. Back on the PC, press refresh in Settings → Cloud. The banner shows the reason.
5. Send again with another TID, then press **Accept** in the License Manager. Press Accept quickly twice (or Refresh and look): the plan is credited **once** (30 days, not 60) (audit fix).
6. Settings → Cloud shows the plan with **Paid until**.

**20. Restore:**
1. Make one change first (for example add capital), so the backup is older than the PC. Then Settings → Database: import the backup saved by Go Online (`Documents\ShowroomPulse\Backups\Before_Go_Online_….showroompulse`). The app restarts.
2. On the Dashboard, "Send this restored data online?" opens. Press **Not now**. The sync icon shows **Needs attention**.
3. Click the icon. The dialog opens again. Press **Send restored data online**. The icon shows Synced.

**21. Pair a phone:**
- Settings → Cloud → **Pair a phone**. The QR and the 6-digit code appear together, with the countdown.
- Press **New code**: the code changes.
- Go back. The code is removed from the cloud.
- The phone app is not built yet, so the pairing itself waits for it.

**22. Turn off Cloud:**
- Read the confirmation, then confirm.
- The sync icon disappears, the Upgrade card is back, and every record on the PC is still there.
- Restart the app: the old plan and banner do not come back (audit fix).

## Bugs found

| ID | Step | Screen | What happened | Expected | Severity | Status |
|---|---|---|---|---|---|---|
| N1 | 15 | Go Online → Verify your email | After the link was clicked (the login was verified on the server) the wizard kept "Waiting for the click". Log: `Listen for query at trial_requests/<uid> failed: Missing or insufficient permissions`. The Firestore plugin on Windows did not pick up the login made in the same session. | The wizard moves on to Request free trial within a few seconds | Medium | fixed: trial requests read and sent over REST as the owner (`CloudConnection.trialRequests`, tests in `cloud_connection_test.dart`); confirmed in the app |
| N2 | 15 | Go Online → Verify email, plan, waiting | Endless spinners on Verify email and Waiting for approval; the wizard went straight to the free trial with no plan to choose; going back and returning lost the step and the chosen plan. | A Check button on each waiting step; the free trial as one card among the plans; the step and the chosen plan kept | Medium | fixed: "I have verified" / "Check now" buttons (the page still checks by itself), plan cards (Free trial, then the plans with Lifetime prices), the chosen plan kept in prefs and offered as "Pay for <plan>" once connected; the Upgrade card shows where Go Online stopped; confirmed in the app |
| N4 | 15 | Go Online → Waiting for approval | A paid plan (Yearly) was chosen on the Upgrade card, but the waiting page said "Free trial requested". The plan was saved; the title was built once, before the plans had loaded. | The page names the chosen plan and says it is paid after approval | Medium | fixed: the waiting step is rebuilt when the plans arrive; a paid plan reads "<plan> plan requested … pay for <plan>" with no free-trial wording (test in `go_online_view_test.dart`); confirmed in the app |
| N5 | 15 | Go Online, paid plan | A paid plan led to "plan requested" and the payment only after approval and upload. | A paid plan is paid first, like real apps: plan, then Pay (TID, receipt), then approval | Medium | fixed: Pay form inside the wizard, the payment goes with the request; License Manager "Paid first" + View receipt + "Payment OK, approve" starts the paid plan at once (needs the new `firebase/firestore.rules` published); live sim phase `payfirst` |
| N6 | 14 | Settings → Cloud | After the online login was deleted, the card still said "Go Online in progress" without plans. | Starts over with the plans | Medium | fixed: a deleted login sends the PC back to the account step; the card asks Firebase on open and shows the plans until approval |
| N7 | 15 | Settings → Cloud → Go Online | Going to the Dashboard and back to Settings showed a red error: "GoOnlineController not found". GetX removed the controller with the Settings page; the Cloud area still showed Go Online. | Go Online opens again where it was | High | fixed: the Cloud area makes the flow's controller again before showing it (`CloudPane.ready`, test in `cloud_pane_test.dart`) |
| N8 | 15 | Settings → Cloud | After a tab switch or a restart, Cloud showed the "in progress" card, not the step the owner was on. | Go Online opens again at its step | Medium | fixed: opening Cloud goes straight back into the wizard; the paid plan is remembered |
| N9 | 16 | Approval | The owner was not told when the plan was approved unless the wizard was open. | A notification | Medium | fixed: a Windows notification (and an in-app message) on approval or rejection; a waiting request is checked every 2 minutes in the background |
| N10 | 16 | License Manager → Approve | The spinner turned for ever. Log: `HttpException: Unexpected response (unsolicited response without request)`: a kept-alive connection to Google broke and every later call waited with no limit. | Approve finishes in seconds, or says why | High | fixed: `ResilientClient` (time limit on every call, a read tried again on a broken connection, writes never resent), idle connections closed sooner |
| N11 | 16 | License Manager → Payment OK, approve | The paid plan started (Yearly, paid until 6 Dec 2027) but marking the request approved failed: `Firestore refused writing trial_requests/<uid> (400)`, an HTML "malformed request" page. The whole request, with its receipt picture, was written back; the owner's PC stayed on "waiting". | The request is marked approved; the PC moves on and gets the notification | High | fixed: only the decision fields are written (`DocStore.update`, a Firestore update mask, the picture is not sent again), and that write is tried once more if it fails (it is safe to repeat). Checked on live Firestore; tests in `trial_request_repository_test.dart`, `firestore_rest_test.dart`. Press Approve again: the plan is not credited twice |
| N12 | 18 | Settings → Cloud | On every visit the "Upgrade to Cloud" card showed for 1–3 seconds before the Cloud & Subscription panel: the card waited for an online check before it knew the PC was online. | The right panel at once | Medium | fixed: the stage is worked out from this PC first (no online check once connected), nothing is shown before it is known (tests in `upgrade_cloud_card_test.dart`) |
| N13 | 18 | Settings → License | The plan read "Offline" although the PC is on a paid Cloud plan. | The one-time license reads as Lifetime, and the Cloud plan shows next to it | Low | fixed: "Lifetime (works offline)" and a Cloud row ("Yearly · Paid until …") (test in `license_settings_view_test.dart`) |
| N14 | 17 | Dashboard | (Owner request) The sync state was only an icon in the sidebar. | Next to "Live: … Active Installments": the sync state, the last sync time and a Sync now button | Low | done: `SyncStatusChip` (tests in `sync_indicator_test.dart`) |
| N15 | 17 | After a restart, once online | Sync, the subscription and the phones were all refused (403) although the login had its workspace: Firebase on Windows handed back the token it had saved before the approval, and a token was only refreshed on 401. | Works at once after a restart | High | fixed: a refused call (403) gets a fresh token once and is sent again (`IdTokenClient`, tests in `id_token_client_test.dart`) |
| N16 | 16 | License Manager | Root of N10/N11: googleapis_auth passes each request on without a length, so dart:io sent even GETs chunked; Google's front end then answered a later call on the same connection with a 400 page, and the real answer came "unsolicited". | Every call answered | High | fixed: `FixedLengthClient` sends every request with its length (tests in `resilient_client_test.dart`) |
| N17 | 18 | App start, online | Log: "Cloud subscription not read: Not signed in". At start Firebase brings the saved login back a moment later; the subscription was read before it and tried again only 6 hours later. | Read at start | Low | fixed: cloud calls wait up to 10 s for the saved login (`CloudConnection.signedInUser`, test in `cloud_connection_login_wait_test.dart`) |
| N18 | 18 | Cloud & Subscription → Phones | (Owner request) The phones did not show how many the plan allows. | "used / limit" (0 / 1), and Pair a phone off with a reason when full | Low | done: the count next to Phones, red when full (test in `cloud_subscription_panel_test.dart`) |
| N19 | 18 | Cloud & Subscription | (Owner request) "Export data" wrote a JSON file nobody can import, next to the real backup. | One backup the owner can restore | Low | done: **Back up this PC** saves the Settings → Database backup and says how to restore it; Turn off Cloud now says the plan is not cancelled |
| N20 | audit | License Manager, cleanup | A receipt sent after the nightly scan, or Delete now with a receipt waiting, deleted the online copy. | Never deleted while a payment waits | High | fixed: the proof is checked before and after the delete is marked (tests in `billing_audit_test.dart`) |
| N21 | audit | License Manager | Two Approves of one paid request made two online showrooms; a late Reject undid an Accept; Mark paid pressed again after a log error added a second month; a plan edited after the payment changed the days credited. | One showroom, one decision, one credit, the terms the owner paid for | High | fixed: one guarded commit per request, version-checked decisions, payment and log in one commit with a payment id, plan history (tests in `billing_audit_test.dart`) |
| N22 | audit | Cloud | Sync stopped at 05:00 in Pakistan, not midnight; the first receipt picture was never removed; the phone limit followed the plan's name; after a delete the PC could not pay or go online again. | As the plan says | Medium | fixed: `syncUntil` at Pakistan midnight; picture removed after 30 days; phones copied into the subscription; the delete closes the request, the PC shows "Go Online again" (new `firebase/firestore.rules` to publish) |
| N3 | 21 | Pair a phone | The countdown did not move every second. | It counts down every second | Low | fixed: the countdown rebuilds every second (test in `pair_phone_view_test.dart`); confirm in the app (step 21) |
| N23 | 18 | Settings → Cloud, Pay / Renew | The PC's online showroom and login had been deleted (E-Motors). The panel said "You are offline" and showed Renew; Pay / Renew said "The plans could not be loaded". | Says the PC is signed out, offers Sign in again, no Renew or upgrades; Pay says to sign in first | Medium | fixed: `CloudStatusService.signedOut`, panel and Pay messages; Turn off Cloud does not remember an unconfirmed plan (tests in `cloud_status_service_test`, `cloud_subscription_panel_test`, `pay_controller_test`) |
| N24 | 15 | Go Online → Plan | After signing in, the plan step showed only the free trial, no Basic / Pro / Max. | The paid plans show too | Medium | fixed: the plans are read after sign in (test in `go_online_controller_test`) |
| N25 | 15, 19 | Go Online, Pay / Renew | (Owner request) After a payment was sent the page only had an hourglass line. | A done screen: a large tick, "Payment request sent", what happens next | Low | done: `CloudDoneCard` in both places (tests in `go_online_view_test`, `pay_view_test`) |
| N26 | 13, 19 | License Manager → Plans, Pay / Renew | (Owner request) JazzCash and EasyPaisa had no account title; the bank had one field for the number or IBAN; the details were plain lines. | Titles for JazzCash and EasyPaisa, a separate IBAN, the amount large and a Copy button per detail, bold step titles, logos of the ways to pay | Low | done (tests in `payment_proof_test`, `pay_view_test`, `plan_repository_test`, `plans_ui_test`) |
| N27 | 22 | Settings → Cloud after Turn off | (Owner request) A paid owner who turned Cloud off saw the Upgrade pitch again, and turning it on meant the whole setup (account form, upload and check). | The paid plan shown with its details, and only a sign-in to turn Cloud on | Medium | done: "Cloud is off" card, Welcome back sign-in with the email filled in, the upload check kept per workspace (tests in `upgrade_cloud_card_test`, `go_online_view_test`, `cloud_account_test`) |

Severity: **High** = wrong money or lost data, **Medium** = a feature does not work, **Low** = looks wrong or confusing text.
