/* Shared public website shell (header, mobile full-height drawer, footer, WEB14 error, skeletons) */

import { initSharedUI, setWhatsAppNumber, WHATSAPP_DISPLAY } from '/shared/ui.js';
import { loadPageContent, loadSiteInfo } from './data-source.js';
import { SITE_INFO } from './site-config.js';

function getActiveNavSection(pathname) {
  if (pathname === '/' || pathname === '/index.html') return 'home';
  if (pathname.startsWith('/features')) return 'features';
  if (pathname.startsWith('/plans') || pathname.startsWith('/editions')) return 'plans';
  if (pathname.startsWith('/releases')) return 'releases';
  if (pathname.startsWith('/help')) return 'help';
  if (pathname.startsWith('/about')) return 'about';
  if (pathname.startsWith('/contact') || pathname.startsWith('/trial')) return 'contact';
  return '';
}

function getHeaderHtml(active) {
  const navItems = [
    { id: 'home', href: '/', label: 'Home' },
    { id: 'features', href: '/features/', label: 'Features' },
    { id: 'plans', href: '/plans/', label: 'Plans' },
    { id: 'releases', href: '/releases/', label: 'Releases' },
    { id: 'help', href: '/help/', label: 'Help' },
    { id: 'about', href: '/about/', label: 'About' },
    { id: 'contact', href: '/contact/', label: 'Contact' }
  ];

  const desktopLinks = navItems
    .map(
      (item) =>
        `<a class="sp-nav-link" href="${item.href}"${active === item.id ? ' aria-current="page"' : ''}>${item.label}</a>`
    )
    .join('');

  const mobileLinks = navItems
    .map(
      (item) =>
        `<a class="sp-mobile-nav-link" href="${item.href}"${active === item.id ? ' aria-current="page"' : ''} data-close-modal>${item.label}<span class="ms-icon" aria-hidden="true">chevron_right</span></a>`
    )
    .join('');

  return `
  <header class="sp-header">
    <div class="sp-container sp-header-inner">
      <a class="sp-brand" href="/">
        <img src="/shared/assets/app_logo.svg" alt="" width="32" height="32">
        <span>${SITE_INFO.brand}</span>
      </a>

      <nav class="sp-nav-desktop" aria-label="Primary navigation">
        ${desktopLinks}
      </nav>

      <div class="sp-header-actions">
        <a class="sp-btn sp-interactive" href="/download/">
          <span>Download for Windows</span>
        </a>
      </div>

      <button
        type="button"
        class="sp-menu-trigger sp-interactive"
        aria-label="Open navigation menu"
        aria-expanded="false"
        data-open-modal="site-mobile-menu"
      >
        <span class="ms-icon ms-icon--24" aria-hidden="true">menu</span>
      </button>
    </div>
  </header>

  <div class="sp-overlay sp-mobile-menu-backdrop" data-modal-id="site-mobile-menu" data-open="false" aria-hidden="true">
    <div class="sp-mobile-menu-panel sp-drawer-panel" role="dialog" aria-modal="true" aria-label="Navigation menu">
      <div class="sp-mobile-menu-top">
        <a class="sp-brand" href="/" data-close-modal>
          <img src="/shared/assets/app_logo.svg" alt="" width="28" height="28">
          <span>${SITE_INFO.brand}</span>
        </a>
        <button type="button" class="sp-btn sp-btn--icon sp-interactive" aria-label="Close navigation menu" data-close-modal>
          <span class="ms-icon ms-icon--24" aria-hidden="true">close</span>
        </button>
      </div>
      <nav class="sp-mobile-nav-list" aria-label="Mobile navigation">
        ${mobileLinks}
      </nav>
      <div class="sp-stack" style="margin-top: auto;">
        <a class="sp-btn sp-btn--cta sp-btn--full sp-interactive" href="/download/" data-close-modal>
          <span class="ms-icon" aria-hidden="true">download</span>
          <span>Download for Windows</span>
        </a>
        <a class="sp-btn sp-btn--full sp-interactive" href="/trial/" data-close-modal>
          <span>Start free trial</span>
        </a>
      </div>
    </div>
  </div>`;
}

function getFooterHtml() {
  return `
  <footer class="sp-footer">
    <div class="sp-container sp-footer-inner">
      <div class="sp-row" style="gap: 10px;">
        <img src="/shared/assets/app_logo.svg" alt="" width="24" height="24" style="border-radius: 6px;">
        <span class="type-meta">${SITE_INFO.brand} · Windows desktop software for motorcycle showrooms · © ${SITE_INFO.company}</span>
      </div>
      <nav class="sp-footer-links" aria-label="Footer navigation">
        <a href="/download/">Download</a>
        <a href="/help/install-update/">Install &amp; update guide</a>
        <a href="/about/">About us</a>
        <a href="/contact/">Contact</a>
        <a href="/privacy/">Privacy</a>
        <a href="/terms/">Terms</a>
        <a href="/account-deletion/">Account deletion</a>
      </nav>
    </div>
  </footer>`;
}

export function renderShell() {
  const headerMount = document.getElementById('site-header');
  const footerMount = document.getElementById('site-footer');
  const active = getActiveNavSection(window.location.pathname);

  if (headerMount) headerMount.innerHTML = getHeaderHtml(active);
  if (footerMount) footerMount.innerHTML = getFooterHtml();

  initSharedUI();
  applyLiveWhatsApp();
  applyPublishedContent();
}

