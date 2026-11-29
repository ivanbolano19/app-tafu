import { body, fail, json } from '../compartido/http.mjs';
import { panel, updateOrder } from './crm/pedidos.mjs';
import { publicRestaurant } from './acceso/accounts.mjs';
import { catalogRoutes } from './catalogo/rutas.mjs';
import { checkPhoto, uploadPhoto } from './fotos/archivos.mjs';
import { sharedAddresses } from './perfil/enlaces.mjs';
import { updateProfile } from './perfil/profile.mjs';
import { posRoutes } from './pos/rutas.mjs';

const orderPath = /^\/api\/restaurante\/pedidos\/([A-F0-9]{10})$/;

export async function restaurantRoutes(store, users, req, res, url) {
  const { pathname: path } = url;
  const { method } = req;
  if (path === '/api/restaurante/registro' && method === 'POST') return json(res, 201, await users.register(req, res, await body(req)));
  if (path === '/api/restaurante/sesion' && method === 'POST') return json(res, 200, await users.login(req, res, await body(req)));
  if (path === '/api/restaurante/sesion' && method === 'DELETE') {
    await users.logout(req, res);
    return json(res, 200, { ok: true });
  }
  const restaurantId = await users.required(req);
  if (path === '/api/restaurante/fotos' && method === 'POST') return uploadPhoto(store.media, restaurantId, req, res, url);
  const input = ['POST', 'PATCH', 'PUT'].includes(method) ? await body(req) : null;
  const order = orderPath.exec(path);
  const pos = path === '/api/restaurante/pos' || path.startsWith('/api/restaurante/pos/');
  const sections = ['categories', 'dishes'];
  if (path === '/api/restaurante/panel' || order || pos) sections.push('orders');
  if (pos) sections.push('shifts', 'receipts');

  if (input?.image) await checkPhoto(store.media, { id: restaurantId }, input.image);
  const scope = await store.scope(restaurantId, sections);
  const restaurant = scope?.read().restaurants.find(entry => entry.id === restaurantId);
  if (!restaurant) fail(401, 'La cuenta no está disponible.');

  async function persist(profile) {
    const state = scope.read();
    await scope.save({ ...state, restaurants: state.restaurants.map(entry => entry.id === profile.id ? profile : entry) });
    return publicRestaurant(profile);
  }

  if (path === '/api/restaurante/panel' && method === 'GET') {
    return json(res, 200, { restaurant: publicRestaurant(restaurant), links: sharedAddresses(req), ...panel(scope, restaurant) });
  }
  if (pos) return posRoutes(scope, persist, restaurant, input, method, path, res);
  if (path === '/api/restaurante/perfil' && method === 'PUT') return json(res, 200, await persist(updateProfile(restaurant, input)));
  if (order && method === 'PATCH') return json(res, 200, await updateOrder(scope, restaurant, order[1], input));
  return catalogRoutes(persist, restaurant, input, method, path, res);
}
