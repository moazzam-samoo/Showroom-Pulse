import { initAccordions, initCopyButtons, showToast } from '/shared/ui.js';
import { getStateFlag, IS_PREVIEW, loadAndroid, loadLatestRelease } from './data-source.js';
import { SITE_INFO } from './site-config.js';
import { getAndroidCardHtml, renderServiceError, renderShell, renderSkeletonGrid } from './shell.js';

renderShell();

const androidCard = document.getElementById('download-android-card');
if (androidCard) {
  loadAndroid().then(({ status, playUrl }) => {
    androidCard.innerHTML = getAndroidCardHtml(status, playUrl);
  });
}

const mainRegion = document.getElementById('download-main-region');
let simulatedState = getStateFlag();
let LATEST_RELEASE = null;

function renderDownloadCard() {
  if (!mainRegion) return;

  if (simulatedState === 'loading') {
    renderSkeletonGrid(mainRegion, 1);
    return;
  }

  if (simulatedState === 'error') {
    renderServiceError(mainRegion, {
      title: 'Information temporarily unavailable',
      message: 'We could not check the latest Windows installer right now.',
      retryId: 'download-retry-btn',
      onRetry: () => {
        simulatedState = '';
        loadDownload();
      }
    });
    return;
  }

  // Only a verified, published release is offered (plan §12.6); none → this state.
  if (simulatedState === 'empty' || !LATEST_RELEASE || (!IS_PREVIEW && !LATEST_RELEASE.url)) {
    mainRegion.innerHTML = `
      <div class="sp-empty-state sp-fade-in">
        <span class="ms-icon ms-icon--24" aria-hidden="true">folder_open</span>
        <h2 class="type-subsection">No Windows release is currently published</h2>
        <p class="type-meta">Check older release notes or message us on WhatsApp 0323-2224008 if you need an installer link.</p>
        <div class="sp-row">
          <a class="sp-btn sp-interactive" href="/releases/">View release history</a>
          <a class="sp-btn sp-btn--secondary sp-interactive" href="/contact/?topic=help">Contact support</a>
        </div>
      </div>`;
    return;
  }

  const r = LATEST_RELEASE;
  const shareUrl = `${SITE_INFO.domain}/download/`;

  mainRegion.innerHTML = `
    <article class="sp-release-card sp-fade-in">
      <div class="sp-between">
        <div class="sp-stack" style="gap: 4px;">
          <h2 class="type-section tabular-nums">Showroom Pulse v${r.version}</h2>
          <p class="type-meta tabular-nums">Build ${r.build} · ${r.date}</p>
        </div>
        <span class="sp-badge sp-badge--highlight">Latest</span>
      </div>

      <div class="sp-meta-row tabular-nums">
        <span><strong>File:</strong> ${r.fileName}</span>
        <span><strong>Platform:</strong> ${r.platform}</span>
        ${r.size ? `<span><strong>Size:</strong> ${r.size}</span>` : ''}
      </div>

      <p class="type-body" style="color: var(--color-text-secondary);">${r.summary}</p>

      <div class="sp-row">
        <a id="download-setup-btn" class="sp-btn sp-btn--cta sp-interactive" href="${IS_PREVIEW ? '#download-started' : r.url}" ${IS_PREVIEW ? '' : 'download rel="noopener"'}>
          <span class="ms-icon" aria-hidden="true">download</span>
          <span>Download setup</span>
        </a>
        <button
          id="copy-download-link-btn"
          type="button"
          class="sp-btn sp-interactive"
          data-copy-text="${shareUrl}"
          data-copy-toast="Download link copied"
        >
          <span class="ms-icon" aria-hidden="true">content_copy</span>
          <span data-copy-label>Copy download link</span>
        </button>
      </div>

      <div id="download-started" class="sp-alert" hidden role="status">
        <span class="ms-icon" aria-hidden="true">check_circle</span>
        <div>
          <p class="type-body"><strong>Download started</strong>${IS_PREVIEW ? ' <span class="type-meta">(UI simulation — no executable downloaded)</span>' : ''}</p>
          <p class="type-meta">When finished, double-click <span class="tabular-nums">${r.fileName}</span> on your Windows PC.</p>
        </div>
      </div>

      <div class="sp-accordion">
        <div class="sp-accordion-item" data-open="false">
          <button type="button" class="sp-accordion-trigger sp-interactive" aria-expanded="false">
            <span>File details</span>
            <span class="ms-icon sp-accordion-chevron" aria-hidden="true">expand_more</span>
          </button>
          <div class="sp-accordion-panel">
            <div class="sp-accordion-inner">
              <div class="sp-accordion-content sp-stack" style="gap: 6px;">
                <div><strong>Architecture:</strong> Windows 10 / 11 64-bit (x64)</div>
                <div class="tabular-nums" style="word-break: break-all;"><strong>SHA-256:</strong> ${r.sha256}</div>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="sp-row">
        <a class="sp-btn sp-btn--secondary sp-interactive" href="/releases/detail/?version=${encodeURIComponent(r.version)}">Release notes →</a>
        <a class="sp-btn sp-btn--secondary sp-interactive" href="/help/install-update/#install-windows">How to install →</a>
      </div>
    </article>`;

  initAccordions();
  initCopyButtons();

  const dlBtn = document.getElementById('download-setup-btn');
  const dlAlert = document.getElementById('download-started');
  if (dlBtn && dlAlert) {
    dlBtn.addEventListener('click', (e) => {
      if (IS_PREVIEW) e.preventDefault();
      dlAlert.hidden = false;
      dlAlert.classList.remove('sp-fade-in');
      void dlAlert.offsetWidth;
      dlAlert.classList.add('sp-fade-in');
      showToast('Download started');
    });
  }
}

async function loadDownload() {
  if (!mainRegion) return;
  renderSkeletonGrid(mainRegion, 1);
  if (simulatedState === 'loading') return;

  try {
    LATEST_RELEASE = await loadLatestRelease();
  } catch {
    simulatedState = 'error';
  }
  renderDownloadCard();
}

loadDownload();
