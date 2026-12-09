// Live data layer for the Website Admin (production build, plan Phase 3.4).
// Firebase Auth (email + password, `websitePublisher` / `websiteEditor` claims set by
// the developer's AuthAdmin) and Firestore with the rules in firebase/firestore.rules.
// Every public change is one transaction/batch with its site_publish_audit event.
import { initializeApp, type FirebaseApp } from 'firebase/app';
import {
  connectAuthEmulator,
  getAuth,
  onAuthStateChanged,
  sendPasswordResetEmail,
  signInWithEmailAndPassword,
  signOut as fbSignOut,
  type Auth,
  type User
} from 'firebase/auth';
import {
  collection,
  connectFirestoreEmulator,
  doc,
  getDoc,
  getDocs,
  getFirestore,
  limit,
  orderBy,
  query,
  runTransaction,
  serverTimestamp,
  Timestamp,
  where,
  writeBatch,
  type DocumentData,
  type Firestore
} from 'firebase/firestore';
import type {
  ActivityRepo,
  AndroidRepo,
  ContentRepo,
  MediaRepo,
  PlansRepo,
  ReleaseRepo,
  SessionRepo,
  SupportRepo
} from '../repos';
import type {
  ActivityItem,
  AdminSession,
  ContentPage,
  MediaItem,
  PlanTier,
  Release,
  SupportStatus,
  SupportTicket,
  VerifiedInstaller
} from '../types';

export const CHANNEL = 'stable-x64';
export const IS_PREVIEW = false;
export function resetSampleData(): void {
  /* nothing: there is no sample data in production */
}

// ---- Firebase setup (config from Hosting's /__/firebase/init.json) ----

let ready: Promise<{ app: FirebaseApp; auth: Auth; db: Firestore }> | null = null;

function firebase() {
  ready ||= fetch('/__/firebase/init.json', { cache: 'no-store' })
    .then((r) => {
      if (!r.ok) throw new Error('Firebase settings could not load. Open the admin from the website address.');
      return r.json();
    })
    .then((config) => {
      const app = initializeApp(config);
      const auth = getAuth(app);
      const db = getFirestore(app);
      // only the emulator test sets this (firebase/rules_test: npm run test:admin)
      if (import.meta.env.VITE_FIREBASE_EMULATOR) {
        connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
        connectFirestoreEmulator(db, '127.0.0.1', 8085);
      }
      return { app, auth, db };
    });
  return ready;
}

async function db() {
  return (await firebase()).db;
}

async function currentUser(): Promise<User> {
  const user = (await firebase()).auth.currentUser;
  if (!user) throw new Error('Your session ended. Sign in again.');
  return user;
}

// ---- Formatting ----

function toDate(v: unknown): Date | null {
  if (v instanceof Timestamp) return v.toDate();
  if (v instanceof Date) return v;
  return null;
}

export function formatWhen(v: unknown): string {
  const d = toDate(v);
  if (!d) return '';
  return d.toLocaleString('en-GB', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
    timeZone: 'Asia/Karachi'
  });
}

function formatDay(v: unknown): string {
  const d = toDate(v);
  return d ? d.toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'Asia/Karachi' }) : '';
}

function mb(bytes: unknown): string {
  const n = Number(bytes);
  return n > 0 ? `${Math.round(n / (1024 * 1024))} MB` : '';
}

function fileNameOf(url: unknown): string {
  const last = String(url || '').split('/').pop() || '';
  try {
    return decodeURIComponent(last);
  } catch {
    return last;
  }
}

function strings(v: unknown): string[] {
  return Array.isArray(v) ? v.map((x) => String(x)) : [];
}

// ---- Session ----

const ROLE_ERROR = 'This account has no Website Admin access. Ask the developer to give it the website role.';

async function sessionFor(user: User, refresh = false): Promise<AdminSession | null> {
  const token = await user.getIdTokenResult(refresh);
  const role = token.claims.websitePublisher === true ? 'Owner' : token.claims.websiteEditor === true ? 'Editor' : null;
  if (!role) return null;
  return { email: user.email || '', role, signedInAt: formatWhen(new Date(token.authTime)) };
}

