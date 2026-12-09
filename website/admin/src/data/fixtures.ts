// Sample UI fixture data for Website Admin (mirrored with website/site/js/fixtures.js; no live backend).

import type {
  ActivityItem,
  AndroidConfig,
  ContentPage,
  MediaItem,
  PlanConfig,
  Release,
  SupportTicket,
  VerifiedInstaller
} from './types';

export const SAMPLE_VERIFIED_INSTALLERS: VerifiedInstaller[] = [
  {
    id: 'inst-107',
    fileName: 'ShowroomPulse_Setup_v1.0.7.exe',
    versionHint: '1.0.7',
    size: '43.4 MB',
    sha256: 'a21c840b1f81c3f16d4702f8b0489e1f621f99a31e7ab4f57ce33a978bd11204',
    verifiedAt: '9 Dec 2026, 16:40'
  },
  {
    id: 'inst-108',
    fileName: 'ShowroomPulse_Setup_v1.0.8.exe',
    versionHint: '1.0.8',
    size: '43.8 MB',
    sha256: '9d51c20b1f81c3f16d4702f8b0489e1f621f99a31e7ab4f57ce33a978bd11299',
    verifiedAt: '9 Dec 2026, 18:15'
  },
  {
    id: 'inst-106',
    fileName: 'ShowroomPulse_Setup_v1.0.6.exe',
    versionHint: '1.0.6',
    size: '43 MB',
    sha256: '7f83b1657ff1fc53b92dc18148a1d65dfc2d4b1fa3d677284addd200126d9069',
    verifiedAt: '9 Dec 2026, 09:20'
  }
];

