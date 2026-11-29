export const money = value => 'COP ' + new Intl.NumberFormat('es-CO').format(value);
export const clean = value => value.normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase().trim();
export const slug = value => clean(value).replace(/[^a-z0-9]+/g, '-').slice(0, 65).replace(/^-+|-+$/g, '');

export async function api(path, { method = 'GET', data, file, signal } = {}) {
  const options = { method, signal, headers: {} };
  if (!['GET', 'HEAD'].includes(method)) options.headers['X-Tafu-Request'] = '1';
  if (file) options.body = file;
  else if (data) {
    options.headers['Content-Type'] = 'application/json';
    options.body = JSON.stringify(data);
  }
  const response = await fetch('/api' + path, options);
  const result = await response.json();
  if (!response.ok) throw Object.assign(new Error(typeof result === 'string' ? result : 'Ocurrió un error.'), { status: response.status });
  return result;
}

export function requestId() {
  const hex = [...crypto.getRandomValues(new Uint8Array(16))].map(byte => byte.toString(16).padStart(2, '0')).join('');
  return [hex.slice(0, 8), hex.slice(8, 12), hex.slice(12, 16), hex.slice(16, 20), hex.slice(20)].join('-');
}
