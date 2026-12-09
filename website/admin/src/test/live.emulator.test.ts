// The production data layer (src/data/live) against the Auth + Firestore emulators
// with the real firebase/firestore.rules. Run: cd firebase/rules_test && npm run test:admin
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

const PROJECT = 'demo-showroom';
const FS = `http://127.0.0.1:8085/v1/projects/${PROJECT}/databases/(default)/documents`;
const AUTH = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const realFetch = globalThis.fetch;

// Hosting's init.json does not exist in a test: answer it here.
vi.stubGlobal('fetch', (input: RequestInfo | URL, init?: RequestInit) => {
  if (String(input) === '/__/firebase/init.json') {
    return Promise.resolve(new Response(JSON.stringify({ projectId: PROJECT, apiKey: 'fake-key', authDomain: 'localhost' })));
  }
  return realFetch(input, init);
});

type Live = typeof import('../data/live');
let live: Live;

function enc(v: unknown): unknown {
  if (v === null) return { nullValue: null };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(enc) } };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return { integerValue: String(v) };
  if (typeof v === 'object') {
    return { mapValue: { fields: Object.fromEntries(Object.entries(v as object).map(([k, x]) => [k, enc(x)])) } };
  }
  return { stringValue: String(v) };
}

// Seeds as the emulator's owner (no rules), like the License Manager's service account.
async function seed(path: string, data: Record<string, unknown>) {
  const res = await realFetch(`${FS}/${path}`, {
    method: 'PATCH',
    headers: { Authorization: 'Bearer owner', 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields: Object.fromEntries(Object.entries(data).map(([k, v]) => [k, enc(v)])) })
  });
  if (!res.ok) throw new Error(`seed ${path}: ${res.status} ${await res.text()}`);
}

async function read(path: string) {
  const res = await realFetch(`${FS}/${path}`, { headers: { Authorization: 'Bearer owner' } });
  return res.status === 404 ? null : ((await res.json()) as { fields: Record<string, Record<string, unknown>> });
}

async function user(email: string, claims: Record<string, unknown>) {
  const res = await realFetch(`${AUTH}/accounts:signUp?key=fake-key`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'secret-123', returnSecureToken: true })
  });
  const { localId } = (await res.json()) as { localId: string };
  await realFetch(`${AUTH}/projects/${PROJECT}/accounts:update`, {
    method: 'POST',
    headers: { Authorization: 'Bearer owner', 'Content-Type': 'application/json' },
    body: JSON.stringify({ localId, customAttributes: JSON.stringify(claims) })
  });
}

const ARTIFACT = {
  version: '1.0.7', build: 7, arch: 'x64', url: 'https://github.com/example/releases/download/v1.0.7/ShowroomPulse_Setup_1.0.7.exe',
  sizeBytes: 30408704, sha256: 'a'.repeat(64), manifest: 'm', signature: 's', minSupportedBuild: 1, verified: true,
  verifiedAt: new Date()
};

beforeAll(async () => {
  await realFetch(`http://127.0.0.1:9099/emulator/v1/projects/${PROJECT}/accounts`, { method: 'DELETE' });
  await user('owner@example.com', { websitePublisher: true });
  await user('editor@example.com', { websiteEditor: true });
  await user('showroom@example.com', { ws: 'ws-1', role: 'authority' });
  live = await import('../data/live');
});

