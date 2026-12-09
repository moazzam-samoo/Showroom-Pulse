import {
  buildWhatsAppUrl,
  formatPakistaniPhone,
  isValidPakistaniMobile,
  showToast
} from '/shared/ui.js';
import { IS_PREVIEW, loadPaymentAccounts, loadPlans, sendRequest } from './data-source.js';
import { formatPkr, getQueryFlag, isValidPcId } from './util.js';
import { renderShell } from './shell.js';

renderShell();

const TOPICS = [
  { id: 'trial', label: 'Free 15-day trial', needsPcId: true },
  { id: 'lifetime', label: 'Buy Lifetime', needsPcId: true },
  { id: 'extend', label: 'Extend my license', needsPcId: true },
  { id: 'help', label: 'Help with install or update', needsPcId: false },
  { id: 'other', label: 'Something else', needsPcId: false }
];

// Prices and payment accounts come from billing/config (live) or the sample data (preview).
let PLANS = null;
let PAYMENT_ACCOUNTS = [];

const mount = document.getElementById('contact-flow-mount');
const defaultTopicAttr = mount?.dataset.defaultTopic || '';

const rawTopic = (getQueryFlag('topic') || defaultTopicAttr || '').trim().toLowerCase();
const rawPc = (getQueryFlag('pc') || '').trim();
const hasValidDeepLinkPc = isValidPcId(rawPc);
const validTopicIds = new Set(TOPICS.map((t) => t.id));
const initialTopic = validTopicIds.has(rawTopic) ? rawTopic : '';
const isDeepLink3Slide = hasValidDeepLinkPc && ['trial', 'extend', 'lifetime'].includes(initialTopic);

const state = {
  // Logical steps: ['topic', 'identity', 'phone', 'detail'] (deep-link skips 'topic')
  steps: isDeepLink3Slide ? ['identity', 'phone', 'detail'] : ['topic', 'identity', 'phone', 'detail'],
  stepIndex: 0,
  direction: 'forward',
  topic: initialTopic,
  name: '',
  showroom: '',
  phone: '',
  pcId: hasValidDeepLinkPc ? rawPc : '',
  pcLocked: hasValidDeepLinkPc,
  message: '',
  honeypot: '',
  status: 'idle', // 'idle' | 'sending' | 'done' | 'offline' | 'duplicate' | 'error'
  errors: {}
};

function getTopicObj() {
  return TOPICS.find((t) => t.id === state.topic) || null;
}

function buildPrefilledMessage() {
  const topicLabel = getTopicObj()?.label || 'Showroom Pulse enquiry';
  const lines = [`Assalam-o-Alaikum, Topic: ${topicLabel}`];
  if (state.name.trim()) lines.push(`Name: ${state.name.trim()}`);
  if (state.showroom.trim()) lines.push(`Showroom: ${state.showroom.trim()}`);
  if (state.phone.trim()) lines.push(`WhatsApp: ${state.phone.trim()}`);
  if (state.pcId.trim()) lines.push(`PC ID: ${state.pcId.trim()}`);
  if (state.message.trim()) lines.push(`Details: ${state.message.trim()}`);
  return lines.join('\n');
}

function focusHeading() {
  requestAnimationFrame(() => {
    const h = mount?.querySelector('[data-slide-heading]');
    if (h) h.focus();
  });
}

function validateCurrentStep() {
  const stepName = state.steps[state.stepIndex];
  const errs = {};

  if (stepName === 'topic' && !state.topic) {
    errs.topic = 'Please choose how we can help.';
  }
  if (stepName === 'identity') {
    if (!state.name.trim()) errs.name = 'Enter your name.';
    const optionalShowroom = state.topic === 'help' || state.topic === 'other';
    if (!optionalShowroom && !state.showroom.trim()) {
      errs.showroom = 'Enter your showroom name.';
    }
  }
  if (stepName === 'phone') {
    if (!isValidPakistaniMobile(state.phone)) {
      errs.phone = 'Enter an 11-digit WhatsApp number starting with 03 (e.g. 0323-2224008).';
    }
  }
  if (stepName === 'detail') {
    const topicObj = getTopicObj();
    if (topicObj && !topicObj.needsPcId && !state.message.trim()) {
      errs.message = 'Write one short sentence so we know what you need.';
    }
    if (topicObj && topicObj.needsPcId && !state.pcLocked && state.pcId.trim() && !isValidPcId(state.pcId)) {
      errs.pcId = 'This is not a PC ID. A PC ID has 5 groups of letters and numbers, like 4C4C4544-0042-3510-8050-B4C04F4E4B32. Copy it from the app (Settings -> License), or leave it empty.';
    }
  }

  state.errors = errs;
  return Object.keys(errs).length === 0;
}

