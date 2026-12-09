// Live data source (production build): reads the public Firestore documents over REST
// and sends the contact flow with an anonymous login (plan §11 row 7, §12.3, §12.6).
// `npm run build` copies this file over js/data-source.js. Never falls back to sample data:
// a failed read throws, and the page shows its "temporarily unavailable" state.

import { FIREBASE_PROJECT_ID, SITE_INFO } from './site-config.js';
import { escapeHtml, toE164Pk } from './util.js';

export const IS_PREVIEW = false;

export function getStateFlag() {
  return '';
}

const ROOT = `projects/${FIREBASE_PROJECT_ID}/databases/(default)/documents`;
const BASE = `https://firestore.googleapis.com/v1/${ROOT}`;
const CACHE_MS = 10 * 60 * 1000;
const PERIODS = [
  { id: 'monthly', key: 'monthly', label: 'Monthly', suffix: '/month' },
  { id: '6months', key: 'sixMonths', label: '6 Months', suffix: '/6 months' },
  { id: 'yearly', key: 'yearly', label: 'Yearly', suffix: '/year' }
];

// ---- Firestore REST values ----

function decodeValue(v) {
  if (!v || typeof v !== 'object') return null;
  if ('stringValue' in v) return v.stringValue;
  if ('integerValue' in v) return Number(v.integerValue);
  if ('doubleValue' in v) return Number(v.doubleValue);
  if ('booleanValue' in v) return v.booleanValue;
  if ('timestampValue' in v) return new Date(v.timestampValue);
  if ('nullValue' in v) return null;
  if ('arrayValue' in v) return (v.arrayValue.values || []).map(decodeValue);
  if ('mapValue' in v) return decodeFields(v.mapValue.fields || {});
  return null;
}

function decodeFields(fields) {
  const out = {};
  for (const [k, v] of Object.entries(fields || {})) out[k] = decodeValue(v);
  return out;
}

function encodeValue(v) {
  if (v === null || v === undefined) return { nullValue: null };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  return { stringValue: String(v) };
}

function encodeFields(obj) {
  const out = {};
  for (const [k, v] of Object.entries(obj)) out[k] = encodeValue(v);
  return out;
}

function offlineError() {
  return Object.assign(new Error('offline'), { code: 'offline' });
}

async function fetchJson(url, init) {
  let res;
  try {
    res = await fetch(url, init);
  } catch {
    throw offlineError();
  }
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const err = new Error(data.error?.status || data.error?.message || `HTTP ${res.status}`);
    err.status = res.status;
    err.firestoreStatus = data.error?.status || '';
    throw err;
  }
  return data;
}

// Reads are cached in sessionStorage for 10 minutes (Spark quota, plan §11 row 8).
async function getDoc(path) {
  const cacheKey = `sp_live_${path}`;
  try {
    const hit = JSON.parse(sessionStorage.getItem(cacheKey) || 'null');
    if (hit && Date.now() - hit.at < CACHE_MS) return hit.doc;
  } catch { /* no cache */ }
  let doc;
  try {
    const data = await fetchJson(`${BASE}/${path}`, { cache: 'no-store' });
    doc = { id: data.name.split('/').pop(), ...decodeFields(data.fields) };
  } catch (err) {
    if (err.status === 404) doc = null;
    else throw err;
  }
  try { sessionStorage.setItem(cacheKey, JSON.stringify({ at: Date.now(), doc })); } catch { /* full */ }
  return doc;
}

async function listDocs(collection) {
  const cacheKey = `sp_live_list_${collection}`;
  try {
    const hit = JSON.parse(sessionStorage.getItem(cacheKey) || 'null');
    if (hit && Date.now() - hit.at < CACHE_MS) return hit.docs;
  } catch { /* no cache */ }
  const docs = [];
  let pageToken = '';
  do {
    const url = `${BASE}/${collection}?pageSize=100${pageToken ? `&pageToken=${encodeURIComponent(pageToken)}` : ''}`;
    const data = await fetchJson(url, { cache: 'no-store' });
    for (const d of data.documents || []) docs.push({ id: d.name.split('/').pop(), ...decodeFields(d.fields) });
    pageToken = data.nextPageToken || '';
  } while (pageToken);
  try { sessionStorage.setItem(cacheKey, JSON.stringify({ at: Date.now(), docs })); } catch { /* full */ }
  return docs;
}

// ---- Site info and WhatsApp ----

let billingPromise;
function loadBilling() {
  billingPromise ||= getDoc('billing/config').then((d) => d || {});
  return billingPromise;
}

export async function loadSiteInfo() {
  const info = { ...SITE_INFO };
  try {
    const billing = await loadBilling();
    const e164 = toE164Pk(billing.whatsapp);
    if (e164) {
      const local = `0${e164.slice(2)}`;
      info.whatsappE164 = e164;
      info.whatsappDisplay = `${local.slice(0, 4)}-${local.slice(4)}`;
    }
  } catch { /* keep the default number */ }
  return info;
}

