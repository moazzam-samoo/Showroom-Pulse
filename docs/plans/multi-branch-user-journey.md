# Showroom Pulse: user ka safar (offline se multi-branch aur mobile tak)

Ye file ek naye showroom owner ki nazar se poora safar batati hai: pehle din offline Windows app se le kar kai branches aur mobile app tak.
Technical tafseel aur kaam ki tarteeb [multi-branch-sync-mobile.md](multi-branch-sync-mobile.md) me hai. Screens ke IDs [mobile-figma-ui-ux-prompt.md](../design/mobile-figma-ui-ux-prompt.md) se hain.

Misal: aap **"Ali Motors, Saddar"** ke owner hain.

> **Aaj kya bana hua hai:** sirf **Marhala 1 aur 2** (offline Windows app). Marhala 3 se aage sab plan hai. Har marhale ke saath likha hai ke wo kis release (R1–R5) me aayega.

| Marhala | Kya | Release |
|---|---|---|
| 1–2 | Offline Windows app: khareedna, setup, roz ka kaam | Aaj |
| 3 | Online jana (Go Online wizard) | R1 |
| 4 | Owner ka phone (pehle sirf dekhna) | R1 (dekhna), R3 (kaam) |
| 5 | Staff ko jodna | R2 (PC), R3 (phone) |
| 6 | Doosri branch | R2 |
| 7–9 | Multi-branch me roz ka kaam, transfer, mahine ka aakhir | R2 (PC), R3 (phone) |
| 10 | Jab kuch ghalat ho | R1–R4 |

---

## Marhala 1: Offline app khareedna aur pehla din (aaj)

**1. Khareedna**
- Owner aap se **Desktop Lifetime** khareedta hai: ek dafa ki payment, ek PC, ek branch.
- Aap installer dete hain aur PC activate karte hain.
  - Pehli launch par app **Unauthorized** screen par **PC ID** dikhati hai. Owner ye ID aap ko bhejta hai.
  - Aap **License Manager** me showroom banate hain (15 din ka trial ya plan). App internet se signed license utha kar khul jati hai; is ke baad license offline verify hota hai.
  - Purane PCs jo `allowed_devices` par chal rahe the, wo signed license milne tak usi par chalte hain.

**2. Install aur pehli launch**
1. Installer chalayein, app khulti hai, license check hota hai.
2. **Walkthrough** app ka taaruf karata hai.
3. Login `admin / admin123` se. Pehla kaam: **Settings me password badlein.**

**3. Setup (Settings)**
- Owner ka naam aur photo, showroom ka naam, pata, phone aur logo.
- Default markup aur late fee.
- Makers (Honda, Suzuki), horse power (CG125, CD70) aur model years ki lists.
- Tax chahiye to Taxes on karein, warna off rehne dein.

**4. Paisa daalna (Investment)**
- Capital daalein: Personal, Partnership, Other ya Loan pool me.
- Iske baghair stock nahi khareeda ja sakta, kyunke koi cheez available cash se zyada kharch nahi kar sakti.

**5. Stock lana**
1. **Procurement:** supplier banayein, phir batch me bikes daalein. Paisa pools se katta hai.
2. **Inventory:** har bike ki sale price set karein. Akeli bike, ya used bike bhi, yahin se add hoti hai.

## Marhala 2: Roz ka kaam, offline (aaj)

- **Sale:** New Sale → bike → customer → cash ya installment ka plan → witnesses → papers → invoice PDF.
- **Qisten:** Installments screen par EMI record karein. Statement PDF bhi yahin se.
- **Kharche:** Reports me expense add karein. Ye bhi cash ki had me rehta hai.
- **Hisaab:** Dashboard, Reports aur Investment me profit, cash aur baqaya qisten.
- **Backup:** Settings → Database → export, USB ya Google Drive par. App ke apne checkpoints bhi bante hain.

Internet sirf license ki pehli activation par chahiye. Custom feature bane to wo isi app me license se on hota hai. Cloud par jane ke baad custom feature local-only rehta hai, jab tak use alag se cloud-ready na banaya jaye.

---

## Marhala 3: Online jana (R1)

Owner sochta hai: "Main ghar par hoon, mujhe phone par showroom ka haal dekhna hai."