beforeEach(async () => {
  await realFetch(`http://127.0.0.1:8085/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, { method: 'DELETE' });
  await seed('windows_release_artifacts/r-106', { ...ARTIFACT, version: '1.0.6', build: 6 });
  await seed('windows_release_artifacts/r-107', ARTIFACT);
  await seed('windows_releases/r-106', { ...ARTIFACT, version: '1.0.6', build: 6, status: 'published', summary: 'Old', auditId: 'old' });
  await seed('windows_release_channels/stable-x64', { activeReleaseId: 'r-106', revision: 3, auditId: 'old' });
  await live.sessionRepo.signIn('owner@example.com', 'secret-123');
});

describe('session', () => {
  it('a publisher signs in as Owner, an editor as Editor', async () => {
    expect((await live.sessionRepo.signIn('owner@example.com', 'secret-123')).role).toBe('Owner');
    expect((await live.sessionRepo.signIn('editor@example.com', 'secret-123')).role).toBe('Editor');
  });

  it('an account without a website role is refused and signed out', async () => {
    await expect(live.sessionRepo.signIn('showroom@example.com', 'secret-123')).rejects.toThrow(/no Website Admin access/);
    expect(live.sessionRepo.getSession()).toBeNull();
  });

  it('a wrong password says so without details', async () => {
    await expect(live.sessionRepo.signIn('owner@example.com', 'wrong')).rejects.toThrow('Email or password is not correct.');
  });
});

describe('releases', () => {
  async function draft107() {
    return live.releaseRepo.saveDraft({
      id: 'new', version: '1.0.7', build: 7, title: 'Showroom Pulse 1.0.7', minimumSupportedBuild: 1,
      installerId: 'r-107', summary: 'Update pill', whatsNew: ['Update pill'], fixes: [], beforeUpdating: []
    });
  }

  it('draft → publish: release, channel and audit written together; old one becomes Previous', async () => {
    const draft = await draft107();
    expect(draft.status).toBe('Draft');
    const published = await live.releaseRepo.publish(draft.id);
    expect(published.id).toBe('r-107');
    expect(published.status).toBe('Published');

    const channel = await read('windows_release_channels/stable-x64');
    expect(channel?.fields.activeReleaseId).toEqual({ stringValue: 'r-107' });
    expect(channel?.fields.revision).toEqual({ integerValue: '4' });
    expect(await read(`windows_release_drafts/${draft.id}`)).toBeNull();

    const list = await live.releaseRepo.list();
    expect(list.find((r) => r.id === 'r-106')?.status).toBe('Previous');
    const activity = await live.activityRepo.list();
    expect(activity[0].title).toBe('Published release r-107');
    expect(activity[0].actor).toBe('owner@example.com');
  });

  it('a duplicate version cannot be drafted; a version that differs from the installer cannot be published', async () => {
    await expect(live.releaseRepo.saveDraft({ id: 'new', version: '1.0.6' })).rejects.toThrow(/already exists/);
    const wrong = await live.releaseRepo.saveDraft({ id: 'new', version: '1.0.8', build: 8, installerId: 'r-107' });
    await expect(live.releaseRepo.publish(wrong.id)).rejects.toThrow(/installer is version 1.0.7/);
  });

  it('an editor can draft but not publish', async () => {
    await live.sessionRepo.signIn('editor@example.com', 'secret-123');
    const draft = await draft107();
    await expect(live.releaseRepo.publish(draft.id)).rejects.toThrow();
    const channel = await read('windows_release_channels/stable-x64');
    expect(channel?.fields.activeReleaseId).toEqual({ stringValue: 'r-106' });
  });

  it('withdraw the offered release falls back to the chosen previous one', async () => {
    const draft = await draft107();
    await live.releaseRepo.publish(draft.id);
    const withdrawn = await live.releaseRepo.withdraw('r-107', 'Setup fails on Windows 10', '1.0.6');
    expect(withdrawn.status).toBe('Withdrawn');
    const channel = await read('windows_release_channels/stable-x64');
    expect(channel?.fields.activeReleaseId).toEqual({ stringValue: 'r-106' });
    expect(channel?.fields.withdrawalReason).toEqual({ stringValue: 'Setup fails on Windows 10' });
  });
});

describe('website content and Android', () => {
  it('Android status is published with its audit', async () => {
    const saved = await live.androidRepo.publish({
      status: 'available', playUrl: 'https://play.google.com/store/apps/details?id=com.showroompulse.mobile'
    });
    expect(saved.status).toBe('available');
    await expect(
      live.androidRepo.publish({ status: 'available', playUrl: 'https://evil.example/app' })
    ).rejects.toThrow(/Google Play/);
  });

  it('page draft → publish', async () => {
    const page = await live.contentRepo.getPage('home');
    const draft = await live.contentRepo.saveDraft({ ...page!, headline: 'Your showroom, in one place.' });
    expect(draft.status).toBe('Draft');
    const published = await live.contentRepo.publish('home');
    expect(published.status).toBe('Published');
    expect((await read('site_public/home'))?.fields.headline).toEqual({ stringValue: 'Your showroom, in one place.' });
  });
});

describe('support inbox', () => {
  it('lists contact requests and closing one frees its WhatsApp number', async () => {
    await seed('contact_requests/c-1', {
      uid: 'anon-1', topic: 'help', name: 'Ali', showroom: 'Ali Motors', phone: '923001234567',
      message: 'Setup does not open', status: 'new', createdAt: new Date()
    });
    await seed('contact_request_locks/923001234567', { requestId: 'c-1', uid: 'anon-1' });
    const list = await live.supportRepo.list();
    expect(list[0]).toMatchObject({ id: 'c-1', whatsapp: '0300-1234567', topic: 'Help with install or update', status: 'New' });
    const closed = await live.supportRepo.updateStatus('c-1', 'Closed');
    expect(closed.status).toBe('Closed');
    expect(await read('contact_request_locks/923001234567')).toBeNull();
  });

  it('closing an old request keeps the lock of a newer one', async () => {
    await seed('contact_requests/c-old', {
      uid: 'anon-1', topic: 'help', name: 'Ali', phone: '923001234567', status: 'open', createdAt: new Date()
    });
    await seed('contact_request_locks/923001234567', { requestId: 'c-new', uid: 'anon-2' });
    await live.supportRepo.updateStatus('c-old', 'Closed');
    expect(await read('contact_request_locks/923001234567')).not.toBeNull();
  });

  it('license requests show in the same inbox, newest first; closing frees the PC for a new request', async () => {
    const pc = 'E5B8A756-64CE-40C9-9846-745D225D9E8C';
    await seed('contact_requests/c-1', {
      uid: 'anon-1', topic: 'help', name: 'Ali', phone: '923001234567', status: 'new', createdAt: new Date(Date.now() - 60000)
    });
    await seed('license_requests/l-1', {
      uid: 'anon-2', kind: 'trial', pcId: pc, pcSource: 'typed', name: 'Bilal', showroom: 'Bilal Autos',
      phone: '923211234567', city: 'Hyderabad', status: 'pending', createdAt: new Date()
    });
    await seed(`license_request_locks/${pc}`, { requestId: 'l-1', uid: 'anon-2' });
    const list = await live.supportRepo.list();
    expect(list.map((t) => t.id)).toEqual(['license:l-1', 'c-1']);
    expect(list[0]).toMatchObject({
      source: 'license', status: 'New', pcId: pc, whatsapp: '0321-1234567', topic: 'Free 15-day trial (license request)'
    });
    const closed = await live.supportRepo.updateStatus('license:l-1', 'Closed');
    expect(closed).toMatchObject({ id: 'license:l-1', status: 'Closed' });
    expect((await read('license_requests/l-1'))?.fields.status).toEqual({ stringValue: 'closed' });
    expect(await read(`license_request_locks/${pc}`)).toBeNull();
  });

  it('activity lists requests received under Support', async () => {
    await seed('license_requests/l-3', {
      uid: 'anon-2', kind: 'trial', pcId: 'E5B8A756-64CE-40C9-9846-745D225D9E8C', pcSource: 'typed', name: 'Bilal',
      showroom: 'Bilal Autos', phone: '923211234567', status: 'pending', createdAt: new Date()
    });
    const items = await live.activityRepo.list();
    expect(items[0]).toMatchObject({ action: 'Support', title: 'Request received: Free 15-day trial (license request)', actor: 'Bilal (Bilal Autos)' });
  });

  it('an approved license request cannot be reopened from the admin', async () => {
    await seed('license_requests/l-2', {
      uid: 'anon-2', kind: 'trial', pcId: 'E5B8A756-64CE-40C9-9846-745D225D9E8C', pcSource: 'app', name: 'Bilal',
      phone: '923211234567', status: 'approved', createdAt: new Date()
    });
    await expect(live.supportRepo.updateStatus('license:l-2', 'Open')).rejects.toThrow(/License Manager/);
  });
});

// Authored by: Moazzam Samoo
