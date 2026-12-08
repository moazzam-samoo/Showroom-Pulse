# Showroom Pulse · New Client Manual Test

Fresh Windows install se start karein. Pehle client 15 din ki Windows permission le aur offline poora showroom chalaye. Phir isi showroom ko Cloud par le jayein, 6 Months plan ka payment verify karwayein aur Android pairing, sync aur phone limits test karein.

## 0 · Tayyar ho jayein

- **Client tester** Windows aur Android app chalaye. **Showroom Pulse Admin tester** license issue kare, payment check kare aur plan limits verify kare.
- Alag test PC ya Windows profile, showroom **Pulse Test Motors**, test email inbox, sample documents aur test payment proof ready rakhein. Live client ka data, real CNIC aur real payment testing ke liye use na karein.
- Result ke saath date, Windows/Android build, phone model, showroom, Windows license end date, Cloud plan category, end date aur phone limit note karein. Har step ko **Pass**, **Fail** ya **Pending** mark karein.
- Windows ki **15-day signed license** aur **Cloud trial** alag hain. Windows license local app kholti hai. Cloud plan online copy aur phone access deta hai. 6 Months payment ke baad Cloud expiry verify karein aur Windows license ki validity alag check karein.

## 1 · Fresh Windows install aur offline access

| ID | Client ya Admin kya kare | Pass result |
| --- | --- | --- |
| W01 | Windows setup install karein, fresh app open karein aur license screen se PC ID copy kar ke Admin ko dein. | Bina authorization business records enter karne ka access na mile. PC ID copy ho. |
| W02 | Admin → **Showrooms → New showroom**, test showroom aur same PC ID daalein. **15 days (trial)** select kar ke save karein. End date note karein. | Signed license sahi showroom aur PC ke liye issue ho. |
| W03 | Online **Retry** karein. Agar Admin ne signed file ya code diya hai to available import/code option use karein. Invalid code bhi try karein. | Valid license app khole. Invalid code clear error de. License end date Admin se match kare. |
| W04 | Internet off karein, app normal exit ke baad dobara open karein. | Stored license se app offline chale. |
| W05 | Walkthrough complete karein. Fresh install mein **admin / admin123** se login karein, Settings se test password badlein, logout karein aur old/new password check karein. | Dashboard khaali aaye. Old password reject aur new password accept ho. |
| W06 | Settings mein showroom/owner name, sample logo, phone, address, theme, date and currency format, default markup, expense categories aur bike lists update karein. Reopen karein. | Settings save rahen. Header, forms aur invoices correct values use karein. |
| W07 | Expiry, grace aur read-only check disposable test license par alag run karein. | Read-only mein view/export chale aur write actions block hon. Main fixture ke liye valid Windows license wapas confirm karein. |

## 2 · Investment, procurement aur 10 bikes

1. **Investment** mein is order mein Personal Rs 600,000, Partnership Rs 400,000, Other Rs 300,000 aur Loan Rs 200,000 add karein. History, pool detail, search/date filter check karein. Expected available cash **Rs 1,500,000**.
2. Zero/negative input aur available cash se zyada withdrawal try karein. Valid withdrawal test alag offline backup par karein, phir cash Rs 1,500,000 wale baseline ko restore karein.
3. **Procurement** mein Supplier A aur Supplier B banayein. Name, sample contact, optional identifying information, profile/bill attachment, edit, supplier detail aur history check karein. Duplicate identifier validation available ho to test karein.
4. **Add Stock** se Supplier A ka batch B01–B04 aur Supplier B ka batch B05–B07 ek ek kar ke save karein. Cost **Rs 100,000 per bike**. Batch totals Rs 400,000 aur Rs 300,000. Bill open karein, B07 ka color edit kar ke verify karein. Batch se row remove ka case offline test backup par perform karein aur restore ke baad batch counts verify karein.
5. Inventory single add se B08–B10 add karein. Funding option select karein taake cost ledger mein aaye. Used bikes par sample seller/paper details fill karein.

| Bike | Model | Condition | Color / year | Entry | Cash asking price |
| --- | --- | --- | --- | --- | ---: |
| B01 | Honda CD70 | New | Red / 2026 | Batch A | 120,000 |
| B02 | Honda CG125 | New | Black / 2026 | Batch A | 125,000 |
| B03 | Honda CD70 | New | Blue / 2026 | Batch A | 130,000 |
| B04 | Honda CG125 | New | Red / 2026 | Batch A | 120,000 |
| B05 | Suzuki GD110S | New | Black / 2026 | Batch B | 120,000 |
| B06 | Suzuki GD110S | New | Red / 2026 | Batch B | 120,000 |
| B07 | United US70 | New | Blue / 2025 | Batch B | 118,000 |
| B08 | United US70 | New | Black / 2025 | Single add | 119,000 |
| B09 | Honda CD70 | Used | Red / 2024 | Single add | 112,000 |
| B10 | Honda CG125 | Used | Black / 2024 | Single add | 115,000 |

