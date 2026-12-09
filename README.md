<div align="center">
  <img src="assets/app_logo.jpeg" alt="Showroom Pulse Logo" width="200" style="border-radius:20px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);"/>
  <br/>
  <h1>🏍️ Showroom Pulse ERP</h1>
  <img src="https://img.shields.io/badge/Windows-v1.0.8-blue?style=for-the-badge&logo=windows" alt="Windows v1.0.8" />
  <img src="https://img.shields.io/badge/Android-v1.0.0-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Android v1.0.0" />
  <img src="https://img.shields.io/badge/Cloud-Firebase-FFCA28?style=for-the-badge&logo=firebase&logoColor=black" alt="Firebase Cloud" />
  <p>Inventory, Sales & Installment Management for Motorcycle Showrooms, on the PC and on your phone</p>
  <p>
    🌐 <a href="https://showroompulse.web.app/"><b>showroompulse.web.app</b></a>
  </p>
</div>

<p align="center">
  <a href="#-overview">Overview</a> •
  <a href="#-platforms">Platforms</a> •
  <a href="#-key-features">Features</a> •
  <a href="#-tech-stack">Tech Stack</a> •
  <a href="#-screenshots">Screenshots</a> •
  <a href="#-installation">Installation</a> •
  <a href="#-testing">Testing</a> •
  <a href="#-links">Links</a>
</p>

<p align="center">
  <img src="https://skillicons.dev/icons?i=flutter,dart,cpp,windows,androidstudio,firebase" alt="Tech Stack" />
</p>

---

## 📌 Overview

**Showroom Pulse** is a complete business system for Pakistani motorcycle showrooms. The **Windows desktop app** runs the whole showroom offline on a fast local database: buying stock from dealers, selling bikes for cash or on installments, collecting EMIs, tracking capital and profit, and printing invoices and reports.

With **Showroom Pulse Cloud**, the owner can switch the showroom online. The PC keeps working offline as before and sends its records to the cloud, and the **Android companion app** shows sales, stock, installments and capital on the owner's phone from anywhere.

## 📱 Platforms

