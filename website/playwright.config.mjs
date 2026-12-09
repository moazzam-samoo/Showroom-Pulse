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
    command: 'node scripts/dev-site.mjs',
    url: 'http://127.0.0.1:4173/shared/gallery/',
    reuseExistingServer: !process.env.CI,
    timeout: 20_000
  }
});
