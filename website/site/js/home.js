import { loadAndroid, loadLatestRelease } from './data-source.js';
import { getAndroidLineText, renderShell } from './shell.js';

renderShell();

// Looping hero headline animation (paused automatically under prefers-reduced-motion)
const HERO_HEADLINES = [
  'Your showroom,<br>in one place.',
  'Stock &amp; sales,<br>always clear.',
  'Every installment,<br>tracked on time.',
  'Available cash,<br>under control.'
];
const heroHeadlineEl = document.getElementById('home-hero-headline');
const prefersReducedMotion =
  typeof window !== 'undefined' &&
  typeof window.matchMedia === 'function' &&
  window.matchMedia('(prefers-reduced-motion: reduce)').matches;

if (heroHeadlineEl && !prefersReducedMotion) {
  let headlineIndex = 0;
  const timer = setInterval(() => {
    // a headline published from the Website Admin stays as written
    if (heroHeadlineEl.hasAttribute('data-cms-applied')) {
      clearInterval(timer);
      return;
    }
    heroHeadlineEl.classList.add('sp-rotator-exit');
    setTimeout(() => {
      if (heroHeadlineEl.hasAttribute('data-cms-applied')) return;
      headlineIndex = (headlineIndex + 1) % HERO_HEADLINES.length;
      heroHeadlineEl.innerHTML = HERO_HEADLINES[headlineIndex];
      heroHeadlineEl.classList.remove('sp-rotator-exit');
      heroHeadlineEl.classList.remove('sp-rotator-enter');
      void heroHeadlineEl.offsetWidth;
      heroHeadlineEl.classList.add('sp-rotator-enter');
    }, 180);
  }, 3200);
}

// Tab switcher specifically inside Hero Product Preview
const tabButtons = Array.from(document.querySelectorAll('.sp-mockup-tab'));
tabButtons.forEach((btn) => {
  btn.addEventListener('click', () => {
    const val = btn.dataset.value || '';
    tabButtons.forEach((b) => b.setAttribute('aria-selected', String(b === btn)));
    document.querySelectorAll('[data-tab-group="home-preview"]').forEach((panel) => {
      const match = panel.dataset.tabPanel === val;
      panel.hidden = !match;
      if (match) {
        panel.classList.remove('sp-fade-in');
        void panel.offsetWidth;
        panel.classList.add('sp-fade-in');
      }
    });
  });
});

// Version lines follow the published release; they stay as written in the page if none loads.
loadLatestRelease()
  .then((latest) => {
    if (!latest) return;
    const mobileVerLine = document.getElementById('home-version-line-mobile');
    if (mobileVerLine) mobileVerLine.textContent = `v${latest.version} · Windows x64`;
    const mockupVer = document.getElementById('home-mockup-version');
    if (mockupVer) mockupVer.textContent = `v${latest.version}`;
    const bottomFile = document.getElementById('home-bottom-file');
    if (bottomFile && latest.fileName) bottomFile.innerHTML = `Get ${latest.fileName} for Windows x64.`;
  })
  .catch(() => {});

function playBadge(playUrl) {
  return `
    <a class="sp-play-link sp-interactive" href="${playUrl}" target="_blank" rel="noopener noreferrer">
      <img src="/shared/assets/google-play-badge.svg" alt="Get it on Google Play" width="168" height="50">
    </a>`;
}

loadAndroid().then(({ status: androidStatus, playUrl }) => {
  const androidStatusBox = document.getElementById('home-android-status');
  const androidLine = document.getElementById('home-android-line');
  if (androidStatus === 'available' && androidStatusBox) {
    androidStatusBox.innerHTML = playBadge(playUrl);
  } else if (androidLine) {
    androidLine.textContent = getAndroidLineText(androidStatus);
  }

  const androidBadgeMount = document.getElementById('home-android-badge');
  if (androidBadgeMount) {
    if (androidStatus === 'available') {
      androidBadgeMount.innerHTML = playBadge(playUrl);
    } else if (androidStatus === 'unavailable') {
      androidBadgeMount.innerHTML = `<span class="sp-badge">Android temporarily unavailable</span>`;
    } else {
      androidBadgeMount.innerHTML = `<span class="sp-badge">Android coming soon</span>`;
    }
  }
});

// Authored by: Moazzam Samoo
