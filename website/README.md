# Showroom Pulse Website, Admin and Policy Pages

The public site (`site/`, plain HTML and JS), the Website Admin (`admin/`, React and Vite, served at `/admin/`) and the shared design files (`shared/`) are built into `dist/`. Firebase Hosting serves `dist/` using [firebase.hosting.json](../firebase.hosting.json) (site `showroompulse`, project `showroom-management-syst-6a941`). The plan is [docs/plans/website-admin-windows-updates.md](../docs/plans/website-admin-windows-updates.md).

| Public path | Source | Notes |
| --- | --- | --- |
| `/` and the product pages | `site/` | Reads plans, prices, releases and page text from Firestore in production |
| `/privacy/` | `site/privacy/` | `SHOWROOM_PRIVACY_URL` in the app and Play Console |
| `/account-deletion/` | `site/account-deletion/` | `SHOWROOM_DELETION_URL` |
| `/review/` | `site/review/` | Private Play reviewer pairing, strict CSP (no inline styles or scripts) |
| `/admin/` | `admin/` | Website Admin, needs a login with the `websitePublisher` or `websiteEditor` claim |

`public/` is the old policy portal. It is no longer deployed and is kept for reference only.

## Builds

```powershell
cd website
npm install; npm --prefix admin install
npm run build:preview   # sample data: site/js/fixtures.js and the admin mock store
npm run build           # production: live Firebase data; fails if any sample data is left
npm test                # preview build + Playwright (site and admin)
npm run test:admin      # admin unit tests
```

Rules and admin tests on the emulators (needs Java, `JAVA_HOME` = Android Studio `jbr`):

```powershell
cd firebase/rules_test
npm test                # Firestore rules, including the website rules
npm run test:admin      # admin live data layer against the Firestore + Auth emulators
```

## Test on real data from this PC (and a phone on the same Wi-Fi)

```powershell
cd website
npm run build                                   # live Firebase data
$env:SERVE='dist'; $env:HOST='0.0.0.0'; node scripts/dev-site.mjs
```

Open `http://<PC IP>:4173/` and `/admin/`. The server asks the live site for `/__/firebase/init.json`. Everything you do here changes the live data, just like the real site.

## Before going live (Phase 3.6, owner checks first)

Nothing below has been run yet. Each step changes the live project, so run it only after your own check.

1. **Website Admin login.** Give your admin login the publisher role (a login used by a showroom owner is refused):
   ```powershell
   cd tools/license_admin
   dart run bin/license_admin.dart website-admin --email <admin login> --role publisher [--create]
   ```
2. **Rules.** Publish `firebase/firestore.rules` (Firebase console → Firestore → Rules, or `firebase deploy --config firebase.hosting.json --only firestore:rules`). The website and admin need the new rules; the app's rules are unchanged.
3. **Preview channel** (a private URL, the live site is not touched):
   ```powershell
   cd website; npm run build; cd ..
   firebase hosting:channel:deploy check --config firebase.hosting.json --project showroom-management-syst-6a941 --expires 7d
   ```
   Check on the preview URL: Home, Plans (prices from the License Manager), Releases and Download (only a published release), Contact (a request appears in the admin's Support inbox), `/privacy/`, `/account-deletion/`, `/review/` and `/admin/` sign in.
4. **Production**, only after the preview is approved:
   ```powershell
   firebase deploy --config firebase.hosting.json --project showroom-management-syst-6a941 --only hosting
   ```
   Then open `https://showroompulse.web.app/privacy/` and `/account-deletion/` in a private window. The Play Console links must still work.

## Releasing a Windows version

1. Raise `version:` in `pubspec.yaml` and `AppVersion` in `installer/setup.iss` to the same `x.y.z`, build the app and the installer (Inno Setup writes `C:\InnoSetup\Output\ShowroomPulse_Setup_vx.y.z.exe`).
2. One time only: `dart run bin/license_admin.dart update-keygen` (in `tools/license_admin`). This saves `%USERPROFILE%\.showroom_pulse\update_signing.key`. Back it up with the license key. It is a separate key from the license key.
3. Dry run (shows the hash, URL and signature, and uploads nothing):
   ```powershell
   dart run bin/license_admin.dart release --setup C:\InnoSetup\Output\ShowroomPulse_Setup_vx.y.z.exe [--min-build n]
   ```
4. With `--publish`, the setup goes to GitHub Releases in `moazzam-samoo/Showroom-Pulse-Releases`. It is downloaded back and compared byte for byte, and only then written to `windows_release_artifacts/vx.y.z-b<build>` as verified. The token comes from `GITHUB_TOKEN` or from git's saved github.com login.
5. In the Website Admin, open Releases, write the notes for that installer and publish it. Download and Releases show it.

Support email and the deletion draft builder are configured in `site/` (privacy and account-deletion pages). The reviewer page needs a dedicated Firebase Auth account that has only the `reviewCoordinator` claim. Share its private link only in the Play Console instructions.