| Platform | What it does | Version |
|----------|--------------|---------|
| 🖥️ **Windows App** | The main app. Runs the showroom fully offline: stock, sales, installments, customers, capital, reports, sales tax, backups. Updates itself from inside the app. | `1.0.8` |
| 📱 **Android App** | Owner's companion app. Pair it with the PC by QR code and see the showroom live: home KPIs, alerts, reports, stock, sales, installments, customers, capital. Read only. | `1.0.0` |
| ☁️ **Showroom Pulse Cloud** | Optional. Firebase sync from the PC, with a free trial and Basic / Pro / Max plans (monthly, 6 months, yearly). | — |
| 🌐 **Website** | Features, plans and prices, Windows download and release notes, free trial and license requests, help, privacy and account deletion: [showroompulse.web.app](https://showroompulse.web.app/). Run from its own Website Admin. | — |
| 🛠️ **Showroom Pulse Admin** | Developer-only Windows app (License Manager): client licenses, trial and Lifetime requests, Cloud plans, payments ledger. Never given to showrooms. | `1.1.0` |

## ✨ Key Features

### 🖥️ Windows App
- 📦 **Smart Inventory**: Track new and used bikes by Engine and Chassis number, with dealer and customer paper tracking and promised dates.
- 🚚 **Procurement**: Suppliers and purchase batches with bill pictures, funded from your capital pools.
- 💰 **Cash & Installment Sales**: A step-by-step sale with customer, witnesses, CNIC pictures and payment plan, saved in one safe transaction.
- 💳 **Installment Tracking**: Automatic EMI plans, due dates, overdue alerts, discounts, payment timeline and statements in PDF.
- 👥 **Customers**: Full profile and history of every bike, sale and payment, with PDF/ZIP export.
- 🏦 **Investment & Capital**: Personal, Partnership, Other and Loan pools. Every purchase and expense is checked against available cash; profit is counted with cost recovery.
- 📊 **Reports & Analytics**: Profit by model, monthly and yearly trends, expense tracker and PDF export.
- 🧾 **Sales Tax**: Optional tax receipts with their own series, tax liability and remittances (password protected).
- 🔔 **Notifications**: Windows toasts for due and overdue installments and pending papers.
- 💾 **Backup & Restore**: `.showroompulse` backups, weekly automatic checkpoints and one-click roll back.
- 🌙 **Modern UI**: Light and Dark mode, colour skins, guided walkthrough for new users.
- ⬆️ **In-app Updates**: The app checks for new versions, downloads a signed installer, checks its SHA-256, makes a backup of your data and installs the update with one click (Dashboard → *Update available*, or Settings → Updates).
- 🔑 **Licenses**: A free 15-day trial and a Lifetime license, requested from the website with the PC ID filled in. An expired license opens the app read only; your data is never locked away.

### 🌐 Website
- 🏠 **Product pages**: Home, Features, Plans & Editions (live prices), About, Help Center and Terms.
- ⬇️ **Download**: The latest Windows installer and the release notes of every version (Windows Releases).
- 🎁 **Free Trial & License Requests**: Start a free 15-day trial, extend it or buy Lifetime; the request reaches the developer's License Manager.
- 📞 **Contact**: A request form and a WhatsApp message button.
- ✍️ **Website Admin** (`/admin/`): Edit page text, plans and prices, and publish Windows releases with their notes.

### ☁️ Cloud & 📱 Android App
- 🔄 **Live Sync**: The PC publishes only what changed, a few seconds after each change; it keeps working when the internet is off.
- 🔗 **Pair a Phone**: A one-time QR / 6-digit code. The owner allows or denies each phone and can revoke it any time.
- 📈 **Owner Dashboard on the Phone**: Today's sales, upcoming and overdue installments, stock, customers, capital pools and reports.
- 🔒 **Privacy First**: Phone numbers and CNICs are masked on the phone; CNIC pictures and agreements stay on the PC.
- 🧪 **Demo Mode**: Try the phone app with sample data, no account needed.

---

## 🛠 Tech Stack

| Technology | Purpose |
|------------|---------|
| <img src="https://upload.wikimedia.org/wikipedia/commons/1/17/Google-flutter-logo.png" width="20"/> **Flutter** | UI framework for the Windows and Android apps |
| <img src="https://upload.wikimedia.org/wikipedia/commons/thumb/7/7e/Dart-logo.png/600px-Dart-logo.png" width="20"/> **Dart** | Business logic, shared packages and developer tools |
| <img src="https://upload.wikimedia.org/wikipedia/commons/1/18/ISO_C%2B%2B_Logo.svg" width="20"/> **C++** | Native Windows integration (window manager, tray, single instance) |
| 🗄️ **Isar (community)** | Fast offline NoSQL database on the PC |
| 🔥 **Firebase** | Authentication, Firestore (cloud records) and Hosting (website) |
| ⚡ **GetX** | State management, dependency injection and routing |
| 📊 **FL Chart** | Charts and graphical metrics |
| 🖨️ **pdf / printing** | Invoices, statements and reports |
| 🔏 **Ed25519** | Signed, offline-verifiable licenses |

### 📂 Repository Layout

| Folder | Contents |
|--------|----------|
| `lib/` | Windows app |
| `mobile/` | Android companion app |
| `packages/` | Shared Dart packages: business rules, licenses, sync, Firestore REST |
| `tools/` | Developer tools: License Admin CLI and License Manager (never shipped) |
| `firebase/` | Firestore security rules and their emulator tests |
| `website/` | Public website, Website Admin and policy pages ([website/README.md](website/README.md)) |
| `installer/` | Inno Setup scripts: `setup.iss` (Windows app) and `license_manager_setup.iss` (Showroom Pulse Admin) |
| `docs/` | Architecture, plans, audits and testing guides ([index](docs/README.md)) |

---

## 📸 Screenshots

### 🖥️ Windows App

#### Executive Dashboard
> *Real-time KPI metrics, graphical asset tracking, and recent transactions.*
<p align="center">
  <img src="assets/screenshots/Dashboard.png" alt="Dashboard View" width="800" style="border-radius:12px"/>
</p>

#### Inventory Management
> *Track engine/chassis numbers, filter models, and monitor available units.*
<p align="center">
  <img src="assets/screenshots/inventory.png" alt="Inventory View" width="800" style="border-radius:12px"/>
</p>

#### Installment Contracts
> *Multi-month contracts, payment timeline and EMI ledgers.*
<p align="center">
  <img src="assets/screenshots/installments.png" alt="Installments View" width="800" style="border-radius:12px"/>
</p>

#### Reporting & Analytics
> *Filterable reports tracking revenue vs. expenses to measure net profit.*
<p align="center">
  <img src="assets/screenshots/reports.png" alt="Reports View" width="800" style="border-radius:12px"/>
</p>

### 📱 Android App

> *Pair the phone with your PC and see the showroom from anywhere.*
<p align="center">
  <img src="assets/screenshots/mobile/welcome.jpg" alt="Welcome" width="200" style="border-radius:12px"/>
  &nbsp;
  <img src="assets/screenshots/mobile/customer.jpg" alt="Customer Profile" width="200" style="border-radius:12px"/>
  &nbsp;
  <img src="assets/screenshots/mobile/investment.jpg" alt="Investment & Capital" width="200" style="border-radius:12px"/>
  &nbsp;
  <img src="assets/screenshots/mobile/settings.jpg" alt="Settings & Cloud Plan" width="200" style="border-radius:12px"/>
</p>
<p align="center">
  <sub><b>Welcome</b> &nbsp;•&nbsp; <b>Customer Profile</b> &nbsp;•&nbsp; <b>Investment & Capital</b> &nbsp;•&nbsp; <b>Settings & Cloud Plan</b></sub>
</p>

*(Note: Screenshots use test data. Real customer data is masked or hidden.)*

---

## 🚀 Installation

### Requirements

1. **Flutter SDK**: `>=3.2.0 <4.0.0`
2. **Visual Studio 2022** with *Desktop development with C++* (Windows app)
3. **Android Studio** with the Android SDK (Android app)

### Running the Windows App

```bash
# Clone the repository
git clone https://github.com/moazzam-samoo/Showroom-Pulse.git
cd Showroom-Pulse

# Install packages
flutter pub get

# Generate the Isar database code (after any model change too)
dart run build_runner build --delete-conflicting-outputs

# Run on Windows
flutter run -d windows
```

On an empty database the app creates the user **admin / admin123**. Change it from Settings after the first login.

### Running the Android App

```bash
cd mobile
flutter pub get
flutter run            # with a phone connected, or use "View Demo" in the app
```

### Building for Production

```bash
# Windows
flutter build windows --release --obfuscate --split-debug-info=build/debug-info

# Android (App Bundle for Google Play)
cd mobile
flutter build appbundle --release
```

The Windows build is in `build\windows\x64\runner\Release\`.

#### Creating the Windows Installer
Open `installer/setup.iss` in **Inno Setup Compiler** and compile it. It creates `ShowroomPulse_Setup_v1.0.8.exe` (with the Visual C++ runtime included).

#### Releasing an Update
1. Raise the version in `pubspec.yaml`, `installer/setup.iss` and `lib/app/core/app_version.dart` (all three must match).
2. Build the app (`flutter build windows --release`) and the installer (Inno Setup).
3. Sign and upload it:
   ```bash
   cd tools/license_admin
   dart run bin/license_admin.dart release --setup C:\InnoSetup\Output\ShowroomPulse_Setup_vX.Y.Z.exe --publish
   ```
4. In the Website Admin, open **Windows releases → New Windows release**, pick the verified installer, write the notes and **Publish**. Every installed app sees the update within 6 hours (or at once with *Check for updates*).

#### Showroom Pulse Admin (developer only)
```bash
cd tools/license_manager
flutter build windows --release
```
Then compile `installer/license_manager_setup.iss`. It creates `ShowroomPulseAdmin_Setup_v1.1.0.exe`. The keys are not in the installer: copy `%USERPROFILE%\.showroom_pulse\` to the PC by USB.

---

## 🧪 Testing

```bash
flutter test                                  # Windows app (~820 tests)
cd mobile && flutter test                     # Android app
cd packages/showroom_domain && dart test      # business rules
cd packages/showroom_license && dart test     # license format and policy
cd packages/showroom_sync && dart test        # sync client
cd packages/showroom_firestore && dart test   # Firestore REST store
cd tools/license_admin && dart test           # license admin tools
cd tools/license_manager && flutter test      # License Manager (Showroom Pulse Admin)
cd website && npm test                        # website and Website Admin (Playwright)
cd firebase/rules_test && npm test            # Firestore rules (emulator)
```

Read [docs/testing/TESTING_GUIDE.md](docs/testing/TESTING_GUIDE.md) before changing code. Agents and developers should also read [AGENTS.md](AGENTS.md).

---

## 🔐 Security & Privacy Practices

This software handles sensitive financial and customer data.
- **Signed Licenses**: Each PC gets an Ed25519-signed license bound to its motherboard UUID. It is checked offline and renewed online. An expired license opens the app read only, so no data is ever locked away.
- **Strong Passwords**: Login passwords are stored as salted PBKDF2-SHA256 hashes, with lockout after repeated failed attempts.
- **Locked-down Cloud**: Firestore security rules (tested on the emulator) let each owner reach only their own showroom; paired phones can only read, never write.
- **Data Minimisation**: CNIC pictures, agreements, file paths and passwords never leave the PC. Phone numbers and CNICs are masked on the phone.
- **Signed Updates**: Every update is described by an Ed25519-signed release manifest; the app refuses an installer whose size or SHA-256 does not match, and makes a backup before installing.
- **Binary Obfuscation**: Release builds use Flutter's `--obfuscate`.
- **Local Isolation**: All showroom data lives on the PC in `Documents/ShowroomPulse/`. Cloud sync is optional and can be turned off at any time.
- **DO NOT commit `*.isar` databases, `.showroompulse` backups, service account keys or license signing keys to version control.**

Privacy policy: [showroompulse.web.app/privacy](https://showroompulse.web.app/privacy/)

---

## 🚀 Roadmap

For detailed plans, see [FUTURE_FEATURES.md](docs/features/FUTURE_FEATURES.md) and [docs/plans](docs/plans/).
- ✅ **Cloud Sync & Android App**: Live showroom data on the owner's phone.
- 🔄 **Multi-Branch Management** *(in progress)*: Up to 3 branches under one owner, with stock transfers between branches.
- 👥 **Staff & Roles**: Staff phones with limited permissions and approvals.
- 🤖 **AI & Automation**: Predictive stock management and CNIC scanning (OCR).

---

## 🔗 Links

| | |
|---|---|
| 🌐 **Website** | [showroompulse.web.app](https://showroompulse.web.app/) |
| ⬇️ **Download for Windows** | [showroompulse.web.app/download](https://showroompulse.web.app/download/) |
| 📝 **Release Notes** | [showroompulse.web.app/releases](https://showroompulse.web.app/releases/) |
| 💎 **Plans & Prices** | [showroompulse.web.app/plans](https://showroompulse.web.app/plans/) |
| 🎁 **Free Trial** | [showroompulse.web.app/trial](https://showroompulse.web.app/trial/) |
| 📞 **Contact** | [showroompulse.web.app/contact](https://showroompulse.web.app/contact/) |
| ❓ **Help Center** | [showroompulse.web.app/help](https://showroompulse.web.app/help/) |
| 🔒 **Privacy Policy** | [showroompulse.web.app/privacy](https://showroompulse.web.app/privacy/) |
| 🗑️ **Account Deletion** | [showroompulse.web.app/account-deletion](https://showroompulse.web.app/account-deletion/) |
| 📱 **Google Play** | Coming soon |

---

## 📄 License & Copyright

Copyright © 2026 **Coding District**. All rights reserved.

This is a proprietary, closed-source application. Unauthorized copying, modification, distribution, or execution of this software, via any medium, is strictly prohibited.
For licensing inquiries, please contact the developers.

## 📞 Support & Contact

For technical support, bug reports, or system maintenance, please reach out to the **Coding District** development team:
- **Developers**: Moazam Samoo & Tameer Ahmed Khyber
- **Support**: [showroompulse.web.app/contact](https://showroompulse.web.app/contact/) (form and WhatsApp)
- **Academic credits**: Built and created by IMCS students, University of Sindh, Jamshoro: Moazam Samoo, Shumaila Mustafa and Tameer Khyber

---

<p align="center">
  <i>Built for motorcycle showrooms across Pakistan.</i><br/>
  <b>Built and Created by Coding District.</b>
  <br/>
  Developers <b>Moazam Samoo</b> & <b>Tameer Ahmed Khyber</b>
</p>