async function submitFlow() {
  if (state.honeypot) {
    // Silent mock accept for bots filling the honeypot field
    state.status = 'done';
    render();
    focusHeading();
    return;
  }

  state.status = 'sending';
  render();

  try {
    const result = await sendRequest({
      topic: state.topic,
      name: state.name,
      showroom: state.showroom,
      phone: state.phone,
      pcId: isValidPcId(state.pcId) ? state.pcId.trim() : '',
      pcFromApp: state.pcLocked,
      message: state.message,
      pricePkr: state.topic === 'lifetime' ? PLANS?.lifetime?.pricePkr || 0 : 0
    });
    state.status = result === 'duplicate' ? 'duplicate' : 'done';
    if (state.status === 'done') showToast(IS_PREVIEW ? 'Request saved (simulated)' : 'Request sent');
  } catch (err) {
    state.status = err && err.code === 'offline' ? 'offline' : 'error';
  }
  render();
  focusHeading();
}

function goNext() {
  if (!validateCurrentStep()) {
    render();
    return;
  }
  if (state.stepIndex < state.steps.length - 1) {
    state.stepIndex += 1;
    state.direction = 'forward';
    state.errors = {};
    render();
    focusHeading();
  } else {
    submitFlow();
  }
}

function goBack() {
  if (state.status !== 'idle' && state.status !== 'sending') {
    state.status = 'idle';
    state.direction = 'back';
    render();
    focusHeading();
    return;
  }
  if (state.stepIndex > 0) {
    state.stepIndex -= 1;
    state.direction = 'back';
    state.errors = {};
    render();
    focusHeading();
  }
}

function priceBadge() {
  if (state.topic === 'lifetime') {
    const price = PLANS?.lifetime?.pricePkr || 0;
    return price > 0 ? formatPkr(price) : 'Ask for the price';
  }
  return 'Ask for the price';
}

function extensionPrices() {
  if (state.topic !== 'extend') return '';
  const priced = (PLANS?.extensions || []).filter((e) => e.pricePkr > 0);
  if (!priced.length) return '';
  return `<p class="type-body tabular-nums">${priced.map((e) => `${e.duration}: ${formatPkr(e.pricePkr)}`).join(' · ')}</p>`;
}

