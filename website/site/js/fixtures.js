// Sample UI fixture data for Showroom Pulse public website (no live backend).
// __SP_FIXTURE_DATA__ : marker; scripts/build.mjs refuses a production build that contains it.

export { SITE_INFO } from './site-config.js';
import { getQueryFlag } from './util.js';

// Sample Windows releases (newest first)
export const RELEASES = [
  {
    version: '1.0.6',
    build: 6,
    isLatest: true,
    date: '9 Dec 2026',
    platform: 'Windows 10/11 x64',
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
      'Fixed rare media thumbnail flicker when reopening a purchase batch with 10+ motorcycles.',
      'Improved keyboard Enter submission inside dialogs and confirmation prompts.'
    ],
    beforeUpdating: [
      'Close open Add Stock or New Sale forms before starting the installer.',
      'The installer keeps your local Isar database and media files untouched.',
      'You can roll back from Settings -> Database -> Checkpoints if needed.'
    ]
  },
  {
    version: '1.0.5',
    build: 5,
    isLatest: false,
    date: '24 Nov 2026',
    platform: 'Windows 10/11 x64',
    fileName: 'ShowroomPulse_Setup_v1.0.5.exe',
    size: '42 MB',
    sha256: '3c9a441e8e81d02d91e52ac8811be5d4bc948e6cb7a63e52f00a98d4a50e7a14',
    summary: 'Adds optional sales tax reporting rules and dealer paper overdue reminders.',
    whatsNew: [
      'Taxable sale receipts linked cleanly by sale UID.',
      'Overdue dealer and customer paper alerts directly on the Dashboard.'
    ],
    fixes: [
      'Corrected Available cash totals when reversing an expense entry.',
      'Faster CSV customer export for showrooms with 1,000+ buyers.'
    ],
    beforeUpdating: [
      'Ensure no PDF invoice preview window is open while running setup.'
    ]
  },
  {
    version: '1.0.4',
    build: 4,
    isLatest: false,
    date: '10 Nov 2026',
    platform: 'Windows 10/11 x64',
    fileName: 'ShowroomPulse_Setup_v1.0.4.exe',
    size: '41 MB',
    sha256: 'b42c197a9214e355622a4068e23f44df0175c07d7c89427fb63a5f54a3210b8e',
    summary: 'Introduces capital pool split recovery across Personal, Partnership, Other, and Loan balances.',
    whatsNew: [
      'Automatic pool priority allocation during motorcycle batch procurement.'
    ],
    fixes: [
      'Fixed date filter reset on the Monthly Reports chart.'
    ],
    beforeUpdating: [
      'Back up your database once from Settings -> Database before updating.'
    ]
  },
  {
    version: '1.0.3',
    build: 3,
    isLatest: false,
    date: '28 Oct 2026',
    platform: 'Windows 10/11 x64',
    fileName: 'ShowroomPulse_Setup_v1.0.3.exe',
    size: '40 MB',
    sha256: 'e81f290c510a23fd9d05012a460f6be13f093c41e19b0c2e98cc67ab0112ef42',
    summary: 'Initial public release supporting offline Stock, Sales, Installments, Witnesses, and Reports.',
    whatsNew: [
      'Complete offline Isar database setup and weekly checkpoints.'
    ],
    fixes: [
      'Initial stability improvements for Windows 10 x64 displays at 125% DPI scaling.'
    ],
    beforeUpdating: [
      'Requires Windows 10 or Windows 11 (64-bit).'
    ]
  }
];

export const LATEST_RELEASE = RELEASES[0];

// Sample pricing fixtures (PKR)
export const PLANS = {
  trialDays: 15,
  lifetimeDiscountPct: 20,
  lifetime: {
    name: 'Windows Lifetime',
    pricePkr: 15000,
    billingLabel: 'One-time · works offline',
    features: [
      'All desktop modules included',
      'Stock & procurement batches',
      'Cash & installment sales with witnesses',
      'Customers, Reports & Available cash ledger',
      'Automatic local backups & checkpoints'
    ]
  },
  extensions: [
    { duration: '1 month', note: 'Short extension for single-PC licenses' },
    { duration: '6 months', note: 'Half-year license renewal' },
    { duration: '1 year', note: 'Full-year license extension' }
  ],
  periods: [
    { id: 'monthly', label: 'Monthly', suffix: '/month' },
    { id: '6months', label: '6 Months', suffix: '/6 months' },
    { id: 'yearly', label: 'Yearly', suffix: '/year' }
  ],
  cloudTiers: [
    {
      id: 'basic',
      name: 'Basic',
      popular: false,
      summary: 'For a single-branch showroom owner checking numbers on the move.',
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
      summary: 'Built for growing showrooms with multiple partners or yard locations.',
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
      summary: 'For multi-branch dealerships requiring wider partner & manager access.',
      prices: { monthly: 5000, '6months': 25000, yearly: 48000 },
      phones: '5 owner phones',
      branches: '3 branches',
      staff: '10 staff logins',
      support: 'Priority support'
    }
  ]
};

// Sample payment accounts shown on Lifetime/Extend Done screen
export const PAYMENT_ACCOUNTS = [
  { method: 'Bank Transfer (Meezan Bank)', title: 'Coding District (Sample)', number: 'PK12 MEZN 0000 0012 3456 7890' },
  { method: 'JazzCash / EasyPaisa', title: 'Showroom Pulse Desk (Sample)', number: '0323-2224008' }
];

export function getAndroidStatus() {
  const raw = (getQueryFlag('android') || '').trim();
  if (raw === 'available' || raw === 'unavailable' || raw === 'comingSoon') {
    return raw;
  }
  return 'comingSoon';
}

export function getStateFlag() {
  return (getQueryFlag('state') || '').trim().toLowerCase();
}

/**
 * Simulates an async fetch/save returning after ~600 ms.
 */
export function mockAsync(resolveFn, delayMs = 600) {
  return new Promise((resolve, reject) => {
    setTimeout(() => {
      try {
        resolve(resolveFn());
      } catch (err) {
        reject(err);
      }
    }, delayMs);
  });
}
