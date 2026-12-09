// Data source for the dev server and `npm run build:preview`: sample data with the
// ?state= switches the design review uses. `npm run build` replaces this file with
// data-live.js (Firebase over REST), so no sample data reaches production (plan §12.6).
//
// Both files export the same functions; pages import only from here.

import {
  getAndroidStatus,
  getStateFlag as sampleStateFlag,
  mockAsync,
  PAYMENT_ACCOUNTS,
  PLANS,
  RELEASES,
  SITE_INFO
} from './fixtures.js';

export const IS_PREVIEW = true;

/** UI states the design review switches with ?state= (loading, error, empty, offline, duplicate…). */
export function getStateFlag() {
  return sampleStateFlag();
}

export async function loadSiteInfo() {
  return { ...SITE_INFO };
}

export async function loadPlans() {
  // the plans page simulates its own Cloud error with ?state=error
  return mockAsync(() => PLANS, 400);
}

export async function loadPaymentAccounts() {
  return PAYMENT_ACCOUNTS;
}

export async function loadReleases() {
  if (getStateFlag() === 'error') throw new Error('unavailable');
  return mockAsync(() => (getStateFlag() === 'empty' ? [] : RELEASES), 400);
}

/** The release the stable channel offers, or null when none is published. */
export async function loadLatestRelease() {
  const list = await loadReleases();
  return list.find((r) => r.isLatest) || null;
}

export async function loadAndroid() {
  return { status: getAndroidStatus(), playUrl: SITE_INFO.playStoreUrl };
}

/** Text published from the Website Admin (site_public/<page>); preview keeps the page as written. */
export async function loadPageContent(_slug) {
  return null;
}

/**
 * Sends the contact flow. Resolves 'done' or 'duplicate'; throws an Error with
 * code 'offline' or 'error'.
 */
export async function sendRequest(_answers) {
  const flag = getStateFlag();
  await mockAsync(() => true, 600);
  if (flag === 'offline') throw Object.assign(new Error('offline'), { code: 'offline' });
  if (flag === 'error') throw Object.assign(new Error('error'), { code: 'error' });
  return flag === 'duplicate' ? 'duplicate' : 'done';
}

// Authored by: Moazzam Samoo