export const SAMPLE_RELEASES: Release[] = [
  {
    id: 'rel-107',
    version: '1.0.7',
    build: 7,
    title: 'Showroom Pulse v1.0.7 (Draft)',
    minimumSupportedBuild: 3,
    status: 'Draft',
    date: '9 Dec 2026',
    installerId: 'inst-107',
    fileName: 'ShowroomPulse_Setup_v1.0.7.exe',
    size: '43.4 MB',
    sha256: 'a21c840b1f81c3f16d4702f8b0489e1f621f99a31e7ab4f57ce33a978bd11204',
    summary: 'Adds faster QR pairing recovery and cleaner tax remittance validation.',
    whatsNew: [
      'Automatic retry for QR pairing requests after temporary offline sleep.',
      'Improved print preview contrast on black-and-white laser printers.'
    ],
    fixes: [
      'Fixed duplicate receipt prompt when cancelling a tax remittance draft.'
    ],
    beforeUpdating: [
      'Close open Add Stock or New Sale forms before installing.'
    ],
    timeline: [
      { at: '9 Dec 2026, 16:45', actor: 'owner@showroompulse.pk', summary: 'Created draft 1.0.7 (build 7) and attached verified installer' }
    ]
  },
  {
    id: 'rel-106',
    version: '1.0.6',
    build: 6,
    title: 'Showroom Pulse v1.0.6',
    minimumSupportedBuild: 3,
    status: 'Published',
    date: '9 Dec 2026',
    installerId: 'inst-106',
    fileName: 'ShowroomPulse_Setup_v1.0.6.exe',
    size: '43 MB',
    sha256: '7f83b1657ff1fc53b92dc18148a1d65dfc2d4b1fa3d677284addd200126d9069',
    summary: 'Adds smoother Cloud status refresh, sales tax receipt series rotation after restores, and faster installment ledger calculations.',
    whatsNew: [
      'Instant Cloud workspace status refresh after reconnecting Windows to the internet.',
      'Automatic pre-update checkpoint creation in Documents\\ShowroomPulse\\Checkpoints.',
      'Clearer witness contact lines and masked CNIC badges in companion sync summaries.'
    ],
    fixes: [
      'Fixed monthly installment rounding when custom cash discounts change the loan balance.',
      'Fixed rare media thumbnail flicker when reopening a purchase batch with 10+ motorcycles.'
    ],
    beforeUpdating: [
      'Close open Add Stock or New Sale forms before starting the installer.',
      'The installer keeps your local Isar database and media files untouched.'
    ],
    timeline: [
      { at: '9 Dec 2026, 09:30', actor: 'owner@showroompulse.pk', summary: 'Published release v1.0.6 (build 6)' },
      { at: '9 Dec 2026, 09:20', actor: 'Developer PC CLI', summary: 'Verified ShowroomPulse_Setup_v1.0.6.exe checksum' }
    ]
  },
  {
    id: 'rel-105',
    version: '1.0.5',
    build: 5,
    title: 'Showroom Pulse v1.0.5',
    minimumSupportedBuild: 3,
    status: 'Previous',
    date: '24 Nov 2026',
    fileName: 'ShowroomPulse_Setup_v1.0.5.exe',
    size: '42 MB',
    sha256: '3c9a441e8e81d02d91e52ac8811be5d4bc948e6cb7a63e52f00a98d4a50e7a14',
    summary: 'Adds optional sales tax reporting rules and dealer paper overdue reminders.',
    whatsNew: ['Taxable sale receipts linked cleanly by sale UID.'],
    fixes: ['Corrected Available cash totals when reversing an expense entry.'],
    beforeUpdating: ['Ensure no PDF invoice preview window is open.'],
    timeline: [{ at: '24 Nov 2026, 14:10', actor: 'owner@showroompulse.pk', summary: 'Published release v1.0.5 (build 5)' }]
  },
  {
    id: 'rel-104',
    version: '1.0.4',
    build: 4,
    title: 'Showroom Pulse v1.0.4',
    minimumSupportedBuild: 3,
    status: 'Previous',
    date: '10 Nov 2026',
    fileName: 'ShowroomPulse_Setup_v1.0.4.exe',
    size: '41 MB',
    sha256: 'b42c197a9214e355622a4068e23f44df0175c07d7c89427fb63a5f54a3210b8e',
    summary: 'Introduces capital pool split recovery across Personal, Partnership, Other, and Loan balances.',
    whatsNew: ['Automatic pool priority allocation during motorcycle batch procurement.'],
    fixes: ['Fixed date filter reset on the Monthly Reports chart.'],
    beforeUpdating: ['Back up your database once from Settings -> Database before updating.'],
    timeline: [{ at: '10 Nov 2026, 11:00', actor: 'owner@showroompulse.pk', summary: 'Published release v1.0.4 (build 4)' }]
  },
  {
    id: 'rel-103',
    version: '1.0.3',
    build: 3,
    title: 'Showroom Pulse v1.0.3',
    minimumSupportedBuild: 1,
    status: 'Previous',
    date: '28 Oct 2026',
    fileName: 'ShowroomPulse_Setup_v1.0.3.exe',
    size: '40 MB',
    sha256: 'e81f290c510a23fd9d05012a460f6be13f093c41e19b0c2e98cc67ab0112ef42',
    summary: 'Initial public release supporting offline Stock, Sales, Installments, Witnesses, and Reports.',
    whatsNew: ['Complete offline Isar database setup and weekly checkpoints.'],
    fixes: ['Initial stability improvements for Windows 10 x64 displays at 125% DPI scaling.'],
    beforeUpdating: ['Requires Windows 10 or Windows 11 (64-bit).'],
    timeline: [{ at: '28 Oct 2026, 10:00', actor: 'owner@showroompulse.pk', summary: 'Published release v1.0.3 (build 3)' }]
  }
];

export const SAMPLE_ANDROID: AndroidConfig = {
  playUrl: 'https://play.google.com/store/apps/details?id=com.showroompulse.mobile',
  status: 'comingSoon',
  updatedAt: '9 Dec 2026, 10:00'
};