// ---- Plans (plans/* + billing/config) ----

function countLabel(n, one, many) {
  const v = Number(n) || 0;
  return `${v} ${v === 1 ? one : many}`;
}

export async function loadPlans() {
  const [billing, plans] = await Promise.all([loadBilling(), listDocs('plans')]);
  const extensions = billing.extensions || {};
  const cloudTiers = plans
    .filter((p) => p.active === true && p.prices && PERIODS.some((x) => Number(p.prices[x.key]) > 0))
    .sort((a, b) => (Number(a.order) || 0) - (Number(b.order) || 0))
    .map((p) => ({
      id: p.id,
      name: escapeHtml(p.name || p.id),
      popular: p.popular === true,
      summary: escapeHtml(p.summary || ''),
      prices: Object.fromEntries(PERIODS.map((x) => [x.id, Number(p.prices[x.key]) || 0])),
      phones: countLabel(p.phones ?? 1, 'owner phone', 'owner phones'),
      branches: countLabel(p.branches ?? 1, 'branch', 'branches'),
      staff: countLabel(p.staff ?? 2, 'staff login', 'staff logins'),
      support: p.support === 'priority' ? 'Priority support' : 'Standard support'
    }));
  const lifetimePrice = Number(billing.lifetimePricePkr) || 0;
  return {
    trialDays: Number(billing.trialDays) || 15,
    lifetimeDiscountPct: Number(billing.lifetimeDiscountPercent) || 0,
    lifetime: {
      name: 'Windows Lifetime',
      // 0 = not set yet: the page says "Ask for the price", never a sample price
      pricePkr: lifetimePrice,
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
      { duration: '1 month', pricePkr: Number(extensions.monthly) || 0, note: 'Short extension for single-PC licenses' },
      { duration: '6 months', pricePkr: Number(extensions.sixMonths) || 0, note: 'Half-year license renewal' },
      { duration: '1 year', pricePkr: Number(extensions.yearly) || 0, note: 'Full-year license extension' }
    ],
    periods: PERIODS.map(({ id, label, suffix }) => ({ id, label, suffix })),
    cloudTiers
  };
}

export async function loadPaymentAccounts() {
  const b = await loadBilling();
  const accounts = [];
  if (b.jazzCash) accounts.push({ method: 'JazzCash', title: escapeHtml(b.jazzCashTitle || ''), number: escapeHtml(b.jazzCash) });
  if (b.easyPaisa) accounts.push({ method: 'EasyPaisa', title: escapeHtml(b.easyPaisaTitle || ''), number: escapeHtml(b.easyPaisa) });
  if (b.accountNumber || b.iban) {
    accounts.push({
      method: escapeHtml(b.bankName ? `Bank transfer (${b.bankName})` : 'Bank transfer'),
      title: escapeHtml(b.accountTitle || ''),
      number: escapeHtml([b.accountNumber, b.iban].filter(Boolean).join(' · '))
    });
  }
  return accounts;
}

// ---- Windows releases (windows_releases/* + windows_release_channels/stable-x64) ----

function formatDate(d) {
  if (!(d instanceof Date) || Number.isNaN(d.getTime())) return '';
  return d.toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'Asia/Karachi' });
}

function toRelease(doc, activeId) {
  const notes = doc.notes || {};
  const list = (items) => (Array.isArray(items) ? items.map(escapeHtml) : []);
  const fileName = String(doc.url || '').split('/').pop() || '';
  return {
    id: doc.id,
    version: escapeHtml(doc.version),
    build: Number(doc.build) || 0,
    isLatest: doc.id === activeId,
    date: formatDate(doc.releasedAt),
    platform: 'Windows 10/11 x64',
    fileName: escapeHtml(decodeURIComponent(fileName)),
    url: doc.id === activeId && /^https:\/\//.test(doc.url || '') ? doc.url : '',
    size: doc.sizeBytes ? `${Math.round(Number(doc.sizeBytes) / (1024 * 1024))} MB` : '',
    sha256: escapeHtml(doc.sha256 || ''),
    summary: escapeHtml(doc.summary || ''),
    whatsNew: list(notes.whatsNew),
    fixes: list(notes.fixes),
    beforeUpdating: list(notes.beforeUpdating)
  };
}

export async function loadReleases() {
  const [channel, docs] = await Promise.all([
    getDoc('windows_release_channels/stable-x64'),
    listDocs('windows_releases')
  ]);
  const activeId = channel?.activeReleaseId || null;
  return docs
    .filter((d) => d.status === 'published')
    .map((d) => toRelease(d, activeId))
    .sort((a, b) => b.build - a.build);
}

export async function loadLatestRelease() {
  const list = await loadReleases();
  return list.find((r) => r.isLatest) || null;
}

// ---- Android (site_public/android) ----