let lastSession: AdminSession | null = null;

export const sessionRepo: SessionRepo = {
  getSession() {
    return lastSession;
  },
  async restore() {
    const { auth } = await firebase();
    const user = await new Promise<User | null>((resolve) => {
      const stop = onAuthStateChanged(auth, (u) => {
        stop();
        resolve(u);
      });
    });
    lastSession = user ? await sessionFor(user) : null;
    return lastSession;
  },
  async signIn(email, password) {
    const { auth } = await firebase();
    // a new sign-in replaces the old login even when it fails
    lastSession = null;
    let user: User;
    try {
      user = (await signInWithEmailAndPassword(auth, email.trim(), password)).user;
    } catch (err) {
      const code = (err as { code?: string }).code || '';
      if (code === 'auth/too-many-requests') throw new Error('Too many attempts. Wait a few minutes and try again.');
      if (code === 'auth/network-request-failed') throw new Error('No internet connection. Try again when you are online.');
      throw new Error('Email or password is not correct.');
    }
    const session = await sessionFor(user, true);
    if (!session) {
      await fbSignOut(auth);
      throw new Error(ROLE_ERROR);
    }
    lastSession = session;
    return session;
  },
  async recoverPassword(email) {
    const { auth } = await firebase();
    // the answer never says whether the address has an account
    await sendPasswordResetEmail(auth, email.trim()).catch(() => undefined);
  },
  async signOut() {
    const { auth } = await firebase();
    lastSession = null;
    await fbSignOut(auth);
  }
};

// ---- Releases ----

function releaseFromPublished(id: string, d: DocumentData, activeId: string | null): Release {
  const notes = (d.notes || {}) as Record<string, unknown>;
  const status: Release['status'] =
    d.status === 'withdrawn' ? 'Withdrawn' : id === activeId ? 'Published' : 'Previous';
  return {
    id,
    version: String(d.version || ''),
    build: Number(d.build) || 0,
    title: String(d.title || `Showroom Pulse v${d.version}`),
    minimumSupportedBuild: Number(d.minSupportedBuild) || 0,
    status,
    date: formatDay(d.releasedAt),
    installerId: id,
    fileName: fileNameOf(d.url),
    size: mb(d.sizeBytes),
    sha256: String(d.sha256 || ''),
    summary: String(d.summary || ''),
    whatsNew: strings(notes.whatsNew),
    fixes: strings(notes.fixes),
    beforeUpdating: strings(notes.beforeUpdating),
    withdrawnReason: d.withdrawnReason ? String(d.withdrawnReason) : undefined,
    timeline: []
  };
}

function releaseFromDraft(id: string, d: DocumentData): Release {
  return {
    id,
    version: String(d.version || ''),
    build: Number(d.build) || 0,
    title: String(d.title || ''),
    minimumSupportedBuild: Number(d.minimumSupportedBuild) || 0,
    status: 'Draft',
    date: formatDay(d.updatedAt),
    installerId: d.installerId || undefined,
    fileName: d.fileName || undefined,
    size: d.size || undefined,
    sha256: d.sha256 || undefined,
    summary: String(d.summary || ''),
    whatsNew: strings(d.whatsNew),
    fixes: strings(d.fixes),
    beforeUpdating: strings(d.beforeUpdating),
    timeline: []
  };
}

async function timelineFor(id: string): Promise<Release['timeline']> {
  // equality filter only (no composite index needed); newest first here
  const snap = await getDocs(query(collection(await db(), 'site_publish_audit'), where('target', '==', id), limit(50))).catch(
    () => null
  );
  const me = (await firebase()).auth.currentUser;
  return (snap?.docs || [])
    .map((e) => e.data())
    .sort((a, b) => (toDate(b.at)?.getTime() || 0) - (toDate(a.at)?.getTime() || 0))
    .map((e) => ({
      at: formatWhen(e.at),
      actor: e.actor === me?.uid ? me?.email || 'You' : String(e.actor || ''),
      summary: actionLabel(String(e.action || ''))
    }));
}

