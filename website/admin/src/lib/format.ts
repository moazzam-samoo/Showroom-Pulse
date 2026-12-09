export const WHATSAPP_DISPLAY = '0323-2224008';
export const WHATSAPP_E164 = '923232224008';

export function formatPkr(amount: number): string {
  const n = Math.round(Number(amount) || 0);
  const str = String(Math.abs(n));
  if (str.length <= 3) return `${n < 0 ? '-' : ''}Rs ${str}`;
  const lastThree = str.slice(-3);
  const rest = str.slice(0, -3).replace(/\B(?=(\d{2})+(?!\d))/g, ',');
  return `${n < 0 ? '-' : ''}Rs ${rest},${lastThree}`;
}

/** wa.me link; with [to] (a Pakistani number like 0323-1234567) it opens that customer's chat. */
export function buildWhatsAppUrl(message: string, to?: string): string {
  return `https://wa.me/${to ? toE164(to) : WHATSAPP_E164}?text=${encodeURIComponent(message)}`;
}

export function toE164(phone: string): string {
  const digits = phone.replace(/\D/g, '');
  if (digits.startsWith('92')) return digits;
  if (digits.startsWith('0')) return `92${digits.slice(1)}`;
  return digits;
}

export function getStateFlag(): string {
  if (typeof window === 'undefined') return '';
  return (new URLSearchParams(window.location.search).get('state') || '').trim().toLowerCase();
}

export function getQueryParam(name: string): string {
  if (typeof window === 'undefined') return '';
  return (new URLSearchParams(window.location.search).get(name) || '').trim();
}

export function isValidSemver(v: string): boolean {
  return /^\d+\.\d+\.\d+$/.test(v.trim());
}
