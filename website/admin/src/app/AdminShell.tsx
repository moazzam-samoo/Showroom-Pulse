import React, { useState } from 'react';
import { Link, NavLink, useNavigate } from 'react-router-dom';
import { Icon } from '../components/AdminUI';
import type { AdminSession } from '../data/types';

const NAV_ITEMS = [
  { to: '/', label: 'Dashboard', icon: 'dashboard', end: true },
  { to: '/releases', label: 'Windows Releases', icon: 'rocket_launch' },
  { to: '/android', label: 'Android', icon: 'android' },
  { to: '/content', label: 'Website Content', icon: 'edit_note' },
  { to: '/media', label: 'Media', icon: 'photo_library' },
  { to: '/plans', label: 'Plans Preview', icon: 'credit_card' },
  { to: '/activity', label: 'Activity', icon: 'history' },
  { to: '/support', label: 'Support', icon: 'support_agent' },
  { to: '/settings', label: 'Settings', icon: 'settings' }
];

export function AdminShell({
  session,
  onSignOut,
  children
}: {
  session: AdminSession;
  onSignOut: () => void;
  children: React.ReactNode;
}) {
  const [drawerOpen, setDrawerOpen] = useState(false);
  const navigate = useNavigate();

  const renderLinks = (onSelect?: () => void) => (
    <nav className="space-y-1" aria-label="Admin navigation">
      {NAV_ITEMS.map((item) => (
        <NavLink
          key={item.to}
          to={item.to}
          end={item.end}
          onClick={onSelect}
          className={({ isActive }) =>
            `flex items-center gap-3 px-3 min-h-[44px] rounded-control text-meta font-medium transition-colors ${
              isActive
                ? 'bg-cyan-soft text-navy font-semibold border border-cyan'
                : 'text-secondary hover:bg-card hover:text-navy border border-transparent'
            }`
          }
        >
          <Icon name={item.icon} />
          <span>{item.label}</span>
        </NavLink>
      ))}
    </nav>
  );

  return (
    <div className="min-h-screen flex bg-white text-navy">
      {/* Desktop persistent sidebar */}
      <aside className="hidden lg:flex lg:w-64 lg:flex-col lg:shrink-0 border-r border-border-subtle bg-white p-4 justify-between">
        <div className="space-y-6">
          <Link to="/" className="flex items-center gap-2.5 px-1 min-h-[44px] text-navy no-underline">
            <img src="/shared/assets/app_logo.svg" alt="" width={30} height={30} className="rounded-control" />
            <div>
              <div className="text-[16px] font-bold leading-5 text-navy">Showroom Pulse</div>
              <div className="text-[12px] text-secondary">Website Admin</div>
            </div>
          </Link>
          {renderLinks()}
        </div>

        <div className="pt-4 border-t border-border-subtle space-y-2">
          <div className="px-2 text-[13px] text-secondary truncate">{session.email}</div>
          <button
            type="button"
            onClick={() => navigate('/settings')}
            className="w-full flex items-center justify-between px-3 min-h-[44px] rounded-control border border-border-subtle bg-card text-meta font-medium text-navy hover:bg-selected"
          >
            <span>Role: {session.role}</span>
            <Icon name="chevron_right" />
          </button>
        </div>
      </aside>

      {/* Main area */}
      <div className="flex-1 min-w-0 flex flex-col">
        <header className="sticky top-0 z-30 h-16 bg-white border-b border-border-subtle px-4 md:px-6 flex items-center justify-between gap-3">
          <div className="flex items-center gap-2 lg:hidden">
            <button
              type="button"
              onClick={() => setDrawerOpen(true)}
              aria-label="Open admin menu"
              className="min-w-[44px] min-h-[44px] inline-flex items-center justify-center rounded-control border border-border-control bg-white hover:bg-card"
            >
              <Icon name="menu" size={24} />
            </button>
            <Link to="/" className="flex items-center gap-2 font-bold text-navy no-underline">
              <img src="/shared/assets/app_logo.svg" alt="" width={26} height={26} className="rounded-[6px]" />
              <span>Admin</span>
            </Link>
          </div>

          <div className="hidden lg:block text-meta text-secondary">
            Manage releases, website content, and support requests
          </div>

          <div className="flex items-center gap-2">
            <a
              href="/"
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex items-center gap-1.5 min-h-[44px] px-3 rounded-control border border-border-control bg-white text-meta font-semibold text-navy no-underline hover:bg-card"
            >
              <Icon name="open_in_new" />
              <span className="hidden sm:inline">View website</span>
            </a>
            <button
              type="button"
              onClick={onSignOut}
              className="hidden sm:inline-flex items-center gap-1.5 min-h-[44px] px-3 rounded-control border border-transparent text-meta font-semibold text-cyan-ink hover:bg-card hover:text-navy"
            >
              <Icon name="logout" />
              <span>Sign out</span>
            </button>
          </div>
        </header>

        <main className="flex-1 p-4 md:p-6 max-w-[1160px] w-full mx-auto sp-fade-in">
          {children}
        </main>
      </div>

      {/* Mobile full-height navigation drawer */}
      {drawerOpen ? (
        <div
          className="fixed inset-0 z-50 bg-navy/40 flex lg:hidden sp-fade-in"
          onClick={(e) => {
            if (e.target === e.currentTarget) setDrawerOpen(false);
          }}
          role="dialog"
          aria-modal="true"
          aria-label="Admin navigation menu"
        >
          <div className="w-[290px] max-w-[85vw] h-full bg-white border-r border-border-subtle p-4 flex flex-col justify-between overflow-y-auto">
            <div className="space-y-4">
              <div className="flex items-center justify-between pb-3 border-b border-border-subtle">
                <span className="font-bold text-navy">Showroom Pulse Admin</span>
                <button
                  type="button"
                  onClick={() => setDrawerOpen(false)}
                  aria-label="Close admin menu"
                  className="min-w-[44px] min-h-[44px] inline-flex items-center justify-center rounded-control border border-border-control"
                >
                  <Icon name="close" />
                </button>
              </div>
              {renderLinks(() => setDrawerOpen(false))}
            </div>
            <div className="pt-4 border-t border-border-subtle space-y-2">
              <div className="text-[13px] text-secondary truncate">{session.email} ({session.role})</div>
              <button
                type="button"
                onClick={() => {
                  setDrawerOpen(false);
                  onSignOut();
                }}
                className="w-full flex items-center justify-center gap-2 min-h-[44px] rounded-control border border-navy font-semibold text-navy hover:bg-card"
              >
                <Icon name="logout" />
                <span>Sign out</span>
              </button>
            </div>
          </div>
        </div>
      ) : null}
    </div>
  );
}