**Windows app → Settings → "Upgrade to Cloud" → Go Online** (screens W1, W2):

1. **Account:** naam, **email aur password**. Isi se cloud ka account (Firebase Auth) banta hai, yaani showroom ke cloud "locker" ki chaabi.
   - Phone number + OTP **nahi**, kyunke Firebase ka phone OTP Windows app me nahi chalta (sirf Android, iOS aur web par). Email/password Windows par test ho chuka hai (spike S3, Q7).
   - Email par verification **link** jata hai (OTP nahi; Firebase link free bhejta hai). Link click hote hi app khud agle qadam par chali jati hai. "Forgot password" bhi email se hota hai.
2. **Free trial:** "15 din free". Owner **Request free trial** dabata hai, app "Approval ka intezar" dikhati hai.
   - Developer License Manager me request dekh kar **Approve** karta hai: cloud par showroom ka **workspace** banta hai, aur owner ke account par likh diya jata hai: kaunsa showroom, kaunsi branch, role owner, aur ye PC branch PC hai. App khud agle qadam par chali jati hai.
   - **Reject** ho to wajah dikhti hai aur owner dobara bhej sakta hai.
3. **Payment (trial ke baad, Pay / Renew):** plan chunein (mahana, 6 mahine, saalana; qeemat **sirf Windows app** par), JazzCash, EasyPaisa ya bank transfer, **transaction ID zaroori**, raseed ki tasveer file se (optional). "Payment check ho rahi hai".
   - Tasveer Firestore me jati hai (`payment_proofs`), developer License Manager me **View receipt** se dekhta hai aur **Mark paid** karta hai. Faisle ke 30 din baad tasveer khud delete.
   - Cloud ke rules isi likhai se tay karte hain ke ye account sirf apne showroom ka data dekh sake. Is ke liye koi alag server nahi chahiye.
4. **Upload:**
   1. App pehle backup banati hai.
   2. Phir saara data cloud par jata hai.
   3. Phir **milan report** aati hai: stock ki ginti, baqaya qisten, har pool ka cash aur tax, upload se pehle aur baad. Sab barabar ho to owner **Approve** karta hai.
   4. Upload fail ho to local data waisa hi rehta hai, aur **Retry**.
5. **Connected:** mojooda data ab **"Main Branch" (Saddar)** hai, aur ye PC uska **primary PC** hai.

**PC par kya badla (screen W5):**
- Upar **sync ka icon** (✓ Synced) aur branch ka naam. Baaki screens wahi.
- Cloud account ka login (email/password) **ek hi dafa**. PC session yaad rakhta hai, restart ke baad bhi.
- Roz ka login wahi app ka login, ya staff ka **PIN** (W6).
- Internet chala jaye to PC **offline chalta rehta hai**. Entries jama hoti hain aur internet aate hi sync ho jati hain.

### Naya customer jo shuru se online leta hai

Is ke paas pehle se offline app nahi hai. Safar wahi hai, bas data khaali hai:

1. Aap installer dete hain. Pehli launch par **Unauthorized** screen aur **PC ID** aati hai. Ye jaan boojh kar hai: har naya PC pehle license leta hai.
2. Aap License Manager me showroom banate hain (trial ya plan). App khul jati hai.
3. Walkthrough, `admin` login, password badlein, Settings bharein.
4. **Settings → Upgrade to Cloud → Go Online:** email/password, plan, payment. Upload me data khaali hai, is liye milan report foran barabar aati hai. **Approve**.
5. Phone par sign in (Marhala 4).

**License aur cloud account do alag cheezein hain:**
- **License** = is PC par app chalane ki ijazat. PC ID se bandha hai.
- **Cloud account** (email/password) = showroom ke cloud data ki chaabi. Owner se bandha hai.

Naye PC par dono chahiye. **Proposal:** Unauthorized screen par "Cloud account hai? Sign in" ka button. Sign in karne par License Manager me "naye PC ki darkhwast" aa jaye, aur aap ek click me approve karein. Tab PC ID copy karke bhejna nahi padega.

## Marhala 4: Mobile app (R1: owner sirf dekhe, R3: kaam)