function renderDoneOrVariant() {
  const waHref = buildWhatsAppUrl(buildPrefilledMessage());
  const topicObj = getTopicObj();
  const isLifetimeOrExtend = state.topic === 'lifetime' || state.topic === 'extend';

  if (state.status === 'offline') {
    return `
      <div class="sp-stack sp-fade-in">
        ${IS_PREVIEW ? '<span class="sp-badge">Offline simulation</span>' : ''}
        <h1 class="type-section" data-slide-heading tabindex="-1">No internet connection right now</h1>
        <p class="type-body" style="color: var(--color-text-secondary);">Your answers are kept right here. You can send them straight on WhatsApp or try again once connected.</p>
        <div class="sp-row">
          <a class="sp-btn sp-btn--cta sp-interactive" href="${waHref}" target="_blank" rel="noopener noreferrer">
            <span class="ms-icon" aria-hidden="true">chat</span>
            <span>Send on WhatsApp</span>
          </a>
          <button id="contact-retry-btn" type="button" class="sp-btn sp-interactive">Try again</button>
          <button id="contact-back-btn" type="button" class="sp-btn sp-btn--secondary sp-interactive">Back</button>
        </div>
      </div>`;
  }

  if (state.status === 'duplicate') {
    return `
      <div class="sp-stack sp-fade-in">
        <div class="sp-alert">
          <span class="ms-icon" aria-hidden="true">info</span>
          <span>A request for this WhatsApp number or PC ID is already open.</span>
        </div>
        <h1 class="type-section" data-slide-heading tabindex="-1">Already requested</h1>
        <p class="type-body" style="color: var(--color-text-secondary);">Tap Send on WhatsApp to follow up faster, or edit your details.</p>
        <div class="sp-row">
          <a class="sp-btn sp-btn--cta sp-interactive" href="${waHref}" target="_blank" rel="noopener noreferrer">
            <span class="ms-icon" aria-hidden="true">chat</span>
            <span>Send on WhatsApp</span>
          </a>
          <button id="contact-back-btn" type="button" class="sp-btn sp-interactive">Edit details</button>
        </div>
      </div>`;
  }

  if (state.status === 'error') {
    return `
      <div class="sp-error-block sp-fade-in" role="alert">
        <span class="ms-icon ms-icon--24" aria-hidden="true">cloud_off</span>
        <h1 class="type-section" data-slide-heading tabindex="-1">Information temporarily unavailable</h1>
        <p class="type-meta">We could not send your request right now. Your details are still saved below so you can message WhatsApp directly.</p>
        <div class="sp-row">
          <a class="sp-btn sp-btn--cta sp-interactive" href="${waHref}" target="_blank" rel="noopener noreferrer">Send on WhatsApp</a>
          <button id="contact-retry-btn" type="button" class="sp-btn sp-interactive">Try again</button>
          <button id="contact-back-btn" type="button" class="sp-btn sp-btn--secondary sp-interactive">Back</button>
        </div>
      </div>`;
  }

  const paymentBlock = isLifetimeOrExtend
    ? `
      <div class="sp-card sp-card--muted sp-stack" style="gap: 10px;">
        <div class="sp-between">
          <h2 class="type-subsection">${state.topic === 'lifetime' ? 'Windows Lifetime Price' : 'License Extension'}</h2>
          <span class="sp-badge tabular-nums">${priceBadge()}</span>
        </div>
        ${extensionPrices()}
        <p class="type-meta">${PAYMENT_ACCOUNTS.length ? 'Pay to one of these accounts, then send the receipt on WhatsApp along with your PC ID.' : 'We will send the payment details on WhatsApp.'}</p>
        <div class="sp-stack" style="gap: 8px;">
          ${PAYMENT_ACCOUNTS.map(
            (acc) => `
            <div class="sp-card" style="padding: 12px;">
              <div class="type-meta"><strong>${acc.method}</strong> · ${acc.title}</div>
              <div class="type-body tabular-nums"><strong>${acc.number}</strong></div>
            </div>`
          ).join('')}
        </div>
      </div>`
    : '';

  return `
    <div class="sp-stack sp-fade-in">
      <div class="sp-row">
        <span class="ms-icon ms-icon--24" aria-hidden="true">check_circle</span>
        <span class="sp-badge sp-badge--highlight">${IS_PREVIEW ? 'Request sent (UI mock)' : 'Request sent'}</span>
      </div>
      <h1 class="type-section" data-slide-heading tabindex="-1">Request sent</h1>
      <p class="type-body" style="color: var(--color-text-secondary);">
        What happens next: we verify your details for <strong>${topicObj?.label || 'Showroom Pulse'}</strong> and message you back on WhatsApp <span class="tabular-nums">${state.phone}</span>.
      </p>

      ${paymentBlock}

      <div class="sp-row">
        <a class="sp-btn sp-btn--cta sp-interactive" href="${waHref}" target="_blank" rel="noopener noreferrer">
          <span class="ms-icon" aria-hidden="true">chat</span>
          <span>Send on WhatsApp</span>
        </a>
        <a class="sp-btn sp-interactive" href="/download/">
          <span class="ms-icon" aria-hidden="true">download</span>
          <span>Download for Windows</span>
        </a>
      </div>
      <div>
        <button id="contact-restart-btn" type="button" class="sp-btn sp-btn--secondary sp-interactive">Start another request</button>
      </div>
    </div>`;
}

