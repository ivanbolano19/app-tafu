import { bytes, fail, json } from '../../compartido/http.mjs';

const photoPattern = /^\/uploads\/([a-f0-9]{24})\/([a-f0-9]{24})\.webp$/;
const filename = key => key[2] + '.webp';

export function photo(value, restaurant) {
  if (!value) return '';
  const key = typeof value === 'string' && photoPattern.exec(value);
  if (!key || key[1] !== restaurant.id) fail(400, 'Sube una foto desde este restaurante.');
  return value;
}

export async function checkPhoto(media, restaurant, value) {
  if (!value) return;
  const key = photoPattern.exec(photo(value, restaurant));
  if (!await media.exists(restaurant.id, filename(key))) fail(400, 'Sube una foto desde este restaurante.');
}

export async function readPhoto(store, users, req, res, path) {
  const key = photoPattern.exec(path);
  if (!key || !['GET', 'HEAD'].includes(req.method)) fail(404, 'Foto no encontrada.');
  const data = await store.scope(key[1], ['dishes']);
  const profile = data?.read().restaurants.find(restaurant => restaurant.id === key[1]);
  const isPublic = profile?.published && (profile.image === path || profile.dishes.some(dish => dish.available && dish.image === path));
  if (!isPublic && await users.required(req) !== key[1]) fail(404, 'Foto no encontrada.');
  if (!await store.media.exists(key[1], filename(key))) fail(404, 'Foto no encontrada.');
  res.writeHead(200, {
    'Content-Type': 'image/webp',
    'Cache-Control': isPublic ? 'public, max-age=300' : 'private, no-store',
    'X-Content-Type-Options': 'nosniff'
  });
  if (req.method === 'HEAD') return res.end();
  return store.media.stream(key[1], filename(key)).on('error', () => res.destroy()).pipe(res);
}

export async function uploadPhoto(media, owner, req, res, url) {
  const input = await bytes(req, 12 * 1024 * 1024);
  const { savePhoto } = await import('./procesar.mjs');
  const image = await savePhoto(media, owner, input, url.searchParams.get('tipo') === 'producto' && url.searchParams.get('recorte') !== '0');
  return json(res, 201, { image });
}
