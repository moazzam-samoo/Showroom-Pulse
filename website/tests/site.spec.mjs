import { expect, test } from '@playwright/test';

const ALL_ROUTES = [
  '/',
  '/features/',
  '/plans/',
  '/download/',
  '/releases/',
  '/releases/detail/?version=1.0.6',
  '/releases/detail/?version=1.0.5',
  '/help/',
  '/help/install-update/',
  '/help/installer-wont-open/',
  '/help/pc-id-changed/',
  '/contact/',
  '/trial/',
  '/privacy/',
  '/terms/',
  '/account-deletion/',
  '/review/',
  '/404.html'
];

const VIEWPORTS = [360, 390, 768, 1024, 1280, 1440];

for (const width of VIEWPORTS) {
  test(`all public routes render cleanly at ${width}px without overflow, console errors, or external requests`, async ({ page }) => {
    test.setTimeout(60_000);
    const consoleErrors = [];
    const pageErrors = [];
    const externalRequests = [];

    page.on('console', (msg) => {
      if (msg.type() === 'error') consoleErrors.push(`${page.url()}: ${msg.text()}`);
    });
    page.on('pageerror', (err) => pageErrors.push(`${page.url()}: ${err.message}`));
    page.on('request', (req) => {
      const url = req.url();
      if (!url.startsWith('http://127.0.0.1:4173') && !url.startsWith('data:') && !url.startsWith('blob:')) {
        externalRequests.push(url);
      }
    });

    await page.setViewportSize({ width, height: 860 });

    for (const route of ALL_ROUTES) {
      await page.goto(route, { waitUntil: 'load' });
      const overflow = await page.evaluate(() => {
        return document.documentElement.scrollWidth - document.documentElement.clientWidth;
      });
      expect(overflow, `Overflow on ${route} at ${width}px`).toBeLessThanOrEqual(0);
    }

    expect(externalRequests).toEqual([]);
    expect(consoleErrors).toEqual([]);
    expect(pageErrors).toEqual([]);
  });
}

test('E2E: Home -> Download -> Copy link + File details accordion', async ({ page }) => {
  await page.setViewportSize({ width: 1280, height: 860 });
  await page.goto('/', { waitUntil: 'networkidle' });

  // Home nav tab is visible and active
  await expect(page.getByRole('navigation', { name: 'Primary navigation' }).getByRole('link', { name: 'Home' })).toHaveAttribute('aria-current', 'page');

  // Switch product preview tab on Home
  await page.getByRole('tab', { name: 'Stock' }).click();
  await expect(page.locator('[data-tab-panel="stock"]')).toBeVisible();

  // Navigate Home -> Download
  await page.getByRole('link', { name: /Download for Windows/i }).first().click();
  await expect(page).toHaveURL(/\/download\/$/);

  // Wait 600ms mock release card to resolve
  await expect(page.locator('#download-setup-btn')).toBeVisible({ timeout: 3000 });
  await page.locator('#copy-download-link-btn').click();
  await expect(page.locator('#copy-download-link-btn')).toContainText('Copied');
  await expect(page.locator('#sp-toast-item')).toHaveAttribute('data-visible', 'true');

  // Open File details accordion & start simulated download
  await page.getByRole('button', { name: 'File details' }).click();
  await expect(page.getByText(/SHA-256:/i)).toBeVisible();

  await page.locator('#download-setup-btn').click();
  await expect(page.locator('#download-started')).toBeVisible();
});

test('E2E: Plans period switch and error state preserves Lifetime offline option', async ({ page }) => {
  await page.setViewportSize({ width: 1280, height: 860 });
  await page.goto('/plans/', { waitUntil: 'networkidle' });

  await expect(page.getByText('Rs 1,500').first()).toBeVisible({ timeout: 3000 });
  await page.getByRole('button', { name: 'Yearly' }).click();
  await expect(page.getByText('Rs 14,000').first()).toBeVisible();
  await expect(page.getByText('Rs 28,000').first()).toBeVisible();

  // Simulate service error while keeping Lifetime Rs 15,000 visible
  await page.goto('/plans/?state=error', { waitUntil: 'networkidle' });
  await expect(page.locator('#lifetime-card')).toContainText('Rs 15,000');
  await expect(page.getByText('Information temporarily unavailable')).toBeVisible({ timeout: 3000 });
  await page.locator('#plans-retry-btn').click();
  await expect(page.getByText('Rs 1,500').first()).toBeVisible({ timeout: 3000 });
});

