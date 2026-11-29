import { body, json } from '../compartido/http.mjs';
import { panel, updateOrder } from './crm/pedidos.mjs';
import { publicRestaurant } from './acceso/accounts.mjs';
import { catalogRoutes } from './catalogo/rutas.mjs';
import { uploadPhoto } from './fotos/archivos.mjs';
import { sharedAddresses } from './perfil/enlaces.mjs';
import { updateProfile } from './perfil/profile.mjs';
import { posRoutes } from './pos/rutas.mjs';

const orderPath = /^\/api\/restaurante\/pedidos\/([A-F0-9]{10})$/;

export async function restaurantRoutes(store, users, req, res, url) {
  const { pathname: path } = url;
  const { method } = req;

  function persist(profile) {
    const state = store.read();
    store.save({ ...state, restaurants: state.restaurants.map(restaurant => restaurant.id === profile.id ? profile : restaurant) });
    return publicRestaurant(profile);
  }

  if (path === '/api/restaurante/registro' && method === 'POST') return json(res, 201, await users.register(req, res, await body(req)));
  if (path === '/api/restaurante/sesion' && method === 'POST') return json(res, 200, await users.login(req, res, await body(req)));
  if (path === '/api/restaurante/sesion' && method === 'DELETE') {
    users.logout(req, res);
    return json(res, 200, { ok: true });
  }
  if (path === '/api/restaurante/fotos' && method === 'POST') return uploadPhoto(users.required(req), req, res, url);
  const input = ['POST', 'PATCH', 'PUT'].includes(method) ? await body(req) : null;
  const restaurant = users.required(req);
  if (path === '/api/restaurante/panel' && method === 'GET') {
    return json(res, 200, { restaurant: publicRestaurant(restaurant), links: sharedAddresses(req), ...panel(store, restaurant) });
  }
  if (path === '/api/restaurante/pos' || path.startsWith('/api/restaurante/pos/')) {
    return posRoutes(store, persist, restaurant, input, method, path, res);
  }
  if (path === '/api/restaurante/perfil' && method === 'PUT') return json(res, 200, persist(updateProfile(restaurant, input)));
  const order = orderPath.exec(path);
  if (order && method === 'PATCH') return json(res, 200, updateOrder(store, restaurant, order[1], input));
  return catalogRoutes(persist, restaurant, input, method, path, res);
}
