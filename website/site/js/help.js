import { HELP_ARTICLES, HELP_CATEGORIES } from './help-content.js';
import { renderShell } from './shell.js';

renderShell();

const chipsRow = document.getElementById('help-category-chips');
const searchInput = document.getElementById('help-search-input');
const resultsRegion = document.getElementById('help-results-region');

let selectedCategory = 'All';
let searchQuery = '';

if (chipsRow) {
  const categoryHtml = HELP_CATEGORIES.map(
    (cat) => `<button type="button" class="sp-chip sp-interactive" data-category="${cat}" aria-pressed="false">${cat}</button>`
  ).join('');
  chipsRow.insertAdjacentHTML('beforeend', categoryHtml);

  chipsRow.querySelectorAll('button[data-category]').forEach((btn) => {
    btn.addEventListener('click', () => {
      selectedCategory = btn.dataset.category || 'All';
      chipsRow.querySelectorAll('button[data-category]').forEach((b) => {
        b.setAttribute('aria-pressed', String(b === btn));
      });
      renderArticles();
    });
  });
}

function renderArticles() {
  if (!resultsRegion) return;
  const q = searchQuery.trim().toLowerCase();

  const matches = HELP_ARTICLES.filter((art) => {
    const catOk = selectedCategory === 'All' || art.category === selectedCategory;
    if (!catOk) return false;
    if (!q) return true;
    const hay = `${art.title} ${art.summary} ${art.category} ${art.keywords}`.toLowerCase();
    return hay.includes(q);
  });

  if (!matches.length) {
    resultsRegion.innerHTML = `
      <div class="sp-empty-state sp-fade-in">
        <span class="ms-icon ms-icon--24" aria-hidden="true">search</span>
        <h2 class="type-subsection">No matching articles found</h2>
        <p class="type-meta">Try another keyword or reach our team directly for install and license help.</p>
        <div class="sp-row">
          <button id="help-clear-search" type="button" class="sp-btn sp-interactive">Reset search</button>
          <a class="sp-btn sp-btn--cta sp-interactive" href="/contact/?topic=help">Contact support</a>
        </div>
      </div>`;
    const clearBtn = document.getElementById('help-clear-search');
    if (clearBtn) {
      clearBtn.addEventListener('click', () => {
        searchQuery = '';
        selectedCategory = 'All';
        if (searchInput) searchInput.value = '';
        if (chipsRow) {
          chipsRow.querySelectorAll('button[data-category]').forEach((b) => {
            b.setAttribute('aria-pressed', String(b.dataset.category === 'All'));
          });
        }
        renderArticles();
      });
    }
    return;
  }

  const cards = matches
    .map(
      (art) => `
      <a class="sp-card sp-card--interactive sp-interactive" href="${art.url}">
        <div class="sp-between" style="margin-bottom: 8px;">
          <span class="sp-badge">${art.category}</span>
          <span class="ms-icon" aria-hidden="true">chevron_right</span>
        </div>
        <h2 class="type-subsection">${art.title}</h2>
        <p class="type-meta" style="margin-top: 6px;">${art.summary}</p>
      </a>`
    )
    .join('');

  resultsRegion.innerHTML = `<div class="sp-grid-2 sp-fade-in">${cards}</div>`;
}

if (searchInput) {
  searchInput.addEventListener('input', () => {
    searchQuery = searchInput.value;
    renderArticles();
  });
}

renderArticles();
