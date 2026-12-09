// The production data source (site/js/data-live.js) against a mocked Firebase:
// the dev server's sample data-source.js is swapped for the live one, and every
// Firestore / Auth / Hosting call is answered here. Plan §12.6: no sample data,
// no sample prices, only a published release is offered.
import path from 'node:path';
import { expect, test } from '@playwright/test';

const LIVE_JS = path.resolve(import.meta.dirname, '..', 'site', 'js', 'data-live.js');
const ROOT = 'projects/showroom-management-syst-6a941/databases/(default)/documents';
const PC = '4C4C4544-0042-3510-8050-B4C04F4E4B32';

function enc(v) {
  if (v === null) return { nullValue: null };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(enc) } };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return { integerValue: String(v) };
  if (typeof v === 'object') return { mapValue: { fields: Object.fromEntries(Object.entries(v).map(([k, x]) => [k, enc(x)])) } };
  return { stringValue: String(v) };
}
const docOf = (p, data) => ({ name: `${ROOT}/${p}`, fields: Object.fromEntries(Object.entries(data).map(([k, v]) => [k, enc(v)])) });

const BILLING = {
  trialDays: 15, lifetimeDiscountPercent: 20, lifetimePricePkr: 18000,
  extensions: { monthly: 2000, sixMonths: 0, yearly: 9000 },
  whatsapp: '0300-1112223', jazzCash: '0300-1112223', jazzCashTitle: 'Coding District',
};
const PLANS = {
  basic: { name: 'Basic', active: true, order: 1, prices: { monthly: 1500, sixMonths: 7500, yearly: 14000 }, phones: 1, branches: 1, staff: 2, support: 'normal' },
  pro: { name: 'Pro', active: true, order: 2, prices: { monthly: 3000, sixMonths: 15000, yearly: 28000 }, phones: 3, branches: 2, staff: 5, support: 'normal' },
  monthly: { name: 'Monthly (old)', active: false, order: 9, prices: { monthly: 999 } },
};
const RELEASE_107 = {
  version: '1.0.7', build: 7, arch: 'x64', status: 'published',
  url: 'https://github.com/example/releases/download/v1.0.7/ShowroomPulse_Setup_1.0.7.exe',
  sizeBytes: 30408704, sha256: 'a'.repeat(64), summary: 'Restart <img src=x onerror="window.__xss=1"> fixed',
  notes: { whatsNew: ['Update pill on the Dashboard'], fixes: ['Restart after restore'], beforeUpdating: [] },
  releasedAt: new Date('2026-12-20T10:00:00Z'),
};
const RELEASE_106 = { ...RELEASE_107, version: '1.0.6', build: 6, summary: 'Older', url: 'https://github.com/example/old.exe' };
const RELEASE_105_WITHDRAWN = { ...RELEASE_107, version: '1.0.5', build: 5, status: 'withdrawn', summary: 'Withdrawn one' };

