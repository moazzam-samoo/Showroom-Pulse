import { getStateFlag, loadReleases as fetchReleases } from './data-source.js';
import { renderServiceError, renderShell, renderSkeletonGrid } from './shell.js';

renderShell();

const listRegion = document.getElementById('releases-list-region');
let simulatedState = getStateFlag();
let RELEASES = [];

function renderReleases() {
  if (!listRegion) return;

  if (simulatedState === 'loading') {
    renderSkeletonGrid(listRegion, 3);
    return;
  }

  if (simulatedState === 'error') {
    renderServiceError(listRegion, {
      title: 'Information temporarily unavailable',
      message: 'Could not load release notes right now.',
      retryId: 'releases-retry-btn',
      onRetry: () => {
        simulatedState = '';
        loadReleases();
      }
    });
    return;
  }

  if (simulatedState === 'empty' || !RELEASES.length) {
    listRegion.innerHTML = `
      <div class="sp-empty-state sp-fade-in">
        <span class="ms-icon ms-icon--24" aria-hidden="true">new_releases</span>
        <h2 class="type-subsection">No releases found</h2>
        <p class="type-meta">Release history will appear here once published.</p>
      </div>`;
    return;
  }

  const cards = RELEASES.map((rel) => {
    return `
      <article class="sp-release-card">
        <div class="sp-between">
          <div class="sp-stack" style="gap: 4px;">
            <h2 class="type-subsection tabular-nums">Showroom Pulse v${rel.version}</h2>
            <p class="type-meta tabular-nums">${[`Build ${rel.build}`, rel.date, rel.platform, rel.size].filter(Boolean).join(' · ')}</p>
          </div>
          ${rel.isLatest ? '<span class="sp-badge sp-badge--highlight">Latest</span>' : '<span class="sp-badge">Previous</span>'}
        </div>
        <p class="type-body" style="color: var(--color-text-secondary);">${rel.summary}</p>
        <div class="sp-row">
          ${rel.isLatest ? '<a class="sp-btn sp-btn--cta sp-interactive" href="/download/">Download latest</a>' : ''}
          <a class="sp-btn ${rel.isLatest ? '' : 'sp-btn--secondary'} sp-interactive" href="/releases/detail/?version=${encodeURIComponent(rel.version)}">Read release notes</a>
        </div>
      </article>`;
  }).join('');

  listRegion.innerHTML = `<div class="sp-stack sp-fade-in">${cards}</div>`;
}

async function loadReleases() {
  if (!listRegion) return;
  renderSkeletonGrid(listRegion, 3);
  if (simulatedState === 'loading') return;

  try {
    RELEASES = await fetchReleases();
  } catch {
    simulatedState = 'error';
  }
  renderReleases();
}

loadReleases();
