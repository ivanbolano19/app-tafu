export function fail(status, message) {
  throw Object.assign(new Error(message), { status });
}

export function json(res, status, data) {
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
  res.end(JSON.stringify(data));
}

export async function bytes(req, limit) {
  const chunks = [];
  let size = 0;
  for await (const chunk of req.iterator({ destroyOnReturn: false })) {
    size += chunk.length;
    if (size > limit) {
      req.resume();
      fail(413, 'El archivo o la solicitud supera el tamaño permitido.');
    }
    chunks.push(chunk);
  }
  return Buffer.concat(chunks);
}

export async function body(req) {
  if (!/^application\/json\b/i.test(req.headers['content-type'] || '')) fail(415, 'Se esperaba una solicitud JSON.');
  const content = await bytes(req, 64 * 1024);
  try {
    const data = JSON.parse(content);
    if (!data || typeof data !== 'object' || Array.isArray(data)) throw new Error();
    return data;
  } catch {
    fail(400, 'No se pudo leer la solicitud.');
  }
}

export function field(value, size) {
  return typeof value === 'string' ? value.trim().slice(0, size) : '';
}

export function slug(value) {
  return field(value, 120).normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase()
    .replace(/[^a-z0-9]+/g, '-').slice(0, 65).replace(/^-+|-+$/g, '');
}

export const tablePattern = /^[\p{L}\p{N}][\p{L}\p{N} -]{0,11}$/u;
export const phonePattern = /^[1-9]\d{7,14}$/;
export const digits = value => field(value, 30).replace(/[\s()+-]/g, '');
export const photoPattern = /^\/uploads\/([a-f0-9]{24})\/([a-f0-9]{24})\.webp$/;
