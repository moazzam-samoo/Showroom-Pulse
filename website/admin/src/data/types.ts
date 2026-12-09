export type ReleaseStatus = 'Draft' | 'Published' | 'Previous' | 'Withdrawn';
export type AndroidStatus = 'comingSoon' | 'available' | 'unavailable';
export type BillingPeriod = 'monthly' | '6months' | 'yearly';
export type SupportStatus = 'New' | 'Open' | 'Closed';

export interface VerifiedInstaller {
  id: string;
  fileName: string;
  versionHint: string;
  size: string;
  sha256: string;
  verifiedAt: string;
}

export interface ReleaseTimelineEvent {
  at: string;
  actor: string;
  summary: string;
}

export interface Release {
  id: string;
  version: string;
  build: number;
  title: string;
  minimumSupportedBuild: number;
  status: ReleaseStatus;
  date: string;
  installerId?: string;
  fileName?: string;
  size?: string;
  sha256?: string;
  summary: string;
  whatsNew: string[];
  fixes: string[];
  beforeUpdating: string[];
  withdrawnReason?: string;
  fallbackVersion?: string;
  timeline: ReleaseTimelineEvent[];
}

export interface AndroidConfig {
  playUrl: string;
  status: AndroidStatus;
  updatedAt: string;
}

export interface ContentSection {
  id: string;
  heading: string;
  body: string;
}

export interface ContentPage {
  slug: string;
  title: string;
  status: 'Draft' | 'Published';
  updatedAt: string;
  headline: string;
  subLine: string;
  primaryCta: string;
  secondaryCta: string;
  sections: ContentSection[];
}

export interface MediaItem {
  id: string;
  filename: string;
  url: string;
  alt: string;
  dimensions: string;
  usedOn: string[];
}

export interface PlanTier {
  id: 'basic' | 'pro' | 'max';
  name: string;
  popular: boolean;
  prices: Record<BillingPeriod, number>;
  phones: string;
  branches: string;
  staff: string;
  support: string;
}

export interface PlanConfig {
  trialDays: number;
  lifetimeDiscountPct: number;
  lifetimePricePkr: number;
  extensions: Array<{ duration: string; priceLabel: string }>;
  whatsapp: string;
  tiers: PlanTier[];
}

export interface ActivityItem {
  id: string;
  action: 'Release' | 'Android' | 'Content' | 'Media' | 'Support' | 'Session';
  title: string;
  actor: string;
  at: string;
  details: string;
}

export interface SupportTicket {
  id: string;
  topic: string;
  status: SupportStatus;
  name: string;
  showroom: string;
  whatsapp: string;
  pcId?: string;
  message?: string;
  createdAt: string;
  /** 'license': a trial, extension or Lifetime request with a PC ID (license_requests). */
  source?: 'contact' | 'license';
}

export interface AdminSession {
  email: string;
  role: 'Owner' | 'Editor';
  signedInAt: string;
}