1. Wizard ki aakhri screen (W3) batati hai ke phone kaise jodna hai.
2. Phone par Play Store se app install karein, kholein aur **Sign in** dabayein (PC par QR aur 6 hindson ka code saath saath dikhte hain):
   - **Scan QR** (camera sirf isi waqt maanga jata hai) ya **code likhein**, ya apna cloud **email aur password** likhein.
   - App pehle se hai to seedha jud jati hai.
3. Phone par owner apna **password ek dafa** daalta hai.
4. **App lock** (10): PIN ya fingerprint.
5. **Home** (11): aaj ki sales, cash, aaj due qisten aur alerts.

**R1 me** owner ki app sirf dekhne ke liye hai: Home, Reports, Alerts, More, aur **sirf dekhne wali lists**: Inventory (har bike), Installments (har contract aur us ki payments), Customers (profile aur history) aur Investment (pools aur capital). Kuch add, edit ya qist lene ka button nahi. **R3 me** phone se sale, EMI wasooli aur stock ka kaam.

**Anjaan shakhs** Play Store se app install kare to use Welcome aur **Demo** (04) hi milta hai. Demo me nakli data hai aur kuch save nahi hota. Asal data tak koi rasta nahi. App me kahin qeemat ya "Buy" ka button nahi.

## Marhala 5: Staff ko jodna (R2/R3)

Windows → **Settings → Staff → Add staff:**
1. Naam, **role** aur **branch** chunein. Role: Manager, Salesman, Recovery Agent ya Accountant.
2. **PC ke liye:** staff ka 4–6 digit PIN. Shared PC par har banda apne PIN se kaam karta hai, aur audit log me naam usi ka aata hai.
3. **Phone ke liye:** PC par staff ka **6 digit code** (10 minute ke liye) dikhayein.
   1. Wo apne phone par app kholta hai aur PC par dikhne wala **6 digit code** likhta hai.
   2. Owner ke phone par **"Approve device?"** aata hai.
   3. Owner approve karta hai.
   4. Staff ke phone par sirf uske role ki screens khulti hain. Misal: recovery agent ko sirf uske assigned customers dikhte hain, bike ki cost nahi.

## Marhala 6: Doosri branch kholna (R2)

Owner Latifabad me nayi branch kholta hai.

1. **Windows → Settings → Branches → Add branch:** naam "Latifabad", code `LTF`, pata aur province.
2. **Subscription me branch ki ginti barhayein** (Cloud & Subscription, W4).
3. **Latifabad ka PC:**
   1. Windows app install karein.
   2. Owner account se login karein, ya Saddar wale PC par dikhne wala 6 digit code likhein.
   3. Chunein: **"Is PC ko Latifabad ka primary PC banayein"**.
4. **Data:** nayi branch khali shuru hoti hai. Agar Latifabad pehle se alag offline app chala rahi thi, to us ka database **usi branch me import** hota hai. Import ke review me duplicate engine numbers aur ek jaisi CNICs ka faisla hota hai.
5. **Paisa:** Latifabad ka cash box alag hai. Owner wahan capital daale, ya Saddar se **cash transfer** kare.
6. **Stock:** Latifabad apna batch khareede, ya Saddar se **stock transfer** mangwaye.

Ab phone aur PC par upar **branch ka dropdown** hai: Saddar, Latifabad ya **All branches**. All branches sirf dekhne ke liye hai. Entry ke liye branch chunni parti hai.

## Marhala 7: Multi-branch me roz ka din (R2 PC, R3 phone)

**Subah**
- Dono PCs khulte hain. Staff apne PIN se login karta hai.
- Owner phone par dekhta hai: kal ki sales, kis branch me kitna cash, aaj kitni qisten due.

**Din me**
- **Sale (PC):** har branch sirf apni bikes bechti hai, internet ke baghair bhi.
- **Sale (phone):** internet hai to sale foran post hoti hai: server, branch ke PC se us bike ka lock le leta hai. Internet nahi hai to **draft** banta hai, aur PC online aate hi khud post ho jata hai. Draft ki receipt par "Not final" likha hota hai.
- **Field me qist wasooli:**
  1. Recovery agent phone se EMI record karta hai, **internet ke baghair bhi**.
  2. Receipt WhatsApp par jati hai, jaise `SDR-M3-0042`, "pending sync" ke nishan ke saath.
  3. Internet aate hi payment post ho jati hai.
  4. Agent ke paas offline cash ki ek had hoti hai.