async function liveSite(page, { billing = BILLING, plans = PLANS, channel = { activeReleaseId: 'r-107', revision: 2 }, fail = false, commit, pages = {} } = {}) {
  const calls = { commits: [], external: [] };
  await page.addInitScript(() => sessionStorage.clear());
  await page.route('**/js/data-source.js', (route) => route.fulfill({ path: LIVE_JS, contentType: 'application/javascript' }));
  await page.route('**/__/firebase/init.json', (route) =>
    route.fulfill({ json: { projectId: 'showroom-management-syst-6a941', apiKey: 'test-key' } }));
  await page.route('https://identitytoolkit.googleapis.com/**', (route) =>
    route.fulfill({ json: { localId: 'anon-1', idToken: 'token-1', expiresIn: '3600' } }));
  await page.route('https://firestore.googleapis.com/**', async (route) => {
    const url = new URL(route.request().url());
    const p = decodeURIComponent(url.pathname).replace(`/v1/${ROOT}`, '').replace(/^\//, '');
    if (fail) return route.fulfill({ status: 503, json: { error: { code: 503, status: 'UNAVAILABLE' } } });
    if (p === ':commit' || url.pathname.endsWith(':commit')) {
      calls.commits.push(JSON.parse(route.request().postData() || '{}'));
      return commit ? commit(route) : route.fulfill({ json: { commitTime: new Date().toISOString() } });
    }
    if (p === 'billing/config') return billing ? route.fulfill({ json: docOf(p, billing) }) : route.fulfill({ status: 404, json: { error: { code: 404, status: 'NOT_FOUND' } } });
    if (p === 'plans') return route.fulfill({ json: { documents: Object.entries(plans).map(([id, d]) => docOf(`plans/${id}`, d)) } });
    if (p.startsWith('site_public/') && pages[p.slice('site_public/'.length)]) {
      return route.fulfill({ json: docOf(p, pages[p.slice('site_public/'.length)]) });
    }
    if (p === 'windows_release_channels/stable-x64') return route.fulfill({ json: docOf(p, channel) });
    if (p === 'windows_releases') {
      return route.fulfill({ json: { documents: [
        docOf('windows_releases/r-106', RELEASE_106), docOf('windows_releases/r-107', RELEASE_107),
        docOf('windows_releases/r-105', RELEASE_105_WITHDRAWN),
      ] } });
    }
    return route.fulfill({ status: 404, json: { error: { code: 404, status: 'NOT_FOUND' } } });
  });
  page.on('request', (req) => {
    const u = req.url();
    if (!u.startsWith('http://127.0.0.1') && !u.startsWith('data:')
      && !u.includes('googleapis.com') && !u.includes('/__/firebase/')) calls.external.push(u);
  });
  return calls;
}

test('plans: live Lifetime and extension prices, active categories only, live WhatsApp number', async ({ page }) => {
  await liveSite(page);
  await page.goto('/plans/', { waitUntil: 'networkidle' });
  await expect(page.locator('#lifetime-price')).toHaveText('Rs 18,000');
  await expect(page.locator('#extend-price')).toContainText('1 month: Rs 2,000');
  await expect(page.locator('#extend-price')).toContainText('1 year: Rs 9,000');
  await expect(page.locator('#extend-price')).not.toContainText('6 months');
  await expect(page.locator('#plans-cloud-region')).toContainText('Basic');
  await expect(page.locator('#plans-cloud-region')).toContainText('Rs 1,500');
  await expect(page.locator('#plans-cloud-region')).not.toContainText('Monthly (old)');
  await expect(page.locator('#plans-cloud-note')).toHaveText('Includes a 15-day free Cloud trial and a 20% discount for Windows Lifetime owners.');
  await expect(page.locator('#plans-extend-wa')).toHaveAttribute('href', /wa\.me\/923001112223/);
});

test('plans: no Lifetime price set → "Ask for the price", never a sample price', async ({ page }) => {
  await liveSite(page, { billing: { trialDays: 15 } });
  await page.goto('/plans/', { waitUntil: 'networkidle' });
  await expect(page.locator('#lifetime-price')).toHaveText('Ask for the price');
  await expect(page.locator('body')).not.toContainText('Rs 15,000');
});

test('plans: Firebase down → service error, no prices shown', async ({ page }) => {
  await liveSite(page, { fail: true });
  await page.goto('/plans/', { waitUntil: 'networkidle' });
  await expect(page.getByText('Information temporarily unavailable')).toBeVisible();
  await expect(page.locator('#lifetime-price')).toHaveText('Ask for the price');
  await expect(page.locator('#plans-cloud-region')).not.toContainText('Rs ');
});

test('download: offers the channel release with its real file link', async ({ page }) => {
  await liveSite(page);
  await page.goto('/download/', { waitUntil: 'networkidle' });
  await expect(page.getByRole('heading', { name: 'Showroom Pulse v1.0.7' })).toBeVisible();
  await expect(page.locator('#download-setup-btn')).toHaveAttribute('href', RELEASE_107.url);
  await expect(page.locator('body')).not.toContainText('UI simulation');
  await expect(page.getByText('29 MB')).toBeVisible();
});

test('download: no published release → no download button', async ({ page }) => {
  await liveSite(page, { channel: { activeReleaseId: null, revision: 3, withdrawalReason: 'x' } });
  await page.goto('/download/', { waitUntil: 'networkidle' });
  await expect(page.getByText('No Windows release is currently published')).toBeVisible();
  await expect(page.locator('#download-setup-btn')).toHaveCount(0);
});

test('releases: newest first, withdrawn hidden, notes shown as text', async ({ page }) => {
  await liveSite(page);
  await page.goto('/releases/', { waitUntil: 'networkidle' });
  const headings = page.locator('#releases-list-region h2');
  await expect(headings).toHaveText(['Showroom Pulse v1.0.7', 'Showroom Pulse v1.0.6']);
  await expect(page.locator('#releases-list-region')).toContainText('<img src=x');
  expect(await page.evaluate(() => window.__xss)).toBeUndefined();

  await page.goto('/releases/detail/?version=1.0.6', { waitUntil: 'networkidle' });
  await expect(page.getByText('This is an older version. The latest release is v1.0.7.')).toBeVisible();
  await page.goto('/releases/detail/?version=1.0.5', { waitUntil: 'networkidle' });
  await expect(page.getByRole('heading', { name: 'Release version not found' })).toBeVisible();
});

test('contact: deep link from the app sends a license request with its PC lock', async ({ page }) => {
  const calls = await liveSite(page);
  await page.goto(`/contact/?pc=${PC}&topic=trial`, { waitUntil: 'networkidle' });
  await expect(page.getByText('1 of 3')).toBeVisible();
  await page.locator('#cf-name').fill('Tahir Hussain');
  await page.locator('#cf-showroom').fill('Tahir Motors');
  await page.locator('#contact-continue-btn').click();
  await page.locator('#cf-phone').fill('03001234567');
  await page.locator('#contact-continue-btn').click();
  await page.locator('#contact-continue-btn').click();
  await expect(page.getByRole('heading', { name: 'Request sent' })).toBeVisible();
  await expect(page.locator('body')).not.toContainText('UI mock');

  expect(calls.commits).toHaveLength(1);
  const [req, lock] = calls.commits[0].writes;
  expect(req.update.name).toMatch(/\/license_requests\/[0-9a-f]{20}$/);
  expect(req.currentDocument).toEqual({ exists: false });
  expect(req.updateTransforms).toEqual([{ fieldPath: 'createdAt', setToServerValue: 'REQUEST_TIME' }]);
  expect(req.update.fields.kind).toEqual({ stringValue: 'trial' });
  expect(req.update.fields.pcId).toEqual({ stringValue: PC });
  expect(req.update.fields.pcSource).toEqual({ stringValue: 'app' });
  expect(req.update.fields.phone).toEqual({ stringValue: '923001234567' });
  expect(req.update.fields.uid).toEqual({ stringValue: 'anon-1' });
  expect(lock.update.name).toBe(`${ROOT}/license_request_locks/${PC}`);
  expect(lock.update.fields.requestId.stringValue).toBe(req.update.name.split('/').pop());
});

test('contact: help question goes to contact_requests; an open one shows "Already requested"', async ({ page }) => {
  const calls = await liveSite(page, {
    commit: (route) => route.fulfill({ status: 400, json: { error: { code: 400, status: 'FAILED_PRECONDITION' } } }),
  });
  await page.goto('/contact/', { waitUntil: 'networkidle' });
  await page.getByRole('button', { name: 'Help with install or update' }).click();
  await page.locator('#cf-name').fill('Ali');
  await page.locator('#contact-continue-btn').click();
  await page.locator('#cf-phone').fill('03001234567');
  await page.locator('#contact-continue-btn').click();
  await page.locator('#cf-message').fill('Setup does not open');
  await page.locator('#contact-continue-btn').click();
  await expect(page.getByRole('heading', { name: 'Already requested' })).toBeVisible();
  const [req, lock] = calls.commits[0].writes;
  expect(req.update.name).toMatch(/\/contact_requests\//);
  expect(req.update.fields.message).toEqual({ stringValue: 'Setup does not open' });
  expect(lock.update.name).toBe(`${ROOT}/contact_request_locks/923001234567`);
});

test('contact: Lifetime chip and Done slide use the live price and payment accounts', async ({ page }) => {
  await liveSite(page);
  await page.goto(`/contact/?pc=${PC}&topic=lifetime`, { waitUntil: 'networkidle' });
  await page.locator('#cf-name').fill('Tahir Hussain');
  await page.locator('#cf-showroom').fill('Tahir Motors');
  await page.locator('#contact-continue-btn').click();
  await page.locator('#cf-phone').fill('03001234567');
  await page.locator('#contact-continue-btn').click();
  await page.locator('#contact-continue-btn').click();
  await expect(page.getByText('Rs 18,000').first()).toBeVisible();
  await expect(page.getByText('JazzCash · Coding District')).toBeVisible();
  await expect(page.locator('body')).not.toContainText('Sample');
});

test('pages: text published from the Website Admin replaces the page text (as plain text)', async ({ page }) => {
  await liveSite(page, {
    pages: {
      home: {
        headline: 'Sell more bikes <b>today</b>',
        subLine: 'Stock, sales and installments in one place.',
        sections: [{ id: 'built-for-daily-showroom-work', heading: 'Made for showroom days', body: '' }]
      }
    }
  });
  await page.goto('/', { waitUntil: 'networkidle' });
  await expect(page.locator('[data-cms="headline"]')).toHaveText('Sell more bikes <b>today</b>');
  await expect(page.locator('[data-cms="subLine"]')).toHaveText('Stock, sales and installments in one place.');
  await expect(page.locator('[data-cms-section="built-for-daily-showroom-work"][data-cms-part="heading"]')).toHaveText('Made for showroom days');
  // an empty published field keeps the page's own text
  await expect(page.locator('[data-cms-section="built-for-daily-showroom-work"][data-cms-part="body"]'))
    .toHaveText('Every record stays organized by unit, customer, and payment schedule.');
  await expect(page.locator('[data-cms="primaryCta"]')).toHaveText('Download for Windows');
});

test('pages: nothing published keeps the page as written', async ({ page }) => {
  await liveSite(page);
  await page.goto('/features/', { waitUntil: 'networkidle' });
  await expect(page.locator('[data-cms="headline"]')).toHaveText('Features built for motorcycle showrooms');
});

// Authored by: Moazzam Samoo
