/* Showroom Pulse — Shared Interactive UI Behaviors (Zero external dependencies) */

// Defaults; the website replaces them with billing/config.whatsapp when it loads (setWhatsAppNumber).
export let WHATSAPP_DISPLAY = '0323-2224008';
export let WHATSAPP_E164 = '923232224008';

/** Sets the WhatsApp number used by buildWhatsAppUrl, from a Pakistani mobile in any format. */
export function setWhatsAppNumber(raw) {
  const digits = String(raw || '').replace(/\D/g, '');
  const local = digits.startsWith('92') ? `0${digits.slice(2)}` : digits;
  if (!/^03[0-9]{9}$/.test(local)) return false;
  WHATSAPP_DISPLAY = `${local.slice(0, 4)}-${local.slice(4)}`;
  WHATSAPP_E164 = `92${local.slice(1)}`;
  return true;
}

export function buildWhatsAppUrl(message) {
  return `https://wa.me/${WHATSAPP_E164}?text=${encodeURIComponent(message)}`;
}

export function formatPakistaniPhone(raw) {
  const digits = String(raw || '').replace(/\D/g, '').slice(0, 11);
  if (digits.length <= 4) return digits;
  return `${digits.slice(0, 4)}-${digits.slice(4)}`;
}

export function isValidPakistaniMobile(value) {
  return /^03\d{2}-\d{7}$/.test(String(value || '').trim());
}

let toastTimer = null;

export function showToast(message) {
  let region = document.getElementById('sp-toast-region');
  if (!region) {
    region = document.createElement('div');
    region.id = 'sp-toast-region';
    region.className = 'sp-toast-region';
    region.setAttribute('aria-live', 'polite');
    region.setAttribute('aria-atomic', 'true');
    document.body.appendChild(region);
  }

  let toast = document.getElementById('sp-toast-item');
  if (!toast) {
    toast = document.createElement('div');
    toast.id = 'sp-toast-item';
    toast.className = 'sp-toast';
    toast.innerHTML = `<span class="ms-icon" aria-hidden="true">check_circle</span><span id="sp-toast-text"></span>`;
    region.appendChild(toast);
  }

  const label = toast.querySelector('#sp-toast-text');
  if (label) label.textContent = message;
  toast.setAttribute('data-visible', 'true');

  if (toastTimer) clearTimeout(toastTimer);
  toastTimer = setTimeout(() => {
    toast.setAttribute('data-visible', 'false');
  }, 2600);
}

export function initRevealObserver() {
  const nodes = Array.from(document.querySelectorAll('.sp-reveal'));
  if (!nodes.length) return;

  if (typeof IntersectionObserver === 'undefined') {
    nodes.forEach((n) => n.classList.add('is-visible'));
    return;
  }

  const observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-visible');
          observer.unobserve(entry.target);
        }
      }
    },
    { threshold: 0.08, rootMargin: '0px 0px -24px 0px' }
  );

  nodes.forEach((n) => observer.observe(n));
}

function getFocusable(root) {
  return Array.from(
    root.querySelectorAll(
      'a[href], button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])'
    )
  ).filter((el) => el.offsetParent !== null || el === document.activeElement);
}

export function bindModalController(overlayEl) {
  if (!overlayEl || overlayEl.dataset.bound === 'true') return null;
  overlayEl.dataset.bound = 'true';

  let lastTrigger = null;

  function open(trigger) {
    lastTrigger = trigger || document.activeElement;
    overlayEl.setAttribute('data-open', 'true');
    overlayEl.setAttribute('aria-hidden', 'false');
    document.body.style.overflow = 'hidden';

    const focusable = getFocusable(overlayEl);
    if (focusable.length) {
      requestAnimationFrame(() => focusable[0].focus());
    }
  }

  function close() {
    overlayEl.setAttribute('data-open', 'false');
    overlayEl.setAttribute('aria-hidden', 'true');
    document.body.style.overflow = '';
    if (lastTrigger && typeof lastTrigger.focus === 'function') {
      lastTrigger.focus();
    }
  }

  overlayEl.addEventListener('click', (e) => {
    if (e.target === overlayEl) close();
  });

  overlayEl.querySelectorAll('[data-close-modal]').forEach((btn) => {
    btn.addEventListener('click', close);
  });

  overlayEl.addEventListener('keydown', (e) => {
    if (overlayEl.getAttribute('data-open') !== 'true') return;
    if (e.key === 'Escape') {
      e.preventDefault();
      close();
      return;
    }
    if (e.key === 'Tab') {
      const focusable = getFocusable(overlayEl);
      if (!focusable.length) return;
      const first = focusable[0];
      const last = focusable[focusable.length - 1];
      if (e.shiftKey && document.activeElement === first) {
        e.preventDefault();
        last.focus();
      } else if (!e.shiftKey && document.activeElement === last) {
        e.preventDefault();
        first.focus();
      }
    }
  });

  return { open, close };
}