6. Har bike ka unique test engine aur chassis number rakhein, jaise **PT-ENG-01** aur **PT-CH-01**. Duplicate se extra bike save try karein. Count 10 hi rehna chahiye. Agar form special format mangta hai to accepted test numbers note karein.
7. Inventory mein batch bikes ki asking prices set karein. Pehle price missing wali bike ka sale validation dekhein. Price/condition/color/papers filters, maker/model, engine/chassis search aur details open karein. Filters clear kar ke 10 bikes dekhein.
8. B07 par dealer papers pending aur past promised date set karein. B08 par papers received mark karein. Overdue indication aur difference check karein. Purchase price raise karte waqt available cash se zyada amount reject hona chahiye.
9. **Baseline:** 10 available bikes, stock cost **Rs 1,000,000** aur available cash **Rs 500,000**. Personal aur Partnership pools se funding allocation check karein.

## 3 · Six sales · 3 cash aur 3 installment

Har sale alag **Test Buyer 01–06** se karein. Valid unique dummy identifiers use karein aur sab sales/payments ek business month mein rakhein. Discounts aur late fees baseline mein zero rakhein.

**Tax fixture.** Settings → Financial → Taxes mein **Apply Taxes** check karein. Sirf test ke liye non-federal **Test Sales Tax**, 18%, **Add Tax on Top**, cash aur installment dono applicable. Federal template test ke waqt active ho to disable karein. Neeche har sale ke hisaab se toggle on/off karein. Federal STRN/verified taxable value ka test alag configuration mein karein.

| Sale | Bike | Sale details | Tax / receive |
| --- | --- | --- | --- |
| S01 | B01 | Cash Rs 120,000 | Tax off, receive 120,000 |
| S02 | B02 | Cash Rs 125,000 | Tax off, receive 125,000 |
| S03 | B03 | Cash Rs 130,000 | Tax on, tax 23,400, receive 153,400 |
| S04 | B04 | Cash base 120,000 + fixed markup 24,000, total 144,000, down 24,000, 6 months | Tax off, EMI 20,000, remaining 120,000 |
| S05 | B05 | Cash base 120,000 + fixed markup 30,000, total 150,000, down 30,000, 6 months | Tax on, cash base par tax 21,600, upfront 51,600, EMI 20,000, remaining 120,000 |
| S06 | B06 | Cash base 120,000 + fixed markup 30,000, total 150,000, down 30,000, 6 months | Tax off, EMI 20,000, remaining 120,000 |

1. **Sales → New Sale** se bike aur customer select karein. Required fields, optional customer/witness warning, paper promise aur payment summary review karein. Installment ke liye sample witnesses aur due schedule verify karein. Ek invalid amount/plan try karein. Validation par koi record save na ho.
2. Har sale **Complete Sale** se ek dafa save karein. Sales, Inventory aur Customers mein record verify karein. Already sold bike select/submit dobara try karein. Stock ya cash double count na ho.
3. S02 par customer papers pending se delivered karein. Sales search, date filter, cash/installment filter, papers filter aur detail dialog check karein.
4. S01, S03, S05 ki invoice PDF open/save karein. Header, bike maker/model, customer, total, tax aur installment figures match karein. Tax rule edit karke old receipt dekhein. Original amounts persist hon. Agli taxable sale se pehle rule 18% restore karein.
5. **Undo test via offline backup.** B07 par temporary seventh sale karein. Undo confirmation, password aur taxed sale reason check karein. Bike available ho, ledger reverse ho aur tax cancellation history mile. Baseline restore kar ke 6 permanent sales wapas verify karein.

## 4 · Installments, Customers, Reports aur Backup