- **Customer doosri branch me aaye:**
  1. Saddar ka customer Latifabad aakar qist de.
  2. Latifabad ka staff **"Collect for Saddar"** chunta hai.
  3. Qist Saddar ke contract me lagti hai, cash Latifabad ke drawer me jata hai.
  4. Hisaab me likha jata hai: *Latifabad ne Saddar ko itne dene hain*.
- **Defaulter:** ek branch ka defaulter doosri branch me qiston par bike lene aaye to **warning**.
- **Bara discount:** salesman had se zyada discount de to owner ke phone par **approval**.

**Shaam (Day Close)**
- Har branch drawer ka cash gin kar likhti hai. App ka hisaab saath dikhta hai, aur farq ho to reason.
- Owner ko phone par report: "Latifabad: Rs 2,000 kam".

## Marhala 8: Stock transfer, Saddar se Latifabad (R2)

1. **Saddar → Transfer:** bike chunein, Latifabad chunein, **Dispatch**. Bike "In transit" ho jati hai aur kahin nahi bik sakti.
2. Bike pohnchti hai. **Latifabad → Receive** dabata hai aur engine/chassis number **likh** kar daalta hai. Match ho to bike ab Latifabad ki.
3. Hisaab me sirf likha jata hai: *Latifabad ne Saddar ko Rs 1,00,000 (cost) dene hain*. Koi cash nahi hilta, aur **company ka profit zero badalta hai**. Profit tab banta hai jab bike customer ko bikti hai.
4. Mahine ke aakhir me owner **"Settle dues"** karta hai: ya asal cash bhejta hai, ya doosre dues ke saath barabar karta hai.
5. **Cancel aur return:** dispatch se pehle cancel karne se kuch nahi banta. Dispatch ke baad sirf "Return", aur bike tab available hoti hai jab Saddar wapas receive kare.

## Marhala 9: Mahine ka aakhir (R2)

- **Reports:** branch-wise aur combined. Sales, profit, baqaya qiston ki aging (0–30, 31–60, 60+ din), aur tax.
- **Branches ke dues** settle karein.
- **Tax:** jama kiya tax "Record remittance" me likhein.
- **Audit log:** kisne kya badla, kab, aur kis device se.

## Marhala 10: Jab kuch ghalat ho

| Halat | Kya hota hai |
|---|---|
| **Internet band** | PCs aur agents ke phones kaam karte rehte hain. Internet aane par sab ek dafa sync, koi cheez do dafa nahi. Phone se bike ki sale draft banti hai. |
| **Koi cheez takra jaye** (draft wali bike beech me bik gayi, ya qist do dafa le li) | "Needs attention" me jati hai. Kuch khud overwrite nahi hota. Manager faisla karta hai. |
| **PC kharab ho jaye** | Owner naye PC ko primary banata hai, aur data cloud se aa jata hai. Purana PC block ho jata hai. Uski baad me aane wali entries manual review me jati hain. |
| **Phone kho jaye** | Owner device revoke karta hai. Phone ka data mit jata hai. |
| **Subscription khatam** | 14 din grace, sirf warning. Phir **PCs offline kaam karte rehte hain**, lekin sync, phone se kaam aur transfers ruk jate hain. Windows app se renew karein, aur sab pending sync ho jata hai. Data export hamesha available. |
| **Cloud chhodna** | Windows → "Turn off Cloud". PC ka poora data PC par rehta hai aur app offline chalti hai. Cloud ki copy 90 din rakh kar mita di jati hai. |
| **Purana backup restore** | Cloud se jude PC par restore = cloud se dobara download. Purana local backup sirf "Recovery mode" me khulta hai, taake purani sales dobara sync na hon. |

---

## Ek line me safar

**Offline Windows (aaj)** → Settings se **Go Online** (account, plan, payment, upload aur milan) → **owner ke phone par sign in** → **staff ko 6 digit code aur PIN** → **doosri branch aur uska PC** → roz ka kaam: PC aur phone, offline bhi, transfers, Day Close → mahine ke aakhir me reports, dues aur tax.