export const SAMPLE_CONTENT_PAGES: ContentPage[] = [
  {
    slug: 'home',
    title: 'Home page',
    status: 'Published',
    updatedAt: '9 Dec 2026, 11:30',
    headline: 'Your showroom, in one place.',
    subLine: 'Manage motorcycle Stock, cash and installment Sales, Installments, and Available cash from your Windows PC.',
    primaryCta: 'Download for Windows',
    secondaryCta: 'Start free trial',
    sections: [
      { id: 'daily', heading: 'Built for daily showroom work', body: 'Every record stays organized by unit, customer, and payment schedule.' },
      { id: 'editions', heading: 'Lifetime or Cloud', body: 'Choose offline Windows ownership or add Cloud sync with the owner companion app.' }
    ]
  },
  {
    slug: 'features',
    title: 'Features page',
    status: 'Published',
    updatedAt: '8 Dec 2026, 18:10',
    headline: 'Features built for motorcycle showrooms',
    subLine: 'Everything runs fast on your local Windows database, with optional encrypted Cloud sync and a read-only Android owner app.',
    primaryCta: 'Download for Windows',
    secondaryCta: 'Start free trial',
    sections: [
      { id: 'stock', heading: 'Stock & Procurement', body: 'Track new and used bikes by engine/chassis number and supplier batch.' },
      { id: 'sales', heading: 'Sales & Installments', body: 'Record cash or installment sales with complete witness details and EMI schedules.' }
    ]
  },
  {
    slug: 'download',
    title: 'Download page',
    status: 'Draft',
    updatedAt: '9 Dec 2026, 15:05',
    headline: 'Download Showroom Pulse',
    subLine: 'Install on Windows 10 or Windows 11 (64-bit). Your showroom database stays locally on your PC.',
    primaryCta: 'Download setup',
    secondaryCta: 'Copy download link',
    sections: [
      { id: 'phone-note', heading: 'Installing on a phone?', body: 'Open this link on your Windows PC to run the installer directly there.' }
    ]
  },
  {
    slug: 'help',
    title: 'Help center',
    status: 'Published',
    updatedAt: '7 Dec 2026, 14:20',
    headline: 'Help center',
    subLine: 'Find setup guides, troubleshooting articles, and licensing answers.',
    primaryCta: 'Open Install & update guide',
    secondaryCta: 'Contact support',
    sections: [
      { id: 'no-key', heading: 'Activation without a license key', body: 'Open the app to view your PC ID, send it, and activation finishes automatically.' }
    ]
  },
  {
    slug: 'terms',
    title: 'Terms (Draft)',
    status: 'Draft',
    updatedAt: '6 Dec 2026, 12:00',
    headline: 'Terms of Use',
    subLine: 'Draft, pending approval · Showroom Pulse / Coding District',
    primaryCta: 'Save draft',
    secondaryCta: 'Publish',
    sections: [
      { id: 'licensing', heading: '3. Licensing', body: 'Showroom Pulse offers a 15-day evaluation trial, extensions, and a one-time Lifetime license per showroom PC ID.' }
    ]
  }
];

export const SAMPLE_MEDIA: MediaItem[] = [
  { id: 'med-1', filename: 'dashboard.webp', url: '/shared/assets/screenshots/dashboard.webp', alt: 'Showroom Pulse Windows Dashboard screenshot', dimensions: '1280 × 720', usedOn: ['Home', 'Gallery'] },
  { id: 'med-2', filename: 'inventory.webp', url: '/shared/assets/screenshots/inventory.webp', alt: 'Showroom Pulse Stock inventory screenshot', dimensions: '1280 × 716', usedOn: ['Home', 'Features'] },
  { id: 'med-3', filename: 'installments.webp', url: '/shared/assets/screenshots/installments.webp', alt: 'Showroom Pulse Installments schedule screenshot', dimensions: '1280 × 720', usedOn: ['Home', 'Features'] },
  { id: 'med-4', filename: 'reports.webp', url: '/shared/assets/screenshots/reports.webp', alt: 'Showroom Pulse Reports and Expenses screenshot', dimensions: '1280 × 719', usedOn: ['Features'] },
  { id: 'med-5', filename: 'mobile-welcome.webp', url: '/shared/assets/screenshots/mobile-welcome.webp', alt: 'Android owner companion overview capture', dimensions: '540 × 1170', usedOn: [] }
];