export function initDialogsAndSheets() {
  const controllers = new Map();
  document.querySelectorAll('[data-modal-id]').forEach((el) => {
    const id = el.getAttribute('data-modal-id');
    const ctrl = bindModalController(el);
    if (id && ctrl) controllers.set(id, ctrl);
  });

  document.querySelectorAll('[data-open-modal]').forEach((trigger) => {
    if (trigger.dataset.bound === 'true') return;
    trigger.dataset.bound = 'true';
    trigger.addEventListener('click', () => {
      const targetId = trigger.getAttribute('data-open-modal');
      const ctrl = controllers.get(targetId);
      if (ctrl) ctrl.open(trigger);
    });
  });

  return controllers;
}

export function initAccordions() {
  document.querySelectorAll('.sp-accordion-item').forEach((item) => {
    const trigger = item.querySelector('.sp-accordion-trigger');
    if (!trigger || trigger.dataset.bound === 'true') return;
    trigger.dataset.bound = 'true';

    trigger.addEventListener('click', () => {
      const isOpen = item.getAttribute('data-open') === 'true';
      const next = !isOpen;
      item.setAttribute('data-open', String(next));
      trigger.setAttribute('aria-expanded', String(next));
    });
  });
}

export function initSegmentedControls(onChange) {
  document.querySelectorAll('[data-segmented]').forEach((group) => {
    const buttons = Array.from(group.querySelectorAll('.sp-segmented-btn'));
    buttons.forEach((btn) => {
      if (btn.dataset.bound === 'true') return;
      btn.dataset.bound = 'true';
      btn.addEventListener('click', () => {
        buttons.forEach((b) => {
          b.setAttribute('aria-pressed', 'false');
          b.setAttribute('aria-selected', 'false');
        });
        btn.setAttribute('aria-pressed', 'true');
        btn.setAttribute('aria-selected', 'true');
        const value = btn.dataset.value || '';
        const targetGroup = group.dataset.target;
        if (targetGroup) {
          document.querySelectorAll(`[data-tab-group="${targetGroup}"]`).forEach((panel) => {
            const matches = panel.dataset.tabPanel === value;
            panel.hidden = !matches;
            if (matches) {
              panel.classList.remove('sp-fade-in');
              void panel.offsetWidth;
              panel.classList.add('sp-fade-in');
            }
          });
        }
        if (typeof onChange === 'function') onChange(value, group);
      });
    });
  });
}

export function initCopyButtons() {
  document.querySelectorAll('[data-copy-text]').forEach((btn) => {
    if (btn.dataset.bound === 'true') return;
    btn.dataset.bound = 'true';

    const labelEl = btn.querySelector('[data-copy-label]') || btn;
    const defaultLabel = labelEl.textContent;

    btn.addEventListener('click', async () => {
      const text = btn.getAttribute('data-copy-text') || '';
      try {
        if (navigator.clipboard && navigator.clipboard.writeText) {
          await navigator.clipboard.writeText(text);
        } else {
          const ta = document.createElement('textarea');
          ta.value = text;
          ta.style.position = 'fixed';
          ta.style.opacity = '0';
          document.body.appendChild(ta);
          ta.select();
          document.execCommand('copy');
          document.body.removeChild(ta);
        }
      } catch {
        // Fallback succeeded or clipboard blocked in restricted context; still confirm action in UI mock
      }

      labelEl.textContent = 'Copied';
      showToast(btn.getAttribute('data-copy-toast') || 'Copied to clipboard');
      setTimeout(() => {
        labelEl.textContent = defaultLabel;
      }, 2000);
    });
  });
}

export function initPhoneInputs() {
  document.querySelectorAll('input[data-phone-input]').forEach((input) => {
    if (input.dataset.bound === 'true') return;
    input.dataset.bound = 'true';

    const errorId = input.getAttribute('data-error-id');
    const errorEl = errorId ? document.getElementById(errorId) : null;

    const validate = (showRequiredError = false) => {
      const formatted = formatPakistaniPhone(input.value);
      if (input.value !== formatted) input.value = formatted;

      const val = formatted.trim();
      if (!val && !showRequiredError) {
        input.removeAttribute('aria-invalid');
        if (errorEl) errorEl.hidden = true;
        return true;
      }

      const valid = isValidPakistaniMobile(val);
      if (!valid) {
        input.setAttribute('aria-invalid', 'true');
        if (errorEl) {
          errorEl.hidden = false;
          const msg = errorEl.querySelector('[data-error-text]');
          if (msg) {
            msg.textContent = val
              ? 'Enter an 11-digit WhatsApp number starting with 03 (e.g. 0323-2224008).'
              : 'Enter your WhatsApp number.';
          }
        }
      } else {
        input.removeAttribute('aria-invalid');
        if (errorEl) errorEl.hidden = true;
      }
      return valid;
    };

    input.addEventListener('input', () => validate(false));
    input.addEventListener('blur', () => validate(Boolean(input.value.trim())));
  });
}

export function initSharedUI() {
  initRevealObserver();
  initDialogsAndSheets();
  initAccordions();
  initSegmentedControls();
  initCopyButtons();
  initPhoneInputs();
}
