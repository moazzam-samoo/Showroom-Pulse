# Manual test: sync keys (R0.2) aur publisher, 2026-12-04

Branch: `feature/multi-branch-sync`. Ye test sirf aaj ki tabdeeliyan check karta hai. Poori app ka manual test (steps 5–12) owner ne multi-branch kaam ke aakhir tak rok rakha hai.

**Kya badla jo user ko nazar nahi aata:** har record (bike, customer, contract, payment, witness, supplier, batch, sale, expense, investment, settings, tax) ko ek `uid` aur `branchId` mila. App ka dikhna aur chalna bilkul pehle jaisa hona chahiye.

**Publisher** abhi kisi button se nahi chalta. Wo Go Online ke saath judega. Abhi us ka sirf automatic test hota hai (aakhri hissa dekhein).

## Tayyari

1. Agar app pehle se khuli hai to band karein (tray se **Exit**).
2. VS Code ka terminal kholein, `D:\Tahir Showroom` mein:
   ```powershell
   git status          # branch: feature/multi-branch-sync
   flutter run -d windows
   ```
3. App khulni chahiye. License "Moazam's Motor" wala hi hai.

## Test 1: App pehle jaisi chalti hai

| # | Karein | Natija |
|---|---|---|
| 1.1 | App kholein, login karein | Dashboard khulta hai, koi error nahi |
| 1.2 | Inventory → **Add Bike** se ek bike daalein (engine `T1`, chassis `T1C`) | Bike list mein aati hai |
| 1.3 | Is bike ka rang Edit se badlein | Naya rang dikhta hai |
| 1.4 | Sales, Installments, Customers, Investment, Reports kholein | Sab pehle jaise khulte hain |

## Test 2: Backup mein `uid` nazar aata hai

| # | Karein | Natija |
|---|---|---|
| 2.1 | Settings → Database → **Export Data**, file Desktop par save karein | "Backup" file banti hai (`.showroompulse`) |
| 2.2 | File ki **copy** banayein aur copy ka naam `.zip` par khatam karein (misaal: `test.zip`) | Windows zip ki tarah kholta hai |
| 2.3 | Zip ke andar `data.json` ko Notepad mein kholein, Ctrl+F se `T1C` dhoondein | Us bike ke paas `"uid": "xxxxxxxx-xxxx-4xxx-…"` aur `"branchId": "…"` hai |
| 2.4 | Ctrl+F se `mainBranchUid` dhoondein | Ye wahi value hai jo bikes ka `branchId` hai |
| 2.5 | `users` wala hissa dekhein | Users ke paas `uid` **nahi** hai (users sync nahi hote) |

Bike `T1C` ka `uid` kahin likh lein.

## Test 3: Edit aur restore ke baad `uid` wahi rehta hai

| # | Karein | Natija |
|---|---|---|
| 3.1 | Bike `T1` ka rang dobara badlein, phir **Export Data** karein | Naye backup mein `T1C` ka `uid` wahi hai jo likha tha |
| 3.2 | Settings → Database → **Import Data**, pehla backup chunein | "Restore Complete", app restart hoti hai |
| 3.3 | Restart ke baad data dekhein | Bike `T1` purane rang mein wapas, baqi data sahi |
| 3.4 | Dobara **Export Data**, `data.json` mein `T1C` | `uid` ab bhi wahi |

## Test 4 (ikhtiyari): Purana data (aaj se pehle ka) `uid` pata hai

Ye wohi check hai jo maine aap ke purane database ki **copy** par automatic chalaya (sab rows ko alag `uid` mila, data salamat). Khud dekhna ho to:

1. App band karein.
2. `Documents` mein `ShowroomPulse` ka naam badal kar `ShowroomPulse_current` karein.
3. `ShowroomPulse_backup_2026-12-04` ki **copy** banayein (Ctrl+C, Ctrl+V) aur copy ka naam `ShowroomPulse` rakhein. Asal backup folder ko haath na lagayein.
4. `flutter run -d windows`. Purana data (purani bikes, customers) nazar aana chahiye.
5. **Export Data** karein aur `data.json` mein dekhein: har purani bike/customer ke paas `uid` hai.
6. App band karein. Copy wala `ShowroomPulse` folder delete karein aur `ShowroomPulse_current` ka naam wapas `ShowroomPulse` karein.
7. App kholein: aaj wala data wapas.

## Test 5: Checkpoint

| # | Karein | Natija |
|---|---|---|
| 5.1 | Settings → Database → **Reset Options → Restore from Checkpoint** | Checkpoint list aati hai (agar koi bana hai) |
| 5.2 | Ek checkpoint chunein, restart | Us din ka data wapas, app theek khulti hai |

Agar koi checkpoint list mein nahi hai to ye test chhod dein (checkpoint haftay mein ek dafa khud banta hai).

## Publisher (abhi sirf automatic test)

```powershell
cd "D:\Tahir Showroom"
flutter test test/features/sync          # cloud records + publisher (21 tests)
flutter test test/core/sync_key_test.dart  # uid aur repair (11 tests)
cd packages\showroom_sync; dart test     # publish aur sync package (32 tests)
```

Asli Firestore par (scratch jagah, khud saaf ho jati hai, license data ko nahi chhuti):

```powershell
cd "D:\Tahir Showroom\tools\sync_spike"
$env:SYNC_SPIKE_LIVE='1'; dart test
```

## Natije

| Test | Pass / Fail | Note |
|---|---|---|
| 1 | | |
| 2 | | |
| 3 | | |
| 4 | | |
| 5 | | |