async function allReleases(): Promise<Release[]> {
  const store = await db();
  const [channel, published, drafts] = await Promise.all([
    getDoc(doc(store, 'windows_release_channels', CHANNEL)),
    getDocs(collection(store, 'windows_releases')),
    getDocs(collection(store, 'windows_release_drafts'))
  ]);
  const activeId = (channel.data()?.activeReleaseId as string | null) ?? null;
  return [
    ...drafts.docs.map((d) => releaseFromDraft(d.id, d.data())),
    ...published.docs.map((d) => releaseFromPublished(d.id, d.data(), activeId)).sort((a, b) => b.build - a.build)
  ];
}

const DRAFT_FIELDS = [
  'version', 'build', 'title', 'minimumSupportedBuild', 'installerId', 'fileName', 'size', 'sha256',
  'summary', 'whatsNew', 'fixes', 'beforeUpdating'
] as const;

export const releaseRepo: ReleaseRepo = {
  list: allReleases,
  async getById(id) {
    const store = await db();
    const draft = await getDoc(doc(store, 'windows_release_drafts', id));
    if (draft.exists()) return { ...releaseFromDraft(id, draft.data()), timeline: await timelineFor(id) };
    const [rel, channel] = await Promise.all([
      getDoc(doc(store, 'windows_releases', id)),
      getDoc(doc(store, 'windows_release_channels', CHANNEL))
    ]);
    if (!rel.exists()) return null;
    return {
      ...releaseFromPublished(id, rel.data(), (channel.data()?.activeReleaseId as string | null) ?? null),
      timeline: await timelineFor(id)
    };
  },
  async listVerifiedInstallers() {
    const snap = await getDocs(query(collection(await db(), 'windows_release_artifacts'), where('verified', '==', true)));
    return snap.docs.map(
      (d): VerifiedInstaller => ({
        id: d.id,
        fileName: fileNameOf(d.data().url),
        versionHint: String(d.data().version || ''),
        size: mb(d.data().sizeBytes),
        sha256: String(d.data().sha256 || ''),
        verifiedAt: formatWhen(d.data().verifiedAt)
      })
    );
  },
  async saveDraft(patch) {
    const store = await db();
    const user = await currentUser();
    if (patch.version) {
      const existing = await allReleases();
      const dup = existing.find((r) => r.version === patch.version && r.id !== patch.id && r.status !== 'Withdrawn');
      if (dup) throw new Error(`Version ${patch.version} already exists (${dup.status}). Choose a newer version number.`);
    }
    const ref = patch.id && patch.id !== 'new' ? doc(store, 'windows_release_drafts', patch.id) : doc(collection(store, 'windows_release_drafts'));
    const current = (await getDoc(ref)).data() || {};
    const next: DocumentData = { ...current };
    for (const key of DRAFT_FIELDS) {
      if (patch[key] !== undefined) next[key] = patch[key];
    }
    next.updatedBy = user.uid;
    next.updatedAt = serverTimestamp();
    next.revision = (Number(current.revision) || 0) + 1;
    const batch = writeBatch(store);
    batch.set(ref, next);
    await batch.commit();
    const saved = await getDoc(ref);
    return releaseFromDraft(ref.id, saved.data() || next);
  },
  // Draft → windows_releases/<artifact id> (fields copied from the verified artifact),
  // channel pointer + 1 revision, audit event, draft removed: one transaction.
  async publish(id) {
    const store = await db();
    const user = await currentUser();
    const releaseId = await runTransaction(store, async (tx) => {
      const draftRef = doc(store, 'windows_release_drafts', id);
      const draft = await tx.get(draftRef);
      if (!draft.exists()) throw new Error('This draft was already published or removed. Reload the list.');
      const d = draft.data();
      if (!d.installerId) throw new Error('Choose a verified installer before publishing.');
      const artifactRef = doc(store, 'windows_release_artifacts', d.installerId);
      const channelRef = doc(store, 'windows_release_channels', CHANNEL);
      const [artifact, channel] = await Promise.all([tx.get(artifactRef), tx.get(channelRef)]);
      const a = artifact.data();
      if (!a || a.verified !== true) throw new Error('The installer is not verified. Run the release command again.');
      if (String(a.version) !== String(d.version)) {
        throw new Error(`The installer is version ${a.version}, the draft says ${d.version}. Fix the version first.`);
      }
      const event = doc(collection(store, 'site_publish_audit'));
      const previous = (channel.data()?.activeReleaseId as string | null) ?? null;
      tx.set(doc(store, 'windows_releases', artifactRef.id), {
        version: a.version,
        build: a.build,
        arch: a.arch,
        url: a.url,
        sizeBytes: a.sizeBytes,
        sha256: a.sha256,
        manifest: a.manifest,
        signature: a.signature,
        minSupportedBuild: a.minSupportedBuild,
        status: 'published',
        title: d.title || `Showroom Pulse v${a.version}`,
        summary: d.summary || '',
        notes: { whatsNew: d.whatsNew || [], fixes: d.fixes || [], beforeUpdating: d.beforeUpdating || [] },
        releasedAt: serverTimestamp(),
        auditId: event.id
      });
      const pointer = {
        activeReleaseId: artifactRef.id,
        revision: (Number(channel.data()?.revision) || 0) + 1,
        publishedAt: serverTimestamp(),
        withdrawalReason: null,
        auditId: event.id
      };
      if (channel.exists()) tx.update(channelRef, pointer);
      else tx.set(channelRef, { ...pointer, revision: 1 });
      tx.set(event, {
        actor: user.uid,
        at: serverTimestamp(),
        action: 'release.publish',
        target: artifactRef.id,
        before: previous,
        after: artifactRef.id
      });
      tx.delete(draftRef);
      return artifactRef.id;
    });
    const rel = await this.getById(releaseId);
    if (!rel) throw new Error('Published, but the release could not be read back. Reload.');
    return rel;
  },
  async withdraw(id, reason, fallbackVersion) {
    if (!reason.trim()) throw new Error('Please enter a reason for withdrawing this release.');
    const store = await db();
    const user = await currentUser();
    const all = await allReleases();
    const fallback = fallbackVersion ? all.find((r) => r.version === fallbackVersion && r.status === 'Previous') : undefined;
    await runTransaction(store, async (tx) => {
      const relRef = doc(store, 'windows_releases', id);
      const channelRef = doc(store, 'windows_release_channels', CHANNEL);
      const [rel, channel] = await Promise.all([tx.get(relRef), tx.get(channelRef)]);
      if (!rel.exists() || rel.data().status !== 'published') throw new Error('Only a published release can be withdrawn.');
      const event = doc(collection(store, 'site_publish_audit'));
      tx.update(relRef, { status: 'withdrawn', auditId: event.id, withdrawnAt: serverTimestamp() });
      const active = (channel.data()?.activeReleaseId as string | null) ?? null;
      if (active === id) {
        tx.update(channelRef, {
          activeReleaseId: fallback ? fallback.id : null,
          revision: (Number(channel.data()?.revision) || 0) + 1,
          withdrawalReason: reason.trim().slice(0, 300),
          auditId: event.id
        });
      }
      tx.set(event, {
        actor: user.uid,
        at: serverTimestamp(),
        action: 'release.withdraw',
        target: id,
        before: id,
        after: fallback ? fallback.id : null,
        reason: reason.trim().slice(0, 300)
      });
    });
    const rel = await this.getById(id);
    if (!rel) throw new Error('Withdrawn, but the release could not be read back. Reload.');
    return { ...rel, withdrawnReason: reason.trim(), fallbackVersion: fallback?.version };
  }
};

