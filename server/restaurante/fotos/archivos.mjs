import { createReadStream, existsSync } from 'node:fs';
import { resolve } from 'node:path';
import { bytes, fail, json } from '../../compartido/http.mjs';
import { uploads } from '../../compartido/storage.mjs';

const photoPattern = /^\/uploads\/([a-f0-9]{24})\/([a-f0-9]{24})\.webp$/;
const fileFor = key => resolve(uploads, key[1], key[2] + '.webp');

export function photo(value, restaurant) {
  if (!value) return '';
  const key = photoPattern.exec(value);
  if (!key || key[1] !== restaurant.id || !existsSync(fileFor(key))) {
    fail(400, 'Sube una foto desde este restaurante.');
  }
  return value;
}

export function readPhoto(store, users, req, res, path) {
  const key = photoPattern.exec(path);
  if (!key || !['GET', 'HEAD'].includes(req.method)) fail(404, 'Foto no encontrada.');
  const profile = store.read().restaurants.find(restaurant => restaurant.id === key[1]);
  const isPublic = profile?.published && (profile.image === path || profile.dishes.some(dish => dish.available && dish.image === path));
  if (!isPublic && users.required(req).id !== key[1]) fail(404, 'Foto no encontrada.');
  const file = fileFor(key);
  if (!existsSync(file)) fail(404, 'Foto no encontrada.');
  res.writeHead(200, {
    'Content-Type': 'image/webp',
    'Cache-Control': isPublic ? 'public, max-age=3600' : 'private, no-store',
    'X-Content-Type-Options': 'nosniff'
  });
  if (req.method === 'HEAD') return res.end();
  return createReadStream(file).on('error', () => res.destroy()).pipe(res);
}

export async function uploadPhoto(owner, req, res, url) {
  const input = await bytes(req, 12 * 1024 * 1024);
  const { savePhoto } = await import('./procesar.mjs');
  const image = await savePhoto(owner, input, url.searchParams.get('tipo') === 'producto');
  return json(res, 201, { image });
}
