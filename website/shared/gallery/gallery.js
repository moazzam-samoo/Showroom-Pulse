import {
  buildWhatsAppUrl,
  initSharedUI,
  showToast
} from '../ui.js';

initSharedUI();

// WhatsApp prefilled sample actions
const waButtons = [
  { id: 'wa-sample-btn', msg: 'Hi, I want to know about Showroom Pulse pricing.' },
  { id: 'wa-extend-btn', msg: 'Hi, please share Showroom Pulse license extension prices.' }
];
for (const entry of waButtons) {
  const el = document.getElementById(entry.id);
  if (el) el.href = buildWhatsAppUrl(entry.msg);
}

// Simulated Download CTA feedback
const sampleDownloadBtn = document.getElementById('gallery-download-btn');
const sampleDownloadNote = document.getElementById('gallery-download-note');
if (sampleDownloadBtn && sampleDownloadNote) {
  sampleDownloadBtn.addEventListener('click', (e) => {
    e.preventDefault();
    sampleDownloadNote.hidden = false;
    sampleDownloadNote.classList.remove('sp-fade-in');
    void sampleDownloadNote.offsetWidth;
    sampleDownloadNote.classList.add('sp-fade-in');
    showToast('Download started (simulated sample)');
  });
}

// Form field validation demo submit
const sampleForm = document.getElementById('gallery-form-demo');
if (sampleForm) {
  sampleForm.addEventListener('submit', (e) => {
    e.preventDefault();
    const nameInput = document.getElementById('demo-name');
    const nameError = document.getElementById('demo-name-error');
    const phoneInput = document.getElementById('demo-phone');
    const phoneError = document.getElementById('demo-phone-error');
    let ok = true;

    if (nameInput && nameError) {
      if (!nameInput.value.trim()) {
        nameInput.setAttribute('aria-invalid', 'true');
        nameError.hidden = false;
        ok = false;
      } else {
        nameInput.removeAttribute('aria-invalid');
        nameError.hidden = true;
      }
    }

    if (phoneInput && phoneError) {
      const valid = /^03\d{2}-\d{7}$/.test(phoneInput.value.trim());
      if (!valid) {
        phoneInput.setAttribute('aria-invalid', 'true');
        phoneError.hidden = false;
        ok = false;
      } else {
        phoneInput.removeAttribute('aria-invalid');
        phoneError.hidden = true;
      }
    }

    if (ok) {
      showToast('Validation passed (mock only)');
    }
  });
}

// WEB14 Error block -> 600ms Retry -> Skeleton -> Content
const retryBtn = document.getElementById('gallery-retry-btn');
const errorStateBox = document.getElementById('gallery-error-box');
const loadingStateBox = document.getElementById('gallery-loading-box');
const recoveredStateBox = document.getElementById('gallery-recovered-box');
const resetErrorBtn = document.getElementById('gallery-reset-error-btn');

if (retryBtn && errorStateBox && loadingStateBox && recoveredStateBox) {
  retryBtn.addEventListener('click', () => {
    errorStateBox.hidden = true;
    loadingStateBox.hidden = false;
    recoveredStateBox.hidden = true;

    setTimeout(() => {
      loadingStateBox.hidden = true;
      recoveredStateBox.hidden = false;
      recoveredStateBox.classList.remove('sp-fade-in');
      void recoveredStateBox.offsetWidth;
      recoveredStateBox.classList.add('sp-fade-in');
      showToast('Sample data loaded');
    }, 600);
  });
}

if (resetErrorBtn && errorStateBox && loadingStateBox && recoveredStateBox) {
  resetErrorBtn.addEventListener('click', () => {
    recoveredStateBox.hidden = true;
    loadingStateBox.hidden = true;
    errorStateBox.hidden = false;
  });
}

// Android status switcher preview (comingSoon / available / unavailable)
const androidSwitcher = document.getElementById('android-status-switch');
const androidPanels = {
  comingSoon: document.getElementById('android-state-coming-soon'),
  available: document.getElementById('android-state-available'),
  unavailable: document.getElementById('android-state-unavailable')
};

if (androidSwitcher) {
  androidSwitcher.querySelectorAll('.sp-segmented-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      const state = btn.dataset.androidState || 'comingSoon';
      Object.entries(androidPanels).forEach(([key, panel]) => {
        if (!panel) return;
        const active = key === state;
        panel.hidden = !active;
        if (active) {
          panel.classList.remove('sp-fade-in');
          void panel.offsetWidth;
          panel.classList.add('sp-fade-in');
        }
      });
    });
  });
}

// Toast manual demo button
const toastDemoBtn = document.getElementById('gallery-toast-btn');
if (toastDemoBtn) {
  toastDemoBtn.addEventListener('click', () => {
    showToast('Settings saved locally (simulated)');
  });
}

// Reduced motion preview toggle
const reduceMotionToggle = document.getElementById('toggle-reduced-motion');
if (reduceMotionToggle) {
  reduceMotionToggle.addEventListener('click', () => {
    const enabled = document.documentElement.classList.toggle('sp-reduce-motion');
    reduceMotionToggle.setAttribute('aria-pressed', String(enabled));
    const label = reduceMotionToggle.querySelector('[data-motion-label]');
    if (label) {
      label.textContent = enabled ? 'Reduced motion: On (<= 90ms fades)' : 'Simulate reduced motion';
    }
    showToast(enabled ? 'Reduced motion preview enabled' : 'Standard smooth transitions enabled');
  });
}
