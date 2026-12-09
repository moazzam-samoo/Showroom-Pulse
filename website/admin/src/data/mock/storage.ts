import {
  SAMPLE_ACTIVITY,
  SAMPLE_ANDROID,
  SAMPLE_CONTENT_PAGES,
  SAMPLE_MEDIA,
  SAMPLE_PLANS,
  SAMPLE_RELEASES,
  SAMPLE_TICKETS,
  SAMPLE_VERIFIED_INSTALLERS
} from '../fixtures';
import type {
  ActivityItem,
  AdminSession,
  AndroidConfig,
  ContentPage,
  MediaItem,
  PlanConfig,
  Release,
  SupportTicket,
  VerifiedInstaller
} from '../types';

export interface MockStoreState {
  session: AdminSession | null;
  releases: Release[];
  installers: VerifiedInstaller[];
  android: AndroidConfig;
  pages: ContentPage[];
  media: MediaItem[];
  plans: PlanConfig;
  activity: ActivityItem[];
  tickets: SupportTicket[];
}

const STORAGE_KEY = 'sp_admin_mock_v1';

function createInitialState(): MockStoreState {
  return structuredClone({
    session: null,
    releases: SAMPLE_RELEASES,
    installers: SAMPLE_VERIFIED_INSTALLERS,
    android: SAMPLE_ANDROID,
    pages: SAMPLE_CONTENT_PAGES,
    media: SAMPLE_MEDIA,
    plans: SAMPLE_PLANS,
    activity: SAMPLE_ACTIVITY,
    tickets: SAMPLE_TICKETS
  });
}

let memoryFallback: MockStoreState | null = null;

export function loadMockStore(): MockStoreState {
  try {
    const raw = window.sessionStorage.getItem(STORAGE_KEY);
    if (raw) {
      return JSON.parse(raw) as MockStoreState;
    }
  } catch {
    // Fallback if storage disabled
  }
  if (!memoryFallback) memoryFallback = createInitialState();
  return memoryFallback;
}

export function saveMockStore(next: MockStoreState): void {
  memoryFallback = next;
  try {
    window.sessionStorage.setItem(STORAGE_KEY, JSON.stringify(next));
  } catch {
    // Ignore quota/sandbox issues in headless contexts
  }
}

export function resetMockStore(): void {
  const fresh = createInitialState();
  saveMockStore(fresh);
}
