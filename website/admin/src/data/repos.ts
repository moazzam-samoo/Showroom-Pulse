import type {
  ActivityItem,
  AdminSession,
  AndroidConfig,
  ContentPage,
  MediaItem,
  PlanConfig,
  Release,
  SupportStatus,
  SupportTicket,
  VerifiedInstaller
} from './types';

export interface SessionRepo {
  getSession(): AdminSession | null;
  /** Waits for the saved login (Firebase restores it asynchronously); null = signed out. */
  restore(): Promise<AdminSession | null>;
  signIn(email: string, password: string): Promise<AdminSession>;
  recoverPassword(email: string): Promise<void>;
  signOut(): Promise<void>;
}

export interface ReleaseRepo {
  list(): Promise<Release[]>;
  getById(id: string): Promise<Release | null>;
  listVerifiedInstallers(): Promise<VerifiedInstaller[]>;
  saveDraft(release: Partial<Release> & { id?: string }): Promise<Release>;
  publish(id: string): Promise<Release>;
  withdraw(id: string, reason: string, fallbackVersion: string): Promise<Release>;
}

export interface AndroidRepo {
  getConfig(): Promise<AndroidConfig>;
  publish(config: Omit<AndroidConfig, 'updatedAt'>): Promise<AndroidConfig>;
}

export interface ContentRepo {
  listPages(): Promise<ContentPage[]>;
  getPage(slug: string): Promise<ContentPage | null>;
  saveDraft(page: ContentPage): Promise<ContentPage>;
  publish(slug: string): Promise<ContentPage>;
  discardDraft(slug: string): Promise<ContentPage>;
}

export interface MediaRepo {
  list(): Promise<MediaItem[]>;
  replace(id: string, newAlt: string): Promise<MediaItem>;
  remove(id: string): Promise<void>;
}

export interface PlansRepo {
  getConfig(): Promise<PlanConfig>;
}

export interface ActivityRepo {
  list(): Promise<ActivityItem[]>;
}

export interface SupportRepo {
  list(): Promise<SupportTicket[]>;
  updateStatus(id: string, status: SupportStatus): Promise<SupportTicket>;
}