function renderSlideBody() {
  const total = state.steps.length;
  const currentNum = state.stepIndex + 1;
  const stepName = state.steps[state.stepIndex];
  const pct = Math.round((currentNum / total) * 100);
  const animClass = state.direction === 'back' ? 'sp-slide-back' : 'sp-slide-forward';
  const waHref = buildWhatsAppUrl(buildPrefilledMessage());

  let questionHtml = '';

  if (stepName === 'topic') {
    const chips = TOPICS.map((t) => {
      const selected = state.topic === t.id;
      return `
        <button
          type="button"
          class="sp-chip sp-topic-choice sp-interactive"
          data-topic-choice="${t.id}"
          aria-pressed="${selected}"
        >
          <span class="ms-icon" aria-hidden="true">${selected ? 'check_circle' : 'chevron_right'}</span>
          <span>${t.label}</span>
        </button>`;
    }).join('');

    questionHtml = `
      <div class="sp-stack ${animClass}">
        <h1 class="type-section" data-slide-heading tabindex="-1">How can we help?</h1>
        <div class="sp-stack" style="gap: 10px;" role="group" aria-label="Select a topic">${chips}</div>
        ${
          state.errors.topic
            ? `<p class="sp-field-error"><span class="ms-icon" aria-hidden="true">error</span><span>${state.errors.topic}</span></p>`
            : ''
        }
      </div>`;
  } else if (stepName === 'identity') {
    const showroomOptional = state.topic === 'help' || state.topic === 'other';
    questionHtml = `
      <div class="sp-stack ${animClass}">
        <h1 class="type-section" data-slide-heading tabindex="-1">Your name and showroom?</h1>
        <div class="sp-field">
          <label class="sp-label" for="cf-name">Your name</label>
          <input id="cf-name" class="sp-input" type="text" value="${escapeHtml(state.name)}" placeholder="e.g. Tahir Hussain" ${state.errors.name ? 'aria-invalid="true"' : ''}>
          ${
            state.errors.name
              ? `<span class="sp-field-error"><span class="ms-icon" aria-hidden="true">error</span><span>${state.errors.name}</span></span>`
              : ''
          }
        </div>
        <div class="sp-field">
          <label class="sp-label" for="cf-showroom">Showroom name ${showroomOptional ? '(optional)' : ''}</label>
          <input id="cf-showroom" class="sp-input" type="text" value="${escapeHtml(state.showroom)}" placeholder="e.g. Pak Bikes Showroom" ${state.errors.showroom ? 'aria-invalid="true"' : ''}>
          ${
            state.errors.showroom
              ? `<span class="sp-field-error"><span class="ms-icon" aria-hidden="true">error</span><span>${state.errors.showroom}</span></span>`
              : ''
          }
        </div>
      </div>`;
  } else if (stepName === 'phone') {
    questionHtml = `
      <div class="sp-stack ${animClass}">
        <h1 class="type-section" data-slide-heading tabindex="-1">Your WhatsApp number?</h1>
        <div class="sp-field">
          <label class="sp-label" for="cf-phone">WhatsApp number</label>
          <input
            id="cf-phone"
            class="sp-input tabular-nums"
            type="tel"
            inputmode="numeric"
            value="${escapeHtml(state.phone)}"
            placeholder="03XX-XXXXXXX"
            ${state.errors.phone ? 'aria-invalid="true"' : ''}
          >
          <span class="sp-field-hint">Format: 03XX-XXXXXXX — checked while you type.</span>
          ${
            state.errors.phone
              ? `<span class="sp-field-error"><span class="ms-icon" aria-hidden="true">error</span><span>${state.errors.phone}</span></span>`
              : ''
          }
        </div>
      </div>`;
  } else if (stepName === 'detail') {
    const topicObj = getTopicObj();
    if (topicObj && topicObj.needsPcId) {
      questionHtml = `
        <div class="sp-stack ${animClass}">
          <h1 class="type-section" data-slide-heading tabindex="-1">What is your showroom PC ID?</h1>
          ${
            state.pcLocked
              ? `
                <div class="sp-alert">
                  <span class="ms-icon" aria-hidden="true">check_circle</span>
                  <span class="tabular-nums">PC ID filled from your Windows app and locked: <strong>${escapeHtml(state.pcId)}</strong> ✓</span>
                </div>`
              : `
                <div class="sp-alert">
                  <span class="ms-icon" aria-hidden="true">laptop_windows</span>
                  <div class="sp-stack" style="gap: 4px;">
                    <span>Install the app first: it shows your PC ID (Settings -&gt; License).</span>
                    <a href="/download/">Download for Windows</a>
                  </div>
                </div>
                <div class="sp-field">
                  <label class="sp-label" for="cf-pcid">PC ID (optional if you have not installed yet)</label>
                  <input id="cf-pcid" class="sp-input tabular-nums" type="text" value="${escapeHtml(state.pcId)}" placeholder="e.g. 4C4C4544-0042-3510-8050-B4C04F4E4B32" ${state.errors.pcId ? 'aria-invalid="true"' : ''}>
                  ${
                    state.errors.pcId
                      ? `<span class="sp-field-error"><span class="ms-icon" aria-hidden="true">error</span><span>${state.errors.pcId}</span></span>`
                      : ''
                  }
                </div>`
          }
        </div>`;
    } else {
      questionHtml = `
        <div class="sp-stack ${animClass}">
          <h1 class="type-section" data-slide-heading tabindex="-1">How can we help you today?</h1>
          <div class="sp-field">
            <label class="sp-label" for="cf-message">Write one short line</label>
            <input id="cf-message" class="sp-input" type="text" value="${escapeHtml(state.message)}" placeholder="e.g. Installer blocked by SmartScreen or transfer license" ${state.errors.message ? 'aria-invalid="true"' : ''}>
            ${
              state.errors.message
                ? `<span class="sp-field-error"><span class="ms-icon" aria-hidden="true">error</span><span>${state.errors.message}</span></span>`
                : ''
            }
          </div>
        </div>`;
    }
  }

  const isBusy = state.status === 'sending';
  const isLast = currentNum === total;

  return `
    <div class="sp-between">
      <span class="type-meta tabular-nums"><strong>${currentNum} of ${total}</strong>${isDeepLink3Slide ? ' · Opened from Windows app' : ''}</span>
      ${
        state.stepIndex > 0
          ? `<button id="contact-back-btn" type="button" class="sp-btn sp-btn--secondary sp-interactive">← Back</button>`
          : '<span></span>'
      }
    </div>
    <div class="sp-progress-track" role="progressbar" aria-valuenow="${pct}" aria-valuemin="0" aria-valuemax="100">
      <div class="sp-progress-fill" style="width: ${pct}%;"></div>
    </div>

    <form id="contact-slide-form" novalidate class="sp-stack">
      <div class="sp-honeypot" aria-hidden="true">
        <label for="cf-company-website">Leave blank</label>
        <input id="cf-company-website" name="company_website" type="text" tabindex="-1" autocomplete="off" value="${escapeHtml(state.honeypot)}">
      </div>

      ${questionHtml}

      <div class="sp-contact-footer">
        <a class="sp-btn sp-btn--secondary sp-interactive" href="${waHref}" target="_blank" rel="noopener noreferrer">
          <span class="ms-icon" aria-hidden="true">chat</span>
          <span>Continue on WhatsApp</span>
        </a>
        <button id="contact-continue-btn" type="submit" class="sp-btn sp-btn--cta sp-interactive" ${isBusy ? 'data-busy="true" aria-busy="true" disabled' : ''}>
          <span>${isBusy ? 'Sending...' : isLast ? 'Send request' : 'Continue'}</span>
          <span class="ms-icon" aria-hidden="true">${isBusy ? 'refresh' : 'arrow_forward'}</span>
        </button>
      </div>
    </form>`;
}