// ---- Android (site_public/android) ----

export const androidRepo: AndroidRepo = {
  async getConfig() {
    const d = (await getDoc(doc(await db(), 'site_public', 'android'))).data();
    return {
      playUrl: String(d?.playUrl || 'https://play.google.com/store/apps/details?id=com.showroompulse.mobile'),
      status: d?.status === 'available' || d?.status === 'unavailable' ? d.status : 'comingSoon',
      updatedAt: formatWhen(d?.updatedAt)
    };
  },
  async publish(config) {
    if (!/^https:\/\/play\.google\.com\//.test(config.playUrl)) throw new Error('Use the Google Play listing link (https://play.google.com/…).');
    const store = await db();
    const user = await currentUser();
    const event = doc(collection(store, 'site_publish_audit'));
    const batch = writeBatch(store);
    batch.set(doc(store, 'site_public', 'android'), {
      status: config.status,
      playUrl: config.playUrl,
      updatedAt: serverTimestamp(),
      auditId: event.id
    });
    batch.set(event, { actor: user.uid, at: serverTimestamp(), action: 'android.publish', target: 'android', after: config.status });
    await batch.commit();
    return this.getConfig();
  }
};

// ---- Website content (site_drafts/<page> → site_public/<page>) ----

const PAGES: Array<{ slug: string; title: string; path: string }> = [
  { slug: 'home', title: 'Home page', path: '/' },
  { slug: 'features', title: 'Features', path: '/features/' },
  { slug: 'download', title: 'Download', path: '/download/' },
  { slug: 'help', title: 'Help center', path: '/help/' },
  { slug: 'terms', title: 'Terms of use', path: '/terms/' },
  { slug: 'about', title: 'About us', path: '/about/' }
];

type PageFields = Pick<ContentPage, 'headline' | 'subLine' | 'primaryCta' | 'secondaryCta' | 'sections'>;

// The text the page shows today, read from its HTML (data-cms tags): the editor's
// starting point and the list of sections that can be edited.
export async function pageDefaults(path: string): Promise<PageFields> {
  const empty: PageFields = { headline: '', subLine: '', primaryCta: '', secondaryCta: '', sections: [] };
  const res = await fetch(path, { cache: 'no-store' }).catch(() => null);
  if (!res || !res.ok) return empty;
  const html = new DOMParser().parseFromString(await res.text(), 'text/html');
  const text = (sel: string) => (html.querySelector(sel)?.textContent || '').replace(/\s+/g, ' ').trim();
  const ids = Array.from(new Set(Array.from(html.querySelectorAll('[data-cms-section]')).map((e) => e.getAttribute('data-cms-section') || '')));
  return {
    headline: text('[data-cms="headline"]'),
    subLine: text('[data-cms="subLine"]'),
    primaryCta: text('[data-cms="primaryCta"]'),
    secondaryCta: text('[data-cms="secondaryCta"]'),
    sections: ids.filter(Boolean).map((id) => ({
      id,
      heading: text(`[data-cms-section="${id}"][data-cms-part="heading"]`),
      body: text(`[data-cms-section="${id}"][data-cms-part="body"]`)
    }))
  };
}

function pageFrom(slug: string, defaults: PageFields, d: DocumentData | undefined, status: ContentPage['status'], updatedAt: unknown): ContentPage {
  const meta = PAGES.find((p) => p.slug === slug);
  const saved = new Map<string, { heading?: string; body?: string }>(
    (Array.isArray(d?.sections) ? d!.sections : []).map((x: { id: string; heading?: string; body?: string }) => [x.id, x])
  );
  const pick = (key: 'headline' | 'subLine' | 'primaryCta' | 'secondaryCta') =>
    typeof d?.[key] === 'string' && d[key].trim() ? String(d[key]) : defaults[key];
  return {
    slug,
    title: meta?.title || slug,
    status,
    updatedAt: formatWhen(updatedAt),
    headline: pick('headline'),
    subLine: pick('subLine'),
    primaryCta: pick('primaryCta'),
    secondaryCta: pick('secondaryCta'),
    // only the sections the page has can be shown; saved text wins over the page's own
    sections: defaults.sections.map((sec) => ({
      id: sec.id,
      heading: saved.get(sec.id)?.heading?.trim() || sec.heading,
      body: saved.get(sec.id)?.body?.trim() || sec.body
    }))
  };
}

async function readPage(slug: string): Promise<ContentPage> {
  const store = await db();
  const meta = PAGES.find((p) => p.slug === slug)!;
  const [draft, live, defaults] = await Promise.all([
    getDoc(doc(store, 'site_drafts', slug)),
    getDoc(doc(store, 'site_public', slug)),
    pageDefaults(meta.path)
  ]);
  if (draft.exists()) return pageFrom(slug, defaults, draft.data().fields, 'Draft', draft.data().updatedAt);
  return pageFrom(slug, defaults, live.data(), 'Published', live.data()?.updatedAt);
}

function pageFields(page: ContentPage) {
  return {
    headline: page.headline,
    subLine: page.subLine,
    primaryCta: page.primaryCta,
    secondaryCta: page.secondaryCta,
    sections: page.sections.map((s) => ({ id: s.id, heading: s.heading, body: s.body }))
  };
}

export const contentRepo: ContentRepo = {
  async listPages() {
    return Promise.all(PAGES.map((p) => readPage(p.slug)));
  },
  async getPage(slug) {
    if (!PAGES.some((p) => p.slug === slug)) return null;
    return readPage(slug);
  },
  async saveDraft(page) {
    const store = await db();
    const user = await currentUser();
    const ref = doc(store, 'site_drafts', page.slug);
    const current = (await getDoc(ref)).data();
    await writeBatch(store)
      .set(ref, { fields: pageFields(page), updatedBy: user.uid, updatedAt: serverTimestamp(), revision: (Number(current?.revision) || 0) + 1 })
      .commit();
    return readPage(page.slug);
  },
  async publish(slug) {
    const store = await db();
    const user = await currentUser();
    const draft = await getDoc(doc(store, 'site_drafts', slug));
    if (!draft.exists()) throw new Error('There is no draft to publish.');
    const event = doc(collection(store, 'site_publish_audit'));
    await writeBatch(store)
      .set(doc(store, 'site_public', slug), { ...(draft.data().fields || {}), updatedAt: serverTimestamp(), auditId: event.id })
      .set(event, { actor: user.uid, at: serverTimestamp(), action: 'page.publish', target: slug })
      .delete(draft.ref)
      .commit();
    return readPage(slug);
  },
  async discardDraft(slug) {
    const store = await db();
    await writeBatch(store).delete(doc(store, 'site_drafts', slug)).commit();
    return readPage(slug);
  }
};

// ---- Media: the screenshots shipped with the website (upload comes later, plan §4) ----

const SHIPPED_MEDIA: MediaItem[] = [
  'dashboard', 'inventory', 'installments', 'reports',
  'mobile-welcome', 'mobile-customer', 'mobile-investment', 'mobile-settings'
].map((name) => ({
  id: name,
  filename: `${name}.webp`,
  url: `/shared/assets/screenshots/${name}.webp`,
  alt: `Showroom Pulse ${name} screen`,
  dimensions: '',
  usedOn: []
}));

export const mediaRepo: MediaRepo = {
  async list() {
    return SHIPPED_MEDIA;
  },
  async replace() {
    throw new Error('Media changes ship with the website for now. Direct upload comes in a later version.');
  },
  async remove() {
    throw new Error('Media changes ship with the website for now. Direct upload comes in a later version.');
  }
};

// ---- Plans (read only: edited in the License Manager) ----

export const plansRepo: PlansRepo = {
  async getConfig() {
    const store = await db();
    const [billingSnap, plansSnap] = await Promise.all([getDoc(doc(store, 'billing', 'config')), getDocs(collection(store, 'plans'))]);
    const b = billingSnap.data() || {};
    const ext = (b.extensions || {}) as Record<string, number>;
    const price = (n: unknown) => (Number(n) > 0 ? `Rs ${Number(n).toLocaleString('en-PK')}` : 'Ask for the price');
    const tiers: PlanTier[] = plansSnap.docs
      .filter((p) => p.data().active === true)
      .sort((x, y) => (Number(x.data().order) || 0) - (Number(y.data().order) || 0))
      .map((p) => {
        const d = p.data();
        const prices = (d.prices || {}) as Record<string, number>;
        return {
          id: p.id as PlanTier['id'],
          name: String(d.name || p.id),
          popular: d.popular === true,
          prices: { monthly: Number(prices.monthly) || 0, '6months': Number(prices.sixMonths) || 0, yearly: Number(prices.yearly) || 0 },
          phones: `${Number(d.phones) || 1} owner phone${Number(d.phones) === 1 ? '' : 's'}`,
          branches: `${Number(d.branches) || 1} branch${Number(d.branches) === 1 ? '' : 'es'}`,
          staff: `${Number(d.staff) || 0} staff logins`,
          support: d.support === 'priority' ? 'Priority support' : 'Standard support'
        };
      });
    return {
      trialDays: Number(b.trialDays) || 15,
      lifetimeDiscountPct: Number(b.lifetimeDiscountPercent) || 0,
      lifetimePricePkr: Number(b.lifetimePricePkr) || 0,
      extensions: [
        { duration: '1 month', priceLabel: price(ext.monthly) },
        { duration: '6 months', priceLabel: price(ext.sixMonths) },
        { duration: '1 year', priceLabel: price(ext.yearly) }
      ],
      whatsapp: String(b.whatsapp || '0323-2224008'),
      tiers
    };
  }
};

// ---- Activity (site_publish_audit) ----

function actionLabel(action: string): string {
  switch (action) {
    case 'release.publish':
      return 'Published release';
    case 'release.withdraw':
      return 'Withdrew release';
    case 'channel.fallback':
      return 'Changed the offered release';
    case 'page.publish':
      return 'Published page';
    case 'android.publish':
      return 'Updated Android status';
    default:
      return action;
  }
}

export const activityRepo: ActivityRepo = {
  // Publish events (site_publish_audit) and requests received (contact + license), newest first.
  async list() {
    const store = await db();
    const me = (await firebase()).auth.currentUser;
    const [audit, tickets] = await Promise.all([
      getDocs(query(collection(store, 'site_publish_audit'), orderBy('at', 'desc'), limit(100))),
      requestDocs(store)
    ]);
    const rows: Array<{ at: number; item: ActivityItem }> = audit.docs.map((e) => {
      const d = e.data();
      const action = String(d.action || '');
      return {
        at: millis(d.at),
        item: {
          id: e.id,
          action: action.startsWith('release') || action.startsWith('channel') ? 'Release' : action.startsWith('android') ? 'Android' : 'Content',
          title: `${actionLabel(action)} ${d.target || ''}`.trim(),
          actor: d.actor === me?.uid ? me?.email || 'You' : String(d.actor || ''),
          at: formatWhen(d.at),
          details: d.reason ? `Reason: ${d.reason}` : d.after ? `Now: ${d.after}` : ''
        }
      };
    });
    for (const r of tickets) {
      rows.push({
        at: r.at,
        item: {
          id: `request-${r.t.id}`,
          action: 'Support',
          title: `Request received: ${r.t.topic}`,
          actor: `${r.t.name}${r.t.showroom ? ` (${r.t.showroom})` : ''}`,
          at: r.t.createdAt,
          details: [`WhatsApp ${r.t.whatsapp}`, r.t.pcId ? `PC ID ${r.t.pcId}` : '', `Status: ${r.t.status}`].filter(Boolean).join(' · ')
        }
      });
    }
    return rows.sort((a, b) => b.at - a.at).map((r) => r.item);
  }
};

// ---- Support inbox (contact_requests) ----

const TOPIC_LABELS: Record<string, string> = {
  trial: 'Free 15-day trial',
  lifetime: 'Buy Lifetime',
  extend: 'Extend my license',
  help: 'Help with install or update',
  other: 'Something else'
};
const STATUS_IN: Record<string, SupportStatus> = { new: 'New', open: 'Open', closed: 'Closed' };
const STATUS_OUT: Record<SupportStatus, string> = { New: 'new', Open: 'open', Closed: 'closed' };

function localPhone(e164: string): string {
  const local = e164.startsWith('92') ? `0${e164.slice(2)}` : e164;
  return local.length === 11 ? `${local.slice(0, 4)}-${local.slice(4)}` : local;
}

function ticketFrom(id: string, d: DocumentData): SupportTicket {
  return {
    id,
    topic: TOPIC_LABELS[String(d.topic)] || String(d.topic || ''),
    status: STATUS_IN[String(d.status)] || 'New',
    name: String(d.name || ''),
    showroom: String(d.showroom || ''),
    whatsapp: localPhone(String(d.phone || '')),
    pcId: d.pcId ? String(d.pcId) : undefined,
    message: d.message ? String(d.message) : d.city ? `City: ${d.city}` : undefined,
    createdAt: formatWhen(d.createdAt)
  };
}

// License requests (license_requests): same inbox, ids prefixed so a status change goes to the right place.
const LICENSE_PREFIX = 'license:';
const LICENSE_KIND_LABELS: Record<string, string> = {
  trial: 'Free 15-day trial',
  extend: 'Extend my license',
  lifetime: 'Buy Lifetime'
};
const LICENSE_STATUS_IN: Record<string, SupportStatus> = { pending: 'New', open: 'Open', closed: 'Closed', approved: 'Closed' };
const LICENSE_STATUS_OUT: Record<SupportStatus, string> = { New: 'pending', Open: 'open', Closed: 'closed' };

function licenseTicketFrom(id: string, d: DocumentData): SupportTicket {
  return {
    id: LICENSE_PREFIX + id,
    topic: `${LICENSE_KIND_LABELS[String(d.kind)] || String(d.kind || '')} (license request)`,
    status: LICENSE_STATUS_IN[String(d.status)] || 'New',
    name: String(d.name || ''),
    showroom: String(d.showroom || ''),
    whatsapp: localPhone(String(d.phone || '')),
    pcId: d.pcId ? String(d.pcId) : undefined,
    message: [d.city ? `City: ${d.city}` : '', d.pcSource === 'app' ? 'PC ID came from the app' : 'PC ID typed by the customer']
      .filter(Boolean)
      .join(' · '),
    createdAt: formatWhen(d.createdAt),
    source: 'license'
  };
}

function millis(v: unknown): number {
  return v && typeof (v as { toMillis?: () => number }).toMillis === 'function' ? (v as { toMillis: () => number }).toMillis() : 0;
}

async function requestDocs(store: Awaited<ReturnType<typeof db>>) {
  const [contacts, licenses] = await Promise.all([
    getDocs(query(collection(store, 'contact_requests'), orderBy('createdAt', 'desc'), limit(200))),
    getDocs(query(collection(store, 'license_requests'), orderBy('createdAt', 'desc'), limit(200)))
  ]);
  return [
    ...contacts.docs.map((d) => ({ at: millis(d.data().createdAt), t: { ...ticketFrom(d.id, d.data()), source: 'contact' as const } })),
    ...licenses.docs.map((d) => ({ at: millis(d.data().createdAt), t: licenseTicketFrom(d.id, d.data()) }))
  ].sort((a, b) => b.at - a.at);
}

export const supportRepo: SupportRepo = {
  async list() {
    return (await requestDocs(await db())).map((r) => r.t);
  },
  // Closing frees the WhatsApp number (or the PC) for a new request (its lock goes in the same batch).
  async updateStatus(ticketId, status) {
    const store = await db();
    const user = await currentUser();
    const isLicense = ticketId.startsWith(LICENSE_PREFIX);
    const id = isLicense ? ticketId.slice(LICENSE_PREFIX.length) : ticketId;
    const ref = doc(store, isLicense ? 'license_requests' : 'contact_requests', id);
    const current = await getDoc(ref);
    if (!current.exists()) throw new Error('Request not found.');
    if (isLicense && current.data().status === 'approved') throw new Error('This request was approved in the License Manager.');
    const batch = writeBatch(store);
    batch.update(ref, {
      status: isLicense ? LICENSE_STATUS_OUT[status] : STATUS_OUT[status],
      ...(status === 'Closed' ? { closedBy: user.uid, closedAt: serverTimestamp() } : {})
    });
    if (status === 'Closed') {
      // the lock may already belong to a newer request: only free our own
      const lock = isLicense
        ? doc(store, 'license_request_locks', String(current.data().pcId))
        : doc(store, 'contact_request_locks', String(current.data().phone));
      const lockSnap = await getDoc(lock);
      if (lockSnap.exists() && lockSnap.data().requestId === id) batch.delete(lock);
    }
    await batch.commit();
    const after = (await getDoc(ref)).data() || current.data();
    return isLicense ? licenseTicketFrom(id, after) : { ...ticketFrom(id, after), source: 'contact' };
  }
};

// Authored by: Moazzam Samoo
