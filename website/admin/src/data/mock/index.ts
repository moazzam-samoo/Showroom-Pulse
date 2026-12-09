import { SAMPLE_CONTENT_PAGES } from '../fixtures';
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
import type { AdminSession, Release, SupportStatus } from '../types';
import { loadMockStore, resetMockStore, saveMockStore } from './storage';

const isTestEnv = typeof import.meta !== 'undefined' && Boolean((import.meta as { env?: { VITEST?: boolean } }).env?.VITEST);
let customDelayMs = isTestEnv ? 0 : 600;

export function setMockDelay(ms: number): void {
  customDelayMs = ms;
}

function wait<T>(fn: () => T): Promise<T> {
  return new Promise((resolve, reject) => {
    setTimeout(() => {
      try {
        resolve(fn());
      } catch (err) {
        reject(err);
      }
    }, customDelayMs);
  });
}

function nowLabel(): string {
  return '9 Dec 2026, just now';
}

function appendActivity(
  store: ReturnType<typeof loadMockStore>,
  action: 'Release' | 'Android' | 'Content' | 'Media' | 'Support' | 'Session',
  title: string,
  details: string
): void {
  store.activity.unshift({
    id: `act-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
    action,
    title,
    actor: store.session?.email || 'owner@showroompulse.pk',
    at: nowLabel(),
    details
  });
}

export const mockSessionRepo: SessionRepo = {
  getSession() {
    return loadMockStore().session;
  },
  async restore() {
    return loadMockStore().session;
  },
  signIn(email, password) {
    return wait(() => {
      if (password !== 'preview') {
        throw new Error('Incorrect password. For UI preview, use "preview".');
      }
      const cleanEmail = email.trim().toLowerCase();
      if (!cleanEmail || !cleanEmail.includes('@')) {
        throw new Error('Enter a valid email address.');
      }
      const session: AdminSession = {
        email: cleanEmail,
        role: 'Owner',
        signedInAt: nowLabel()
      };
      const store = loadMockStore();
      store.session = session;
      appendActivity(store, 'Session', 'Signed in to Website Admin', `Account: ${cleanEmail} (Role: Owner)`);
      saveMockStore(store);
      return session;
    });
  },
  recoverPassword() {
    return wait(() => undefined);
  },
  signOut() {
    return wait(() => {
      const store = loadMockStore();
      store.session = null;
      saveMockStore(store);
    });
  }
};

export const mockReleaseRepo: ReleaseRepo = {
  list() {
    return wait(() => structuredClone(loadMockStore().releases));
  },
  getById(id) {
    return wait(() => {
      const found = loadMockStore().releases.find((r) => r.id === id);
      return found ? structuredClone(found) : null;
    });
  },
  listVerifiedInstallers() {
    return wait(() => structuredClone(loadMockStore().installers));
  },
  saveDraft(patch) {
    return wait(() => {
      const store = loadMockStore();
      const actor = store.session?.email || 'owner@showroompulse.pk';

      if (patch.version) {
        const dup = store.releases.find(
          (r) => r.version === patch.version && r.id !== patch.id && r.status !== 'Withdrawn'
        );
        if (dup) {
          throw new Error(`Version ${patch.version} already exists (${dup.status}). Choose a newer version number.`);
        }
      }

      if (patch.id && patch.id !== 'new') {
        const idx = store.releases.findIndex((r) => r.id === patch.id);
        if (idx >= 0) {
          const updated: Release = {
            ...store.releases[idx],
            ...patch,
            id: store.releases[idx].id,
            timeline: [
              { at: nowLabel(), actor, summary: `Updated draft ${patch.version || store.releases[idx].version}` },
              ...store.releases[idx].timeline
            ]
          };
          store.releases[idx] = updated;
          saveMockStore(store);
          return structuredClone(updated);
        }
      }

      const nextId = patch.id && patch.id !== 'new' ? patch.id : `rel-${Date.now()}`;
      const created: Release = {
        id: nextId,
        version: patch.version || '1.0.8',
        build: Number(patch.build) || 8,
        title: patch.title || `Showroom Pulse v${patch.version || '1.0.8'}`,
        minimumSupportedBuild: Number(patch.minimumSupportedBuild) || 3,
        status: 'Draft',
        date: '9 Dec 2026',
        installerId: patch.installerId,
        fileName: patch.fileName,
        size: patch.size,
        sha256: patch.sha256,
        summary: patch.summary || '',
        whatsNew: patch.whatsNew || [],
        fixes: patch.fixes || [],
        beforeUpdating: patch.beforeUpdating || [],
        timeline: [{ at: nowLabel(), actor, summary: `Created draft v${patch.version || '1.0.8'}` }]
      };
      store.releases.unshift(created);
      appendActivity(store, 'Release', `Created draft v${created.version}`, `Build ${created.build}`);
      saveMockStore(store);
      return structuredClone(created);
    });
  },
  publish(id) {
    return wait(() => {
      const store = loadMockStore();
      const target = store.releases.find((r) => r.id === id);
      if (!target) throw new Error('Release not found.');

      store.releases.forEach((r) => {
        if (r.id !== id && r.status === 'Published') {
          r.status = 'Previous';
        }
      });

      target.status = 'Published';
      target.date = '9 Dec 2026';
      target.timeline.unshift({
        at: nowLabel(),
        actor: store.session?.email || 'owner@showroompulse.pk',
        summary: `Published release v${target.version}`
      });
      appendActivity(store, 'Release', `Published release v${target.version}`, `File: ${target.fileName || 'Verified installer'}`);
      saveMockStore(store);
      return structuredClone(target);
    });
  },
  withdraw(id, reason, fallbackVersion) {
    return wait(() => {
      const store = loadMockStore();
      const target = store.releases.find((r) => r.id === id);
      if (!target) throw new Error('Release not found.');
      if (!reason.trim()) throw new Error('Please enter a reason for withdrawing this release.');

      target.status = 'Withdrawn';
      target.withdrawnReason = reason.trim();
      target.fallbackVersion = fallbackVersion;
      target.timeline.unshift({
        at: nowLabel(),
        actor: store.session?.email || 'owner@showroompulse.pk',
        summary: `Withdrew v${target.version} (fallback -> v${fallbackVersion})`
      });

      if (fallbackVersion) {
        const fb = store.releases.find((r) => r.version === fallbackVersion);
        if (fb) fb.status = 'Published';
      }

      appendActivity(store, 'Release', `Withdrew v${target.version}`, `Reason: ${reason.trim()} · Fallback: v${fallbackVersion}`);
      saveMockStore(store);
      return structuredClone(target);
    });
  }
};

export const mockAndroidRepo: AndroidRepo = {
  getConfig() {
    return wait(() => structuredClone(loadMockStore().android));
  },
  publish(config) {
    return wait(() => {
      const store = loadMockStore();
      store.android = {
        ...config,
        updatedAt: nowLabel()
      };
      appendActivity(store, 'Android', `Updated Android status to ${config.status}`, config.playUrl);
      saveMockStore(store);
      return structuredClone(store.android);
    });
  }
};

export const mockContentRepo: ContentRepo = {
  listPages() {
    return wait(() => structuredClone(loadMockStore().pages));
  },
  getPage(slug) {
    return wait(() => {
      const found = loadMockStore().pages.find((p) => p.slug === slug);
      return found ? structuredClone(found) : null;
    });
  },
  saveDraft(page) {
    return wait(() => {
      const store = loadMockStore();
      const idx = store.pages.findIndex((p) => p.slug === page.slug);
      const updated = { ...page, status: 'Draft' as const, updatedAt: nowLabel() };
      if (idx >= 0) store.pages[idx] = updated;
      saveMockStore(store);
      return structuredClone(updated);
    });
  },
  publish(slug) {
    return wait(() => {
      const store = loadMockStore();
      const found = store.pages.find((p) => p.slug === slug);
      if (!found) throw new Error('Page not found.');
      found.status = 'Published';
      found.updatedAt = nowLabel();
      appendActivity(store, 'Content', `Published ${found.title}`, found.headline);
      saveMockStore(store);
      return structuredClone(found);
    });
  },
  discardDraft(slug) {
    return wait(() => {
      const store = loadMockStore();
      const orig = SAMPLE_CONTENT_PAGES.find((p) => p.slug === slug);
      const idx = store.pages.findIndex((p) => p.slug === slug);
      if (orig && idx >= 0) {
        store.pages[idx] = structuredClone(orig);
        saveMockStore(store);
        return structuredClone(orig);
      }
      throw new Error('Page not found.');
    });
  }
};

export const mockMediaRepo: MediaRepo = {
  list() {
    return wait(() => structuredClone(loadMockStore().media));
  },
  replace(id, newAlt) {
    return wait(() => {
      const store = loadMockStore();
      const item = store.media.find((m) => m.id === id);
      if (!item) throw new Error('Media item not found.');
      item.alt = newAlt;
      appendActivity(store, 'Media', `Updated media ${item.filename}`, `Alt: ${newAlt}`);
      saveMockStore(store);
      return structuredClone(item);
    });
  },
  remove(id) {
    return wait(() => {
      const store = loadMockStore();
      const item = store.media.find((m) => m.id === id);
      if (!item) throw new Error('Media item not found.');
      if (item.usedOn.length > 0) {
        throw new Error(`Cannot remove "${item.filename}" while used on: ${item.usedOn.join(', ')}.`);
      }
      store.media = store.media.filter((m) => m.id !== id);
      appendActivity(store, 'Media', `Removed unused media ${item.filename}`, 'Media asset deleted from mock library.');
      saveMockStore(store);
    });
  }
};

export const mockPlansRepo: PlansRepo = {
  getConfig() {
    return wait(() => structuredClone(loadMockStore().plans));
  }
};

export const mockActivityRepo: ActivityRepo = {
  list() {
    return wait(() => structuredClone(loadMockStore().activity));
  }
};

export const mockSupportRepo: SupportRepo = {
  list() {
    return wait(() => structuredClone(loadMockStore().tickets));
  },
  updateStatus(id: string, status: SupportStatus) {
    return wait(() => {
      const store = loadMockStore();
      const item = store.tickets.find((t) => t.id === id);
      if (!item) throw new Error('Request not found.');
      item.status = status;
      appendActivity(store, 'Support', `Marked ${item.showroom} request as ${status}`, `Topic: ${item.topic}`);
      saveMockStore(store);
      return structuredClone(item);
    });
  }
};

// The names the app imports (src/data/index.ts); production builds use ../live instead.
export const sessionRepo = mockSessionRepo;
export const releaseRepo = mockReleaseRepo;
export const androidRepo = mockAndroidRepo;
export const contentRepo = mockContentRepo;
export const mediaRepo = mockMediaRepo;
export const plansRepo = mockPlansRepo;
export const activityRepo = mockActivityRepo;
export const supportRepo = mockSupportRepo;
export const IS_PREVIEW = true;
export function resetSampleData(): void {
  resetMockStore();
}