function escapeHtml(value) {
  return String(value || '')
    .replace(/&/g, '&amp;')
    .replace(/"/g, '&quot;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');
}

function render() {
  if (!mount) return;

  if (state.status !== 'idle' && state.status !== 'sending') {
    mount.innerHTML = renderDoneOrVariant();
    document.getElementById('contact-back-btn')?.addEventListener('click', goBack);
    document.getElementById('contact-retry-btn')?.addEventListener('click', submitFlow);
    document.getElementById('contact-restart-btn')?.addEventListener('click', () => {
      state.status = 'idle';
      state.stepIndex = 0;
      state.errors = {};
      render();
      focusHeading();
    });
    return;
  }

  mount.innerHTML = renderSlideBody();

  mount.querySelectorAll('[data-topic-choice]').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.topic = btn.dataset.topicChoice || '';
      state.errors = {};
      render();
      goNext();
    });
  });

  document.getElementById('contact-back-btn')?.addEventListener('click', goBack);

  const nameInput = document.getElementById('cf-name');
  if (nameInput) nameInput.addEventListener('input', () => { state.name = nameInput.value; });

  const showroomInput = document.getElementById('cf-showroom');
  if (showroomInput) showroomInput.addEventListener('input', () => { state.showroom = showroomInput.value; });

  const phoneInput = document.getElementById('cf-phone');
  if (phoneInput) {
    phoneInput.addEventListener('input', () => {
      const formatted = formatPakistaniPhone(phoneInput.value);
      phoneInput.value = formatted;
      state.phone = formatted;
    });
  }

  const pcInput = document.getElementById('cf-pcid');
  if (pcInput) pcInput.addEventListener('input', () => { state.pcId = pcInput.value; });

  const msgInput = document.getElementById('cf-message');
  if (msgInput) msgInput.addEventListener('input', () => { state.message = msgInput.value; });

  const hpInput = document.getElementById('cf-company-website');
  if (hpInput) hpInput.addEventListener('input', () => { state.honeypot = hpInput.value; });

  const form = document.getElementById('contact-slide-form');
  if (form) {
    form.addEventListener('submit', (e) => {
      e.preventDefault();
      goNext();
    });
  }
}

render();

// Live Lifetime price on its chip ("Buy Lifetime (Rs 15,000)"); without a price the chip stays "Buy Lifetime".
Promise.all([loadPlans().catch(() => null), loadPaymentAccounts().catch(() => [])]).then(([plans, accounts]) => {
  PLANS = plans;
  PAYMENT_ACCOUNTS = accounts || [];
  const price = PLANS?.lifetime?.pricePkr || 0;
  const chip = TOPICS.find((t) => t.id === 'lifetime');
  if (chip && price > 0) chip.label = `Buy Lifetime (${formatPkr(price)})`;
  const step = state.steps[state.stepIndex];
  if (step === 'topic' || state.status === 'done') render();
});