export const SAMPLE_PLANS: PlanConfig = {
  trialDays: 15,
  lifetimeDiscountPct: 20,
  lifetimePricePkr: 15000,
  whatsapp: '0323-2224008',
  extensions: [
    { duration: '1 month', priceLabel: 'Ask for the price' },
    { duration: '6 months', priceLabel: 'Ask for the price' },
    { duration: '1 year', priceLabel: 'Ask for the price' }
  ],
  tiers: [
    {
      id: 'basic',
      name: 'Basic',
      popular: false,
      prices: { monthly: 1500, '6months': 7500, yearly: 14000 },
      phones: '1 owner phone',
      branches: '1 branch',
      staff: '2 staff logins',
      support: 'Standard support'
    },
    {
      id: 'pro',
      name: 'Pro',
      popular: true,
      prices: { monthly: 3000, '6months': 15000, yearly: 28000 },
      phones: '3 owner phones',
      branches: '2 branches',
      staff: '5 staff logins',
      support: 'Standard support'
    },
    {
      id: 'max',
      name: 'Max',
      popular: false,
      prices: { monthly: 5000, '6months': 25000, yearly: 48000 },
      phones: '5 owner phones',
      branches: '3 branches',
      staff: '10 staff logins',
      support: 'Priority support'
    }
  ]
};

export const SAMPLE_ACTIVITY: ActivityItem[] = [
  { id: 'act-1', action: 'Release', title: 'Draft v1.0.7 saved with verified installer', actor: 'owner@showroompulse.pk', at: '9 Dec 2026, 16:45', details: 'Selected ShowroomPulse_Setup_v1.0.7.exe (43.4 MB) for upcoming build 7 release.' },
  { id: 'act-2', action: 'Content', title: 'Updated Download page draft', actor: 'owner@showroompulse.pk', at: '9 Dec 2026, 15:05', details: 'Refined mobile phone notice wording on Download page draft.' },
  { id: 'act-3', action: 'Support', title: 'New trial request from Pak Bikes Showroom', actor: 'Website Contact Flow', at: '9 Dec 2026, 12:18', details: 'Topic: Free 15-day trial · WhatsApp: 0321-4567890' },
  { id: 'act-4', action: 'Release', title: 'Published Windows release v1.0.6', actor: 'owner@showroompulse.pk', at: '9 Dec 2026, 09:30', details: 'v1.0.6 (build 6) went live as Latest on Download and Releases.' }
];

export const SAMPLE_TICKETS: SupportTicket[] = [
  {
    id: 'sup-101',
    topic: 'Free 15-day trial',
    status: 'New',
    name: 'Tariq Mahmood',
    showroom: 'Al-Madina Motors',
    whatsapp: '0321-4567890',
    pcId: '4C4C4544-0042-3510-8050-B4C04F4E4B32',
    createdAt: '9 Dec 2026, 12:18'
  },
  {
    id: 'sup-102',
    topic: 'Buy Lifetime (Rs 15,000)',
    status: 'Open',
    name: 'Bilal Ahmed',
    showroom: 'Sindh Honda Traders',
    whatsapp: '0333-8899112',
    pcId: '8A9F1022-001B-4412-9012-A2B3C4D5E6F7',
    createdAt: '9 Dec 2026, 10:05'
  },
  {
    id: 'sup-103',
    topic: 'Help with install or update',
    status: 'Closed',
    name: 'Sajid Khan',
    showroom: 'Qasim Autos',
    whatsapp: '0300-1122334',
    message: 'SmartScreen stopped installer at first launch — resolved with Run anyway.',
    createdAt: '8 Dec 2026, 17:40'
  }
];
