# Showroom Pulse Public Website & Policy Portal

Static website for Showroom Pulse, configured for **Firebase Hosting** in [firebase.hosting.json](../firebase.hosting.json). The private reviewer page uses Firebase Authentication and Firestore.

| Public path | Page source | App build / Play Console setting |
| --- | --- | --- |
| `/` | [Home](public/index.html) | Website landing page, Data Safety overview & support contact |
| `/privacy/` | [Privacy Policy](public/privacy/index.html) | `SHOWROOM_PRIVACY_URL` |
| `/account-deletion/` | [Account deletion](public/account-deletion/index.html) | `SHOWROOM_DELETION_URL` |
| `/review/` | [Reviewer pairing](public/review/index.html) | Private invitation used in Play Console Sign-in details |

## Preview locally

From the repo root:

```powershell
python -m http.server 8080 --bind 127.0.0.1 --directory website/public
```

Then open:
- `http://127.0.0.1:8080/`
- `http://127.0.0.1:8080/privacy/`
- `http://127.0.0.1:8080/account-deletion/`

## Deploy to Firebase Hosting

1. Log in to Firebase CLI if needed (`firebase login`).
2. From the repo root (`d:\Tahir Showroom`), deploy only Hosting:

```powershell
firebase deploy --config firebase.hosting.json --project showroom-management-syst-6a941 --only hosting
```

Live URLs on site `showroompulse` (project `showroom-management-syst-6a941`):
- Home: `https://showroompulse.web.app/`
- Privacy Policy (`SHOWROOM_PRIVACY_URL`): `https://showroompulse.web.app/privacy/`
- Account Deletion (`SHOWROOM_DELETION_URL`): `https://showroompulse.web.app/account-deletion/`

Support email (`moazzamsamoo819@gmail.com`) and the interactive deletion draft builder are configured in [policy-contact.js](public/policy-contact.js). After deploying, test both URLs in an incognito browser and use them in Play Console plus your signed Android release builds (`mobile-r1-release-checklist.md` checks **Y–Z**).

The reviewer page needs the Firestore reviewer pairing rules and a dedicated Firebase Auth account with the `reviewCoordinator` claim. Give the account only that custom claim. The private link carries its credential in the URL fragment. Store and share the full link only in the private Play Console instructions or the local operator account. The site deploy command above preserves the reviewer page's headers.
