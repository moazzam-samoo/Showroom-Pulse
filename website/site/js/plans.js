import { buildWhatsAppUrl } from '/shared/ui.js';
import { getStateFlag, loadPlans } from './data-source.js';
import { formatPkr } from './util.js';
import { renderServiceError, renderShell, renderSkeletonGrid } from './shell.js';

renderShell();

const waBtn = document.getElementById('plans-extend-wa');
if (waBtn) {
  waBtn.href = buildWhatsAppUrl('Hi, please share Showroom Pulse Windows license extension pricing (1 month / 6 months / 1 year).');
}

const cloudRegion = document.getElementById('plans-cloud-region');
const periodSwitch = document.getElementById('plans-period-switch');
let currentPeriod = 'monthly';
let simulatedState = getStateFlag();
let PLANS = null;

function renderCloudPlans(period) {
  if (!cloudRegion) return;

  if (simulatedState === 'loading') {
    renderSkeletonGrid(cloudRegion, 3);
    return;
  }

  if (simulatedState === 'error') {
    renderServiceError(cloudRegion, {
      title: 'Information temporarily unavailable',
      message: 'Cloud plan prices could not load right now. Windows Lifetime above works offline.',
      retryId: 'plans-retry-btn',
      onRetry: () => {
        simulatedState = '';
        loadCloudBlock();
      }
    });
    return;
  }

  if (simulatedState === 'empty' || !PLANS.cloudTiers.length) {
    cloudRegion.innerHTML = `
      <div class="sp-empty-state sp-fade-in">
        <span class="ms-icon ms-icon--24" aria-hidden="true">cloud_off</span>
        <h3 class="type-subsection">No active Cloud plans listed</h3>
        <p class="type-meta">Message us on WhatsApp 0323-2224008 or open Settings -> Cloud on Windows for current availability.</p>
      </div>`;
    return;
  }

  if (simulatedState === 'no-prices' || PLANS.cloudTiers.every((t) => !(t.prices[period] > 0))) {
    cloudRegion.innerHTML = `
      <div class="sp-empty-state sp-fade-in">
        <span class="ms-icon ms-icon--24" aria-hidden="true">payments</span>
        <h3 class="type-subsection">No prices set for this billing period yet</h3>
        <p class="type-meta">Try switching periods above or message us on WhatsApp 0323-2224008 for a quote.</p>
      </div>`;
    return;
  }

  const periodMeta = PLANS.periods.find((p) => p.id === period) || PLANS.periods[0];
  const cardsHtml = PLANS.cloudTiers
    .filter((tier) => tier.prices[period] > 0)
    .map((tier) => {
      const price = tier.prices[period];
      return `
      <article class="sp-plan-card ${tier.popular ? 'sp-plan-card--popular' : ''}">
        <div class="sp-stack" style="gap: 8px;">
          <div class="sp-between">
            <h3 class="type-subsection">${tier.name}</h3>
            ${tier.popular ? '<span class="sp-badge sp-badge--highlight">Popular</span>' : ''}
          </div>
          <p class="sp-plan-price tabular-nums">${formatPkr(price)}<span class="type-meta" style="font-weight: 400;"> ${periodMeta.suffix}</span></p>
          <p class="type-meta">${tier.summary}</p>
          <ul class="sp-checklist">
            <li><span class="ms-icon" aria-hidden="true">check</span><span class="tabular-nums">${tier.phones}</span></li>
            <li><span class="ms-icon" aria-hidden="true">check</span><span class="tabular-nums">${tier.branches}</span></li>
            <li><span class="ms-icon" aria-hidden="true">check</span><span class="tabular-nums">${tier.staff}</span></li>
            <li><span class="ms-icon" aria-hidden="true">check</span><span>${tier.support}</span></li>
          </ul>
        </div>
        <a class="sp-btn ${tier.popular ? 'sp-btn--cta' : ''} sp-btn--full sp-interactive" href="/help/install-update/#setup-cloud">Set up Cloud on Windows</a>
      </article>`;
    })
    .join('');

  cloudRegion.innerHTML = `<div class="sp-grid-3 sp-fade-in">${cardsHtml}</div>`;
}

async function loadCloudBlock() {
  if (!cloudRegion) return;
  renderSkeletonGrid(cloudRegion, 3);
  if (simulatedState === 'loading') return;

  try {
    PLANS = await loadPlans();
  } catch {
    PLANS = null;
  }
  renderLifetimeAndExtensions();
  if (!PLANS) {
    simulatedState = 'error';
  }
  renderCloudPlans(currentPeriod);
}

// Lifetime and extension prices come from billing/config; 0 or a failed read = "Ask for the price".
function renderLifetimeAndExtensions() {
  const lifetimeEl = document.getElementById('lifetime-price');
  if (lifetimeEl) {
    const price = PLANS?.lifetime?.pricePkr || 0;
    lifetimeEl.textContent = price > 0 ? formatPkr(price) : 'Ask for the price';
    lifetimeEl.removeAttribute('aria-busy');
  }
  const extendEl = document.getElementById('extend-price');
  const priced = (PLANS?.extensions || []).filter((e) => e.pricePkr > 0);
  if (extendEl && priced.length) {
    extendEl.innerHTML = priced.map((e) => `${e.duration}: ${formatPkr(e.pricePkr)}`).join('<br>');
  }
  const note = document.getElementById('plans-cloud-note');
  if (note && PLANS) {
    const discount = PLANS.lifetimeDiscountPct > 0 ? ` and a ${PLANS.lifetimeDiscountPct}% discount for Windows Lifetime owners` : '';
    note.textContent = `Includes a ${PLANS.trialDays}-day free Cloud trial${discount}.`;
  }
}

if (periodSwitch) {
  const buttons = Array.from(periodSwitch.querySelectorAll('.sp-segmented-btn'));
  buttons.forEach((btn) => {
    btn.addEventListener('click', () => {
      currentPeriod = btn.dataset.period || 'monthly';
      buttons.forEach((b) => b.setAttribute('aria-pressed', String(b === btn)));
      if (PLANS && simulatedState !== 'loading' && simulatedState !== 'error' && simulatedState !== 'empty') {
        renderCloudPlans(currentPeriod);
      }
    });
  });
}

loadCloudBlock();
