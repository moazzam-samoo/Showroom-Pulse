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

export function buildWhatsAppUrl(message: string): string {
  return `https://wa.me/${WHATSAPP_E164}?text=${encodeURIComponent(message)}`;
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