export async function loadAndroid() {
  try {
    const d = await getDoc('site_public/android');
    const status = ['available', 'unavailable', 'comingSoon'].includes(d?.status) ? d.status : 'comingSoon';
    const playUrl = /^https:\/\/play\.google\.com\//.test(d?.playUrl || '') ? d.playUrl : SITE_INFO.playStoreUrl;
    return { status, playUrl };
  } catch {
    return { status: 'comingSoon', playUrl: SITE_INFO.playStoreUrl };
  }
}

// ---- Page text published from the Website Admin (site_public/<page>) ----

export async function loadPageContent(slug) {
  if (!/^[a-z-]+$/.test(slug)) return null;
  return getDoc(`site_public/${slug}`);
}

// ---- Contact flow ----

let apiKeyPromise;
function apiKey() {
  apiKeyPromise ||= fetchJson('/__/firebase/init.json', { cache: 'no-store' }).then((c) => {
    if (c.projectId !== FIREBASE_PROJECT_ID || !c.apiKey) throw new Error('unavailable');
    return c.apiKey;
  });
  return apiKeyPromise;
}

// One anonymous login per browser tab (the rules tie a request to its creator).
async function anonymousLogin() {
  try {
    const saved = JSON.parse(sessionStorage.getItem('sp_anon') || 'null');
    if (saved && saved.expiresAt > Date.now() + 60000) return saved;
  } catch { /* none */ }
  const key = await apiKey();
  const data = await fetchJson(`https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=${encodeURIComponent(key)}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ returnSecureToken: true })
  });
  const login = { uid: data.localId, idToken: data.idToken, expiresAt: Date.now() + Number(data.expiresIn || 3600) * 1000 };
  try { sessionStorage.setItem('sp_anon', JSON.stringify(login)); } catch { /* memory only */ }
  return login;
}

function newId() {
  const bytes = crypto.getRandomValues(new Uint8Array(10));
  return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
}

function trimmed(value, max) {
  return String(value || '').trim().slice(0, max);
}

/**
 * The request and its lock go in one commit (rules: one open request per WhatsApp
 * number / per PC). Trial, Lifetime and extension with a PC ID → license_requests;
 * the rest → contact_requests. Resolves 'done' or 'duplicate'.
 */
export async function sendRequest(answers) {
  const phone = toE164Pk(answers.phone);
  if (!phone) throw Object.assign(new Error('invalid phone'), { code: 'error' });
  const login = await anonymousLogin();
  const id = newId();
  const isLicense = ['trial', 'lifetime', 'extend'].includes(answers.topic) && answers.pcId;

  let collection;
  let lockCollection;
  let lockId;
  let fields;
  if (isLicense) {
    collection = 'license_requests';
    lockCollection = 'license_request_locks';
    lockId = answers.pcId.trim().toUpperCase();
    fields = {
      uid: login.uid,
      kind: answers.topic,
      pcId: lockId,
      pcSource: answers.pcFromApp ? 'app' : 'typed',
      name: trimmed(answers.name, 80),
      showroom: trimmed(answers.showroom, 120),
      phone,
      status: 'pending'
    };
    if (answers.topic === 'lifetime' && Number(answers.pricePkr) > 0) fields.pricePkr = Number(answers.pricePkr);
    if (trimmed(answers.city, 60)) fields.city = trimmed(answers.city, 60);
  } else {
    collection = 'contact_requests';
    lockCollection = 'contact_request_locks';
    lockId = phone;
    fields = {
      uid: login.uid,
      topic: answers.topic || 'other',
      name: trimmed(answers.name, 80),
      showroom: trimmed(answers.showroom, 120),
      phone,
      status: 'new'
    };
    if (trimmed(answers.message, 500)) fields.message = trimmed(answers.message, 500);
    if (trimmed(answers.city, 60)) fields.city = trimmed(answers.city, 60);
  }

  const writes = [
    {
      update: { name: `${ROOT}/${collection}/${id}`, fields: encodeFields(fields) },
      currentDocument: { exists: false },
      updateTransforms: [{ fieldPath: 'createdAt', setToServerValue: 'REQUEST_TIME' }]
    },
    {
      update: { name: `${ROOT}/${lockCollection}/${lockId}`, fields: encodeFields({ requestId: id, uid: login.uid }) },
      currentDocument: { exists: false }
    }
  ];
  try {
    await fetchJson(`${BASE}:commit`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${login.idToken}` },
      body: JSON.stringify({ writes })
    });
    return 'done';
  } catch (err) {
    if (err.code === 'offline') throw err;
    // the lock already exists: a request for this number / PC is still open
    if (err.firestoreStatus === 'FAILED_PRECONDITION' || err.firestoreStatus === 'ALREADY_EXISTS'
      || err.firestoreStatus === 'PERMISSION_DENIED') return 'duplicate';
    throw Object.assign(err, { code: 'error' });
  }
}

// Authored by: Moazzam Samoo