| ID | Action | Pass result |
| --- | --- | --- |
| W08 | S04 par Rs 10,000 partial payment, phir Rs 10,000 aur record karein. | Balance 110,000 phir 100,000. Combined 20,000 se ek EMI cover ho. |
| W09 | S05 par Rs 20,000 record karein. | Balance 100,000. Tax upfront entry EMI balance ko affect na kare. |
| W10 | S06 ka Rs 120,000 remaining full payment ya paid completion se close karein. | Completed, total paid 150,000 aur remaining 0. Cash ek dafa post ho. |
| W11 | Zero, negative aur overpayment try karein. Active/completed, due-soon aur overdue filters check karein. | Invalid payments reject. Due dates aur status schedule se match. |
| W12 | Contract detail, linked bike/customer, timeline, individual aur bulk statement PDF agar available ho. | PDF aur screen ke paid/remaining figures same. |
| W13 | Scratch backup par Apply Discount aur admin waived completion test karein. Phir baseline restore. | Discount right balance kare. Waiver cash collection ki tarah count na ho. |
| W14 | Customers search, profile edit, bike links, invoice history, customer PDF/ZIP aur sample documents. Unused dummy customer delete karein. History delete sirf scratch backup par test karein. | Sahi history aaye. Cancel se data change na ho. Delete ka guard ya cascade expected ho. |
| W15 | Reports → Expenses mein sample Rs 4,000 add, phir Rs 5,000 edit. Extra scratch expense add/delete aur over-cash check karein. | Final expense Rs 5,000. Available cash sahi adjust ho. |
| W16 | Reports → Tax mein receipt list, dates, CSV agar available ho, aur Rs 10,000 remittance enter karein. | Tax collected 45,000, remitted 10,000 aur closing liability 35,000. |
| W17 | Reports mein same month select kar ke maker profit, stock distribution, trends aur expense/PDF export check karein. | Fixture figures match. Active EMI cash aur completed-sale profit alag views ke hisaab se dikhein. |
| W18 | Dashboard KPIs, detail popups, quick actions, papers alerts, upcoming installments aur recent activity. | Counts aur links correct. Report totals correct period se compare hon. |
| W19 | Settings → Database se backup export, invalid backup, cancel, restore/restart aur checkpoint actions test karein. Tray show/hide, normal exit aur logout/login bhi check karein. | Restore ke baad counts, customer links aur figures match. Backup aur export files chosen folder se open hon. |

### Windows baseline freeze karein

| Figure | Expected |
| --- | ---: |
| Total bikes / available | 10 / 4 |
| Sales / cash / installments | 6 / 3 / 3 |
| Open / completed installment contracts | 2 / 1 |
| Outstanding installment balance | Rs 200,000 |
| Available bikes ki purchase cost | Rs 400,000 |
| Sales aur collections received excluding tax | Rs 619,000 |
| Expense | Rs 5,000 |
| Available business cash | Rs 1,114,000 |
| Reports gross profit from cash sales aur paid completed contract | Rs 125,000 |
| Reports net profit after expenses | Rs 120,000 |
| Tax collected / remitted / liability | Rs 45,000 / Rs 10,000 / Rs 35,000 |

Figures fixture mein temporary transactions restore karne par apply hain. Pooled cash, received cash aur sales order value ko apne correct PC view se compare karein. Go Online se pehle full test backup aur baseline numbers save karein.

## 5 · Go Online aur 6 Months payment

| ID | Action | Pass result |
| --- | --- | --- |
| C01 | Admin → Plans mein active Basic/Pro/Max category ki **6 Months** price, duration, phone limit aur test payment method note karein. | PC par wahi catalog values nazar aayen. Test ke liye shared production plan edit na karein. |
| C02 | Windows online karein. **Settings → Cloud → Go Online**. Client test email se signup aur email link verify karein. | Verified account sahi showroom aur PC ke saath continue kare. |
| C03 | 6 Months paid plan select karein. Agar optional Cloud free trial bhi test karna hai to trial request approve karne ke baad **Pay / Renew** mein 6 Months choose karein. | Selected plan aur period clear hon. PC offline permission ki date apne license section mein alag rahe. |
| C04 | Shown price/account details confirm karein. Sirf approved test channel mein TID aur dummy receipt send karein. Receipt pending screen aur PC status check karein. | Proof review tak plan paid show na ho. Correct showroom ka proof Admin tak aaye. |
| C05 | Admin → Online mein matching initial paid request par **Payment OK, approve**, ya existing workspace mein **Payments to check → Mark paid/Accept** use karein. Agar reject/retry test karna ho to disposable test proof ke saath karein. | Rejection reason PC par dikhe. Correct approval ek hi payment record aur ek hi period extend kare. |
| C06 | **Your plan** mein category, 6 Months, paid-until, status aur slots compare karein. Reopen/refresh repeat karein. | PC aur Admin same values dikhayen. Payment dobara apply na ho. |
| C07 | First upload se pehle automatic backup check karein. PC/Cloud comparison mein stock, outstanding installments, available cash by pool aur tax due match kar ke approve karein. | Totals match hon. Mismatch ki surat mein approval pending chhor kar difference note karein. |
| C08 | Synced chip confirm. B07 asking price edit karein aur sync dekhein. Internet off kar ke another test edit, reconnect aur refresh. Export data/Back up this PC bhi check karein. | Updates duplicate ke baghair publish hon. Backup/export actual file ho. |
| C09 | Main run ke baad disposable workspace mein **Pay / Renew** ka renewal test. Plan/period change ka preview, rejected proof, resubmission aur paid-until check karein. | Renewal/upgrade ka shown amount aur effective dates Admin record se match karen. |
| C10 | Alag short-lived test subscription par expiry, grace aur unpaid trial cleanup ka case Admin ke saath check karein. Receipt pending wala case bhi dekhein. | Cloud access/sync status configured dates ke mutabiq badle. Pending receipt protected rahe. Local Windows records apni PC license ke under accessible rahen. |

