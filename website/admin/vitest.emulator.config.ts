// Runs src/test/live.emulator.test.ts against the Auth + Firestore emulators
// (started by firebase/rules_test: npm run test:admin).
import path from 'node:path';
import { defineConfig } from 'vitest/config';

export default defineConfig({
  resolve: {
    alias: { '@data-impl': path.resolve(__dirname, 'src/data/live') }
  },
  test: {
    environment: 'node',
    include: ['src/test/*.emulator.test.ts'],
    testTimeout: 30000,
    env: { VITE_FIREBASE_EMULATOR: '1' }
  }
});
