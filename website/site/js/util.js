// Small helpers shared by the public pages.

/** Formats integer PKR with Pakistani lakh grouping (e.g. Rs 1,50,000). */
export function formatPkr(amount) {
  const n = Math.round(Number(amount) || 0);
  const str = String(Math.abs(n));
  if (str.length <= 3) return `${n < 0 ? '-' : ''}Rs ${str}`;
  const lastThree = str.slice(-3);
  const rest = str.slice(0, -3).replace(/\B(?=(\d{2})+(?!\d))/g, ',');
  return `${n < 0 ? '-' : ''}Rs ${rest},${lastThree}`;
}

export function getQueryFlag(name) {
  const params = new URLSearchParams(window.location.search);
  return params.get(name);
}

/** The PC ID the Windows app shows: a UUID (motherboard id), same check as firestore.rules. */
export function isValidPcId(raw) {
  return /^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$/.test(String(raw || '').trim());
}

/** Escapes text placed into innerHTML. */
export function escapeHtml(value) {
  return String(value ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

/** 03XX-XXXXXXX (any format) → 923XXXXXXXXX, or '' when it is not a Pakistani mobile. */
export function toE164Pk(raw) {
  const digits = String(raw || '').replace(/\D/g, '');
  const local = digits.startsWith('92') ? `0${digits.slice(2)}` : digits;
  return /^03[0-9]{9}$/.test(local) ? `92${local.slice(1)}` : '';
}

// Authored by: Moazzam Samoo