## 6 · Android pairing, device restriction aur mobile screens

| ID | Action | Pass result |
| --- | --- | --- |
| M01 | Fresh app airplane mode mein launch. Welcome, About Us, Privacy aur View Demo check. | Offline Demo chale. Live test showroom ka data Demo mein na aaye. |
| M02 | PC Settings → Cloud → **Pair a phone**. Android **Enter Pairing Code → Scan QR**, permission allow, PC **Allow**, phone par PIN set. | Sahi showroom aur phone name. Linked count ek barhe. |
| M03 | PIN wrong/correct, app restart. Typed code secondary test. Wrong, expired, used aur denied code alag try karein. | Valid fresh approval hi access de. Wrong PIN ya blocked pairing ka correct feedback aaye. |
| M04 | Allowed phone count **N** note karein. N test devices pair hon to N+1 try karein. One-phone plan mein A ke baad B try karein. | Doosra handset full plan par extra slot na le. |
| M05 | Full plan par same Phone A uninstall/reinstall with same signing key, pair aur approve. | Recognized handset purani entry replace kare. Count N hi rahe. Legacy entry without device match ko ek baar revoke karna par sakta hai. |
| M06 | Windows se A revoke karein, A online refresh/reopen kare. Free slot se B pair karein. | A access/cache clear. B freed slot mein aaye. |
| M07 | Phone B par Account & Privacy → **Remove this phone**. Wrong PIN phir correct PIN. | Wrong PIN reject. Correct PIN se local access clear aur slot release. |
| M08 | Active paired phone par airplane mode. Home, Stock, Customers aur Installments open karein. Test PC par price update aur one payment, reconnect mobile. | Last complete copy offline visible. New data online sahi update aur figures no duplicates. |
| M09 | Windows Cloud off karein, mobile refresh. Windows Cloud dobara on karein. | Local PC records stay available. Mobile status aur resumed data correct ho. |
| M10 | Disposable test workspace mein restore ke baad sync prompt par **Not now**. Hold dekhein, phir **Send restored data online**. | Hold ke dauran cloud snapshot stay. Explicit send ke baad restored data match. |

- **Home:** sales, cash, stock aur upcoming EMIs PC se compare. Drag/replace four KPI cards, detail sheet aur restart persistence.
- **Stock / Installments / Customers:** filters, search, card detail, balance, payment schedule, masked CNIC aur Call dialer. Cash sale ya payment Windows par karke phone sync verify karein.
- **Investment / Reports:** four pools, same period sales/profit/expenses, outstanding EMIs, stock valuation aur tax compare karein.
- **Alerts / Settings:** due alert correct contract khole, read state persists. Reminder permission deny/allow aur due morning delivery, phir toggle off. Cloud plan/expiry/device usage PC wali values hon.
- **PDFs:** Stock, Contract, Customer, Investment aur Reports ki chaar sections. Preview, figures, As of, Downloads Save/Open, Share aur cancel. Multi-page document bhi test karein.
- **Privacy:** public links browser mein kholein. Cached PDF clear karein aur Downloads mein saved PDF reopen karein. Account deletion sirf disposable workspace mein last par Admin se run karwayein. Cloud account/copy aur phone access remove hon, local Windows data aur test backup accessible hon.

## 7 · Result aur handover

| Step ID | Pass / Fail / Pending | Expected result | Actual result / screenshot reference |
| --- | --- | --- | --- |
| | | | |
| | | | |
| | | | |

Handover mein Windows license status, 10 bike IDs, 6 sale IDs, 6 Months paid-until date, baseline totals aur pairing mein active vs allowed phones note karein. Final APK/device aur release details ke liye [Mobile A–Z checklist](mobile-r1-release-checklist.md) use karein.
