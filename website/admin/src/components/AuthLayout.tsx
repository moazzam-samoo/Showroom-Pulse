import React from 'react';
import { Icon } from './AdminUI';

export function AuthLayout({ children }: { children: React.ReactNode }) {
  return (
    <div className="min-h-screen flex flex-col lg:grid lg:grid-cols-12 bg-card text-navy">
      {/* Mobile / tablet compact top brand bar */}
      <header className="flex lg:hidden items-center justify-between bg-navy text-white px-4 py-3.5 border-b border-navy">
        <div className="flex items-center gap-2.5">
          <span className="w-9 h-9 rounded-control bg-white inline-flex items-center justify-center shrink-0">
            <img src="/shared/assets/app_logo.svg" alt="" width={24} height={24} />
          </span>
          <div>
            <div className="text-[15px] font-bold leading-4">Showroom Pulse</div>
            <div className="text-[12px] text-white/75">Website Admin</div>
          </div>
        </div>
        <a
          href="/"
          className="inline-flex items-center gap-1 min-h-[40px] px-3 rounded-control border border-white/25 text-[13px] font-medium text-white no-underline hover:bg-white/10"
        >
          <span>Public site</span>
          <Icon name="open_in_new" />
        </a>
      </header>

      {/* Desktop left navy brand panel */}
      <aside className="hidden lg:flex lg:col-span-6 flex-col justify-between bg-navy text-white p-10 xl:p-12 border-r border-border-subtle">
        <div className="flex items-center gap-3">
          <span className="w-10 h-10 rounded-card bg-white inline-flex items-center justify-center shrink-0">
            <img src="/shared/assets/app_logo.svg" alt="" width={28} height={28} />
          </span>
          <div>
            <div className="text-[17px] font-bold leading-5 text-white">Showroom Pulse</div>
            <div className="text-[13px] text-white/70">Website Admin</div>
          </div>
        </div>

        <div className="space-y-6 max-w-lg my-8">
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-[6px] border border-cyan text-cyan-soft text-[13px] font-semibold">
            Owner Console · v1.0.6
          </span>
          <h2 className="text-[36px] leading-[44px] font-bold text-white tracking-[-0.015em]">
            Manage releases, content, and owner requests.
          </h2>
          <p className="text-body text-white/80">
            Publish verified Windows setups, update Google Play availability, and reply to showroom trial requests on WhatsApp from one console.
          </p>

          <div className="rounded-card border border-white/20 bg-white/5 overflow-hidden">
            <img
              src="/shared/assets/screenshots/dashboard.webp"
              alt="Showroom Pulse Windows application dashboard"
              width={1280}
              height={720}
              className="w-full h-auto"
            />
            <div className="px-4 py-2.5 border-t border-white/15 flex items-center justify-between text-[13px] text-white/80 tabular-nums">
              <span>Latest Windows setup: v1.0.6</span>
              <span>UI Preview</span>
            </div>
          </div>
        </div>

        <div className="flex items-center justify-between text-[13px] text-white/70">
          <span>© Coding District</span>
          <a href="/" className="inline-flex items-center gap-1 text-white no-underline hover:underline">
            <span>View public website</span>
            <Icon name="open_in_new" />
          </a>
        </div>
      </aside>

      {/* Right / centered auth form canvas */}
      <main className="flex-1 lg:col-span-6 flex items-center justify-center p-4 sm:p-8 bg-card">
        <div className="w-full max-w-[440px] bg-white border border-border-subtle rounded-dialog p-6 sm:p-8 space-y-5 sp-fade-in">
          {children}
        </div>
      </main>
    </div>
  );
}
