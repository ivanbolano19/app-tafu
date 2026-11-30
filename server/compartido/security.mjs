import { isIP } from 'node:net';
import { fail } from './http.mjs';

export const production = process.env.NODE_ENV === 'production';
const configuredUrl = process.env.TAFU_PUBLIC_URL;
export const publicAddress = configuredUrl ? new URL(configuredUrl).origin : '';
if (production && (!publicAddress.startsWith('https://') || new URL(configuredUrl).href !== publicAddress + '/')) {
  throw new Error('Producción requiere TAFU_PUBLIC_URL con un origen HTTPS sin ruta.');
}

export function checkOrigin(req) {
  if (['GET', 'HEAD'].includes(req.method)) return;
  const raw = req.headers.origin;
  if (production && (raw !== publicAddress || req.headers['x-tafu-request'] !== '1')) fail(403, 'Origen no permitido.');
  if (!production && raw) {
    try {
      const origin = new URL(raw);
      if (origin.host !== req.headers.host && origin.origin !== publicAddress) fail(403, 'Origen no permitido.');
    } catch { fail(403, 'Origen no permitido.'); }
  }
}

const trustedHops = Number(process.env.TAFU_TRUSTED_PROXY_HOPS || '0');
if (!Number.isInteger(trustedHops) || trustedHops < 0 || trustedHops > 4) throw new Error('TAFU_TRUSTED_PROXY_HOPS debe ser de 0 a 4.');

export function clientAddress(req) {
  if (trustedHops) {
    const chain = String(req.headers['x-forwarded-for'] || '').split(',').map(entry => entry.trim());
    const candidate = chain.at(-trustedHops);
    if (candidate && isIP(candidate)) return candidate;
  }
  return req.socket.remoteAddress || 'unknown';
}

export function limiter() {
  const buckets = new Map();
  let nextSweep = 0;
  return (key, maximum, seconds) => {
    const now = Date.now();
    if (now >= nextSweep) {
      for (const [address, entry] of buckets) if (entry.expires <= now) buckets.delete(address);
      nextSweep = now + 30_000;
    }
    if (buckets.get(key)?.expires <= now) buckets.delete(key);
    const entry = buckets.get(key) || { count: 0, expires: now + seconds * 1000 };
    if (entry.count >= maximum || (buckets.size >= 10000 && !buckets.has(key))) {
      fail(429, 'Espera un momento antes de volver a intentarlo.');
    }
    buckets.set(key, { ...entry, count: entry.count + 1 });
  };
}

export function responseHeaders(res, { csp = false } = {}) {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
  res.setHeader('Permissions-Policy', 'camera=(), microphone=(), geolocation=()');
  if (csp) res.setHeader('Content-Security-Policy', [
    "default-src 'self'",
    "script-src 'self' 'wasm-unsafe-eval' https://www.gstatic.com",
    "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
    "font-src 'self' data: https://fonts.gstatic.com",
    "img-src 'self' data: blob:",
    "connect-src 'self' https://www.gstatic.com https://fonts.gstatic.com",
    "worker-src 'self' blob:",
    "object-src 'none'",
    "base-uri 'self'",
    "frame-ancestors 'none'",
    "form-action 'self'"
  ].join('; '));
}
