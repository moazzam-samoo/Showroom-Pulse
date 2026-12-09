import { expect, test } from '@playwright/test';

const ADMIN_ROUTES = [
  '/admin',
  '/admin/releases',
  '/admin/android',
  '/admin/content',
  '/admin/media',
  '/admin/plans',
  '/admin/activity',
  '/admin/support',
  '/admin/settings'
];

test('E2E: sign-in -> new release -> reload continuity -> publish -> withdraw', async ({ page }) => {
  await page.setViewportSize({ width: 1280, height: 860 });
  await page.goto('/admin/sign-in', { waitUntil: 'networkidle' });

  // Wrong password rejected cleanly
  await page.locator('#signin-password').fill('wrongpass');
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page.getByRole('alert')).toContainText(/Incorrect password/i);

  // Correct mock password signs in as Owner
  await page.locator('#signin-password').fill('preview');
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page.getByRole('heading', { name: 'Dashboard' })).toBeVisible({ timeout: 3000 });

  // Start new Windows release wizard
  await page.getByRole('button', { name: 'New Windows release' }).click();
  await expect(page).toHaveURL(/\/admin\/releases\/new\/edit/);

  await page.locator('#rel-version').fill('1.0.8');
  await page.locator('#rel-build').fill('8');
  await page.locator('#rel-title').fill('Showroom Pulse v1.0.8');

  // Reload to verify sessionStorage keeps unsaved form values
  await page.reload({ waitUntil: 'networkidle' });
  await expect(page.locator('#rel-version')).toHaveValue('1.0.8');
  await expect(page.locator('#rel-title')).toHaveValue('Showroom Pulse v1.0.8');

  // Step 1 -> Step 2 (Installer)
  await page.getByRole('button', { name: /Save & Continue to Installer/i }).click();
  await expect(page).toHaveURL(/\/installer$/);
  await page.getByText('ShowroomPulse_Setup_v1.0.8.exe').click();

  // Step 2 -> Step 3 (Release notes)
  await page.getByRole('button', { name: /Save & Continue to Notes/i }).click();
  await expect(page).toHaveURL(/\/notes$/);
  await page.locator('#notes-summary').fill('Adds faster receipt lookup and Windows 11 startup optimization.');
  await page.locator('#notes-new').fill('Instant barcode/engine number search inside Stock.');

  // Step 3 -> Step 4 (Review & Publish)
  await page.getByRole('button', { name: /Continue to Review/i }).click();
  await expect(page).toHaveURL(/\/review$/);
  await page.getByRole('button', { name: 'Publish release' }).click();
  await expect(page.getByRole('dialog')).toBeVisible();
  await page.getByRole('button', { name: 'Confirm publish' }).click();

  // Lands on WA09 Release Details as Published
  await expect(page.getByRole('heading', { name: 'v1.0.8', exact: true })).toBeVisible({ timeout: 3000 });
  await expect(page.getByText('Published', { exact: true }).first()).toBeVisible();

  // Withdraw release flow
  await page.getByRole('button', { name: 'Withdraw release' }).click();
  await expect(page.getByRole('dialog')).toBeVisible();
  await page.locator('#withdraw-reason').fill('Testing withdraw and fallback rollback');
  await page.getByRole('button', { name: 'Confirm withdraw' }).click();
  await expect(page.getByText(/Withdrawn:/i)).toBeVisible({ timeout: 3000 });
});

for (const width of [360, 768, 1280]) {
  test(`admin screens render cleanly at ${width}px without overflow, console errors, or external requests`, async ({ page }) => {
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
    await page.goto('/admin/sign-in', { waitUntil: 'networkidle' });
    await page.locator('#signin-password').fill('preview');
    await page.getByRole('button', { name: 'Sign in' }).click();
    await expect(page.getByRole('heading', { name: 'Dashboard' })).toBeVisible({ timeout: 3000 });

    if (width === 360) {
      await page.getByRole('button', { name: 'Open admin menu' }).click();
      await expect(page.getByRole('dialog', { name: 'Admin navigation menu' })).toBeVisible();
      await page.getByRole('button', { name: 'Close admin menu' }).click();
    }

    for (const route of ADMIN_ROUTES) {
      await page.goto(route, { waitUntil: 'networkidle' });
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
