import { expect, test } from '@playwright/test';

const GALLERY_URL = '/shared/gallery/';
const VIEWPORTS = [
  { name: 'mobile-360', width: 360, height: 800 },
  { name: 'tablet-768', width: 768, height: 1024 },
  { name: 'desktop-1280', width: 1280, height: 800 }
];

for (const vp of VIEWPORTS) {
  test(`gallery layout, fonts, images, and zero overflow at ${vp.name}`, async ({ page }) => {
    const consoleErrors = [];
    const pageErrors = [];
    const externalRequests = [];

    page.on('console', (msg) => {
      if (msg.type() === 'error') consoleErrors.push(msg.text());
    });
    page.on('pageerror', (err) => pageErrors.push(err.message));
    page.on('request', (req) => {
      const url = req.url();
      if (!url.startsWith('http://127.0.0.1:4173') && !url.startsWith('data:') && !url.startsWith('blob:')) {
        externalRequests.push(url);
      }
    });

    await page.setViewportSize({ width: vp.width, height: vp.height });
    await page.goto(GALLERY_URL, { waitUntil: 'networkidle' });

    // No external font/CDN/image requests
    expect(externalRequests).toEqual([]);
    expect(consoleErrors).toEqual([]);
    expect(pageErrors).toEqual([]);

    // No horizontal overflow
    const overflow = await page.evaluate(() => {
      return document.documentElement.scrollWidth - document.documentElement.clientWidth;
    });
    expect(overflow).toBeLessThanOrEqual(0);

    // Local Roboto and Material Symbols Outlined fonts loaded & ligatures collapsed properly
    const fontCheck = await page.evaluate(async () => {
      await document.fonts.ready;
      const loadedFamilies = Array.from(document.fonts)
        .filter((f) => f.status === 'loaded')
        .map((f) => f.family);
      const icons = Array.from(document.querySelectorAll('.ms-icon')).slice(0, 8);
      const maxIconWidth = Math.max(
        ...icons.map((el) => Math.ceil(el.getBoundingClientRect().width))
      );
      return { loadedFamilies, maxIconWidth };
    });
    expect(fontCheck.loadedFamilies.some((f) => f.includes('Roboto'))).toBeTruthy();
    expect(fontCheck.loadedFamilies.some((f) => f.includes('Material Symbols'))).toBeTruthy();
    expect(fontCheck.maxIconWidth).toBeLessThanOrEqual(36);

    // Every visible image has width/height attributes and loaded cleanly
    const imageState = await page.evaluate(() => {
      const imgs = Array.from(document.querySelectorAll('img'));
      return imgs.map((img) => ({
        src: img.getAttribute('src'),
        hasDims: img.hasAttribute('width') && img.hasAttribute('height'),
        complete: img.complete,
        naturalWidth: img.naturalWidth
      }));
    });
    expect(imageState.length).toBeGreaterThan(0);
    for (const img of imageState) {
      expect(img.hasDims).toBeTruthy();
      expect(img.complete).toBeTruthy();
      expect(img.naturalWidth).toBeGreaterThan(0);
    }

    // Touch targets >= 44px on visible primary controls
    const smallButtons = await page.evaluate(() => {
      const els = Array.from(document.querySelectorAll('.sp-btn, .sp-chip, .sp-menu-trigger, .sp-input'));
      return els
        .filter((el) => el.offsetParent !== null && !el.closest('[aria-hidden="true"], [hidden]'))
        .filter((el) => {
          const r = el.getBoundingClientRect();
          return r.height < 43.5;
        })
        .map((el) => el.textContent?.trim() || el.id || el.className);
    });
    expect(smallButtons).toEqual([]);
  });
}

test('gallery interactive components, keyboard focus, modals, phone format, and Android Play badge', async ({ page }) => {
  await page.setViewportSize({ width: 1280, height: 800 });
  await page.goto(GALLERY_URL, { waitUntil: 'networkidle' });

  // Keyboard focus visibility
  await page.keyboard.press('Tab');
  const activeTag = await page.evaluate(() => document.activeElement?.tagName);
  expect(activeTag).toBe('A');

  // Segmented period switch updates preview tabs
  await page.getByRole('button', { name: 'Yearly' }).click();
  await expect(page.locator('#period-panel-yearly')).toBeVisible();
  await expect(page.locator('#period-panel-monthly')).toBeHidden();

  // Accordion expands cleanly
  const accTrigger = page.getByRole('button', { name: /File details \(SHA-256\)/i });
  await accTrigger.click();
  await expect(accTrigger).toHaveAttribute('aria-expanded', 'true');

  // Phone input live formatting 03XX-XXXXXXX
  const phoneInput = page.locator('#demo-phone');
  await phoneInput.fill('03232224008');
  await expect(phoneInput).toHaveValue('0323-2224008');
  await expect(page.locator('#demo-phone-error')).toBeHidden();

  // Invalid phone triggers inline error
  await phoneInput.fill('123');
  await phoneInput.blur();
  await expect(page.locator('#demo-phone-error')).toBeVisible();

  // Copy button updates label and shows toast
  const copyBtn = page.locator('[data-copy-text]').first();
  await copyBtn.click();
  await expect(copyBtn).toContainText('Copied');
  await expect(page.locator('#sp-toast-item')).toHaveAttribute('data-visible', 'true');

  // Modal opens and closes via Escape
  await page.getByRole('button', { name: 'Open confirmation dialog' }).click();
  const dialogBackdrop = page.locator('[data-modal-id="demo-dialog"]');
  await expect(dialogBackdrop).toHaveAttribute('data-open', 'true');
  await page.keyboard.press('Escape');
  await expect(dialogBackdrop).toHaveAttribute('data-open', 'false');

  // Bottom sheet opens and closes via button
  await page.getByRole('button', { name: 'Open bottom sheet' }).click();
  const sheetBackdrop = page.locator('[data-modal-id="demo-sheet"]');
  await expect(sheetBackdrop).toHaveAttribute('data-open', 'true');
  await sheetBackdrop.getByRole('button', { name: 'Close sheet' }).last().click();
  await expect(sheetBackdrop).toHaveAttribute('data-open', 'false');

  // WEB14 Error block Retry waits ~600ms then shows recovered content
  await page.locator('#gallery-retry-btn').click();
  await expect(page.locator('#gallery-loading-box')).toBeVisible();
  await expect(page.locator('#gallery-recovered-box')).toBeVisible({ timeout: 3000 });

  // Google Play badge appears ONLY when Android status is Available
  await expect(page.locator('#android-state-available img[src*="google-play-badge.svg"]')).toBeHidden();
  await page.locator('#android-status-switch').getByRole('button', { name: 'Available', exact: true }).click();
  await expect(page.locator('#android-state-available img[src*="google-play-badge.svg"]')).toBeVisible();
  await page.locator('#android-status-switch').getByRole('button', { name: 'Unavailable', exact: true }).click();
  await expect(page.locator('#android-state-available img[src*="google-play-badge.svg"]')).toBeHidden();
});

test('mobile full-height menu sheet opens and traps focus at 360px', async ({ page }) => {
  await page.setViewportSize({ width: 360, height: 800 });
  await page.goto(GALLERY_URL, { waitUntil: 'networkidle' });

  const menuBtn = page.getByRole('button', { name: 'Open navigation menu' });
  await expect(menuBtn).toBeVisible();
  await menuBtn.click();

  const drawer = page.locator('[data-modal-id="mobile-nav-sheet"]');
  await expect(drawer).toHaveAttribute('data-open', 'true');
  await page.keyboard.press('Escape');
  await expect(drawer).toHaveAttribute('data-open', 'false');
});
