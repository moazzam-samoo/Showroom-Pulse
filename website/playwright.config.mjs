import { defineConfig } from '@playwright/test';

export default defineConfig({
  testDir: './tests',
  timeout: 30_000,
  fullyParallel: true,
  reporter: 'list',
  use: {
    baseURL: 'http://127.0.0.1:4173',
    trace: 'on-first-retry'
  },
  webServer: {
    // the admin pages are served from dist/admin: build the preview (sample data) first
    command: 'node scripts/build.mjs --preview && node scripts/dev-site.mjs',
    url: 'http://127.0.0.1:4173/shared/gallery/',
    reuseExistingServer: !process.env.CI,
    timeout: 120_000
  }
});