// Pages the Website Admin edits (WA12). Their HTML is the default text; a published
// site_public/<page> replaces the tagged parts (data-cms / data-cms-section), as plain text.
const CMS_PAGES = { '/': 'home', '/features/': 'features', '/download/': 'download', '/help/': 'help', '/terms/': 'terms', '/about/': 'about' };

export async function applyPublishedContent() {
  const slug = CMS_PAGES[window.location.pathname.replace(/index\.html$/, '')];
  if (!slug) return;
  const content = await loadPageContent(slug).catch(() => null);
  if (!content) return;
  for (const key of ['headline', 'subLine', 'primaryCta', 'secondaryCta']) {
    const value = typeof content[key] === 'string' ? content[key].trim() : '';
    const el = document.querySelector(`[data-cms="${key}"]`);
    if (value && el) {
      el.textContent = value;
      el.setAttribute('data-cms-applied', '');
    }
  }
  for (const section of Array.isArray(content.sections) ? content.sections : []) {
    if (!section || typeof section.id !== 'string') continue;
    for (const part of ['heading', 'body']) {
      const value = typeof section[part] === 'string' ? section[part].trim() : '';
      const el = document.querySelector(`[data-cms-section="${CSS.escape(section.id)}"][data-cms-part="${part}"]`);
      if (value && el) el.textContent = value;
    }
  }
}

// billing/config.whatsapp may hold a newer number than the one written in the pages.
async function applyLiveWhatsApp() {
  const oldDisplay = WHATSAPP_DISPLAY;
  const info = await loadSiteInfo().catch(() => null);
  if (!info || !setWhatsAppNumber(info.whatsappE164) || WHATSAPP_DISPLAY === oldDisplay) return;
  const oldE164 = `92${oldDisplay.replace(/\D/g, '').slice(1)}`;
  document.querySelectorAll('a[href*="wa.me/"]').forEach((a) => {
    a.href = a.href.replace(`wa.me/${oldE164}`, `wa.me/${info.whatsappE164}`);
  });
  const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  for (let node = walker.nextNode(); node; node = walker.nextNode()) {
    if (node.nodeValue.includes(oldDisplay)) node.nodeValue = node.nodeValue.split(oldDisplay).join(WHATSAPP_DISPLAY);
  }
}

export function renderServiceError(container, options = {}) {
  const retryId = options.retryId || `retry-${Math.random().toString(36).slice(2, 8)}`;
  container.innerHTML = `
    <div class="sp-error-block sp-fade-in" role="alert">
      <span class="ms-icon ms-icon--24" aria-hidden="true">cloud_off</span>
      <h2 class="type-subsection">${options.title || 'Information temporarily unavailable'}</h2>
      <p class="type-meta">${options.message || 'We could not load this live section right now. You can try again or reach us on WhatsApp.'}</p>
      <div class="sp-row">
        <button id="${retryId}" type="button" class="sp-btn sp-btn--cta sp-interactive">Try again</button>
        <a class="sp-btn sp-btn--secondary sp-interactive" href="/help/">Help</a>
        <a class="sp-btn sp-btn--secondary sp-interactive" href="/contact/">Contact</a>
      </div>
    </div>
  `;
  const retryBtn = document.getElementById(retryId);
  if (retryBtn && typeof options.onRetry === 'function') {
    retryBtn.addEventListener('click', options.onRetry);
  }
}

export function renderSkeletonGrid(container, count = 3) {
  const cards = Array.from({ length: count })
    .map(
      () => `
      <div class="sp-card sp-stack">
        <div class="sp-skeleton-block sp-skeleton-title"></div>
        <div class="sp-skeleton-block sp-skeleton-line"></div>
        <div class="sp-skeleton-block sp-skeleton-line" style="width: 78%;"></div>
        <div class="sp-skeleton-block sp-skeleton-line" style="width: 55%;"></div>
      </div>`
    )
    .join('');
  container.innerHTML = `<div class="${count === 1 ? 'sp-stack' : 'sp-grid-3'}" aria-busy="true" aria-label="Loading content">${cards}</div>`;
}

export function getAndroidLineText(status = 'comingSoon') {
  if (status === 'available') return 'Android owner companion app available on Google Play.';
  if (status === 'unavailable') return 'Android companion app temporarily unavailable.';
  return 'Android owner companion app coming soon to Google Play.';
}

export function getAndroidCardHtml(status = 'comingSoon', playUrl = SITE_INFO.playStoreUrl) {
  if (status === 'available') {
    return `
      <div class="sp-stack" style="gap: 12px;">
        <h3 class="type-subsection">Android Owner Companion</h3>
        <p class="type-meta">Read-only owner dashboard paired with a QR scan from Windows Settings -&gt; Cloud.</p>
        <a class="sp-play-link sp-interactive" href="${playUrl}" target="_blank" rel="noopener noreferrer">
          <img src="/shared/assets/google-play-badge.svg" alt="Get it on Google Play" width="168" height="50">
        </a>
      </div>`;
  }
  if (status === 'unavailable') {
    return `
      <div class="sp-stack" style="gap: 12px;">
        <h3 class="type-subsection">Android Owner Companion</h3>
        <div class="sp-alert">
          <span class="ms-icon" aria-hidden="true">info</span>
          <span>Temporarily unavailable while an update prepares for Google Play.</span>
        </div>
      </div>`;
  }
  return `
    <div class="sp-stack" style="gap: 12px;">
      <div class="sp-between">
        <h3 class="type-subsection">Android Owner Companion</h3>
        <span class="sp-badge">Coming soon</span>
      </div>
      <p class="type-meta">Read-only mobile app for viewing stock, installments, and customer summaries while away from the showroom.</p>
    </div>`;
}