test('E2E: WEB10 4-slide contact flow + deep link 3-slide PC ID flow', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto('/contact/', { waitUntil: 'networkidle' });

  await expect(page.getByText('1 of 4')).toBeVisible();
  await page.getByRole('button', { name: 'Free 15-day trial' }).click();

  await expect(page.getByText('2 of 4')).toBeVisible();
  await page.locator('#cf-name').fill('Tahir Hussain');
  await page.locator('#cf-showroom').fill('Tahir Motors');
  await page.locator('#contact-continue-btn').click();

  await expect(page.getByText('3 of 4')).toBeVisible();
  await page.locator('#cf-phone').fill('03232224008');
  await expect(page.locator('#cf-phone')).toHaveValue('0323-2224008');
  await page.locator('#contact-continue-btn').click();

  await expect(page.getByText('4 of 4')).toBeVisible();
  await expect(page.getByText(/Install the app first: it shows your PC ID/i)).toBeVisible();
  await page.locator('#contact-continue-btn').click();

  await expect(page.getByRole('heading', { name: 'Request sent' })).toBeVisible({ timeout: 3000 });
  await expect(page.getByRole('link', { name: 'Send on WhatsApp' })).toHaveAttribute('href', /0323-2224008/);

  // Deep link from Windows app (?pc=...&topic=lifetime -> 3 slides + locked PC ID + payment accounts)
  await page.goto('/contact/?pc=4C4C4544-0042-3510-8050-B4C04F4E4B32&topic=lifetime', { waitUntil: 'networkidle' });
  await expect(page.getByText('1 of 3')).toBeVisible();
  await page.locator('#cf-name').fill('Tahir Hussain');
  await page.locator('#cf-showroom').fill('Tahir Motors');
  await page.locator('#contact-continue-btn').click();

  await page.locator('#cf-phone').fill('03001234567');
  await page.locator('#contact-continue-btn').click();

  await expect(page.getByText(/4C4C4544-0042-3510-8050-B4C04F4E4B32/)).toBeVisible();
  await page.locator('#contact-continue-btn').click();
  await expect(page.getByText(/Windows Lifetime Price/i)).toBeVisible({ timeout: 3000 });
  await expect(page.getByText(/send the receipt on WhatsApp/i)).toBeVisible();
});

test('Help search, Release older/404 detail, Privacy Policy addition, Account Deletion & Android status', async ({ page }) => {
  await page.setViewportSize({ width: 1280, height: 860 });

  // Help search & fallback
  await page.goto('/help/', { waitUntil: 'networkidle' });
  await page.locator('#help-search-input').fill('smartscreen');
  await expect(page.getByRole('link', { name: /Installer won't open/i })).toBeVisible();
  await page.locator('#help-search-input').fill('xyznonexistent');
  await expect(page.getByText('No matching articles found')).toBeVisible();

  // Older & unknown release detail
  await page.goto('/releases/detail/?version=1.0.5', { waitUntil: 'networkidle' });
  await expect(page.getByText(/This is an older version/i)).toBeVisible({ timeout: 3000 });
  await page.goto('/releases/detail/?version=9.9.9', { waitUntil: 'networkidle' });
  await expect(page.getByText('Release version not found')).toBeVisible({ timeout: 3000 });

  // WEB11 Privacy sections & anchors + WEB15 Account Deletion addition
  await page.goto('/privacy/', { waitUntil: 'networkidle' });
  await expect(page.locator('#requests')).toContainText('Website requests, Windows license and updates');
  await expect(page.getByText('Draft — not live')).toBeVisible();
  await expect(page.getByText('Updated December 2026').first()).toBeVisible();
  await expect(page.getByText(/kept for 90 days after they are closed/i)).toBeVisible();

  await page.goto('/account-deletion/', { waitUntil: 'networkidle' });
  await expect(page.getByText(/To remove a contact or license request, message us on WhatsApp 0323-2224008/i)).toBeVisible();

  // Android ?android=available shows Play badge; default hides it
  await page.goto('/download/?android=available', { waitUntil: 'networkidle' });
  await expect(page.locator('img[src*="google-play-badge.svg"]')).toBeVisible();
});

test('About page: university, team and the app, reachable from the menu', async ({ page }) => {
  await page.goto('/about/');
  await expect(page.getByRole('heading', { level: 1, name: 'Showroom Pulse' })).toBeVisible();
  await expect(page.getByText('Developed by Students of IMCS')).toBeVisible();
  await expect(page.getByRole('img', { name: 'University of Sindh logo' })).toBeVisible();
  await expect(page.getByRole('img', { name: 'IMCS logo' })).toBeVisible();
  for (const name of ['Moazam Samoo', 'Tameer Khyber', 'Shumaila Mallah']) {
    await expect(page.getByRole('heading', { name })).toBeVisible();
  }
  await expect(page.getByRole('heading', { name: 'About the App' })).toBeVisible();
  await expect(page.locator('.sp-nav-link[aria-current="page"]')).toHaveText('About');
  await expect(page.locator('footer a[href="/about/"]')).toBeVisible();
});

// Authored by: Moazzam Samoo
