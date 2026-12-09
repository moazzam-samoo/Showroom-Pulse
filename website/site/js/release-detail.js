import { getStateFlag, loadReleases } from './data-source.js';
import { escapeHtml, getQueryFlag } from './util.js';
import { renderServiceError, renderShell, renderSkeletonGrid } from './shell.js';

renderShell();

const region = document.getElementById('release-detail-region');
const crumb = document.getElementById('detail-breadcrumb-version');
let simulatedState = getStateFlag();
let RELEASES = [];
let LATEST_RELEASE = null;

function renderList(title, items) {
  if (!items || !items.length) return '';
  const li = items
    .map((text) => `<li><span class="ms-icon" aria-hidden="true">check</span><span>${text}</span></li>`)
    .join('');
  return `
    <section class="sp-card sp-stack" style="gap: 12px;">
      <h2 class="type-subsection">${title}</h2>
      <ul class="sp-checklist">${li}</ul>
    </section>`;
}

function renderDetail() {
  if (!region) return;

  if (simulatedState === 'loading') {
    renderSkeletonGrid(region, 1);
    return;
  }

  if (simulatedState === 'error') {
    renderServiceError(region, {
      title: 'Information temporarily unavailable',
      message: 'Release details could not load right now.',
      retryId: 'release-detail-retry',
      onRetry: () => {
        simulatedState = '';
        loadDetail();
      }
    });
    return;
  }

  const versionParam = (getQueryFlag('version') || LATEST_RELEASE?.version || '').trim();
  const rel = RELEASES.find((r) => r.version === versionParam);
  const latestLink = LATEST_RELEASE
    ? `<a class="sp-btn sp-btn--cta sp-interactive" href="/releases/detail/?version=${encodeURIComponent(LATEST_RELEASE.version)}">View latest (v${LATEST_RELEASE.version})</a>`
    : '';

  if (!rel) {
    if (crumb) crumb.textContent = 'Not found';
    document.title = 'Release Not Found — Showroom Pulse';
    region.innerHTML = `
      <div class="sp-empty-state sp-fade-in">
        <span class="ms-icon ms-icon--24" aria-hidden="true">error</span>
        <h1 class="type-section">Release version not found</h1>
        <p class="type-body" style="color: var(--color-text-secondary);">We could not find release notes for version "${escapeHtml(versionParam)}".</p>
        <div class="sp-row">
          ${latestLink}
          <a class="sp-btn sp-interactive" href="/releases/">All releases</a>
          <a class="sp-btn sp-btn--secondary sp-interactive" href="/download/">Download</a>
        </div>
      </div>`;
    return;
  }

  document.title = `v${rel.version} Release Notes — Showroom Pulse`;
  if (crumb) crumb.textContent = `v${rel.version}`;

  const olderBanner = rel.isLatest || !LATEST_RELEASE
    ? ''
    : `
      <div class="sp-alert" role="status">
        <span class="ms-icon" aria-hidden="true">warning</span>
        <div class="sp-between" style="flex: 1;">
          <span>This is an older version. The latest release is v${LATEST_RELEASE.version}.</span>
          <a class="sp-btn sp-btn--secondary sp-interactive" href="/releases/detail/?version=${LATEST_RELEASE.version}">Go to latest →</a>
        </div>
      </div>`;

  region.innerHTML = `
    <div class="sp-stack sp-fade-in">
      ${olderBanner}
      <div class="sp-between">
        <div class="sp-stack" style="gap: 4px;">
          <h1 class="type-title tabular-nums">Showroom Pulse v${rel.version}</h1>
          <p class="type-meta tabular-nums">${[`Build ${rel.build}`, rel.date, rel.platform, rel.size].filter(Boolean).join(' · ')}</p>
        </div>
        ${rel.isLatest ? '<span class="sp-badge sp-badge--highlight">Latest</span>' : '<span class="sp-badge">Archive</span>'}
      </div>

      <p class="type-body" style="color: var(--color-text-secondary);">${rel.summary}</p>

      ${rel.isLatest ? '<div class="sp-row"><a class="sp-btn sp-btn--cta sp-interactive" href="/download/">Download latest setup</a></div>' : ''}

      ${renderList("What's new", rel.whatsNew)}
      ${renderList('Fixes', rel.fixes)}
      ${renderList('Before updating', rel.beforeUpdating)}

      <div class="sp-row">
        <a class="sp-btn sp-interactive" href="/releases/">Back to all releases</a>
        <a class="sp-btn sp-btn--secondary sp-interactive" href="/help/install-update/#update-windows">Update instructions →</a>
      </div>
    </div>`;
}

async function loadDetail() {
  if (!region) return;
  renderSkeletonGrid(region, 1);
  if (simulatedState === 'loading') return;

  try {
    RELEASES = await loadReleases();
    LATEST_RELEASE = RELEASES.find((r) => r.isLatest) || null;
  } catch {
    simulatedState = 'error';
  }
  renderDetail();
}

loadDetail();
