import { createReadStream, existsSync } from 'node:fs';
import { networkInterfaces } from 'node:os';
import { resolve } from 'node:path';
import { body, bytes, fail, json, photoPattern } from './compartido/http.mjs';
import { openStorage, uploads } from './compartido/storage.mjs';
import { accounts, publicRestaurant } from './restaurante/accounts.mjs';
import { editCategory, editDish, moveCategory, updateProfile } from './restaurante/profile.mjs';
import { makeOrder, panel, updateOrder } from './cliente/orders.mjs';

import { openShift, closeShift, panelPos } from './restaurante/pos/caja.mjs';
import { billingProfile, recordSale } from './restaurante/pos/comprobantes.mjs';
import { bridgeReady, fiscalDocument } from './restaurante/pos/electronica.mjs';

function card({ slug, name, location, description, image }) {
  return { slug, name, location, description, image };
}

const shiftPath = /^\/api\/restaurante\/pos\/caja\/([a-f0-9]{16})$/;
const fiscalPath = /^\/api\/restaurante\/pos\/ventas\/([a-f0-9]{20})\/electronico$/;
const menuPath = /^\/api\/cliente\/([a-z0-9-]+)(\/pedidos)?$/;
const editPath = /^\/api\/restaurante\/(categorias|productos)(?:\/([a-f0-9]+)(\/mover)?)?$/;
const orderPath = /^\/api\/restaurante\/pedidos\/([A-F0-9]{10})$/;
const publicAddress = process.env.TAFU_PUBLIC_URL ? new URL(process.env.TAFU_PUBLIC_URL).origin : '';
const configuredLan = process.env.TAFU_LAN === '1';

function sharedAddresses(req) {
  const host = new URL('http://' + req.headers.host);
  if (publicAddress) return [publicAddress];
  if (!['localhost', '127.0.0.1', '[::1]'].includes(host.hostname)) return [(req.socket.encrypted ? 'https://' : 'http://') + host.host];
  if (!configuredLan) return [];
  return [...new Set(Object.values(networkInterfaces()).flat().filter(device => device.family === 'IPv4' && !device.internal && !device.address.startsWith('169.254.'))
    .map(device => `http://${device.address}${host.port ? ':' + host.port : ''}`))];
}

export function createApi() {
  const store = openStorage();
  const users = accounts(store);

  function persist(profile) {
    const state = store.read();
    store.save({ ...state, restaurants: state.restaurants.map(r => r.id === profile.id ? profile : r) });
    return publicRestaurant(profile);
  }

  return async (req, res, next) => {
    const url = new URL(req.url, 'http://localhost');
    const path = url.pathname;
    const method = req.method;
    if (!path.startsWith('/api/') && !path.startsWith('/uploads/')) return next();
    try {
      if (req.headers.origin && !['GET', 'HEAD'].includes(method)) {
        const origin = new URL(req.headers.origin);
        if (origin.host !== req.headers.host && origin.origin !== publicAddress) fail(403, 'Origen no permitido.');
      }
      if (path.startsWith('/uploads/')) {
        const key = photoPattern.exec(path);
        if (!key || !['GET', 'HEAD'].includes(method)) fail(404, 'Foto no encontrada.');
        const profile = store.read().restaurants.find(r => r.id === key[1]);
        const isPublic = profile?.published && (profile.image === path || profile.dishes.some(dish => dish.available && dish.image === path));
        if (!isPublic) {
          const owner = users.required(req);
          if (owner.id !== key[1]) fail(404, 'Foto no encontrada.');
        }
        const file = resolve(uploads, key[1], key[2] + '.webp');
        if (!existsSync(file)) fail(404, 'Foto no encontrada.');
        res.writeHead(200, {
          'Content-Type': 'image/webp', 'Cache-Control': isPublic ? 'public, max-age=3600' : 'private, no-store', 'X-Content-Type-Options': 'nosniff'
        });
        if (method === 'HEAD') return res.end();
        return createReadStream(file).on('error', () => res.destroy()).pipe(res);
      }
      if (path === '/api/health' && method === 'GET') return json(res, 200, { app: 'tafu', version: 3 });
      if (path === '/api/cartas' && method === 'GET') {
        const cards = store.read().restaurants.filter(restaurant => restaurant.published).map(card);
        return json(res, 200, cards.sort((left, right) => left.name.localeCompare(right.name, 'es')));
      }
      const menu = menuPath.exec(path);
      if (menu) {
        const input = menu[2] && method === 'POST' ? await body(req) : null;
        const restaurant = store.read().restaurants.find(r => r.slug === menu[1] && r.published);
        if (!restaurant) fail(404, 'Esta carta todavía no está publicada o el enlace cambió.');
        if (!menu[2] && method === 'GET') {
          return json(res, 200, {
            ...card(restaurant), delivery: restaurant.delivery, categories: restaurant.categories,
            dishes: restaurant.dishes.filter(dish => dish.available)
          });
        }
        if (input) {
          const { order, created } = makeOrder(store, restaurant, input);
          return json(res, created ? 201 : 200, { id: order.id, table: order.table, whatsappUrl: order.whatsappUrl });
        }
        fail(405, 'Operación no disponible.');
      }

      if (!path.startsWith('/api/restaurante/')) fail(404, 'Ruta no encontrada.');
      if (path === '/api/restaurante/registro' && method === 'POST') return json(res, 201, await users.register(req, res, await body(req)));
      if (path === '/api/restaurante/sesion' && method === 'POST') return json(res, 200, await users.login(req, res, await body(req)));
      if (path === '/api/restaurante/sesion' && method === 'DELETE') {
        users.logout(req, res);
        return json(res, 200, { ok: true });
      }
      if (path === '/api/restaurante/fotos' && method === 'POST') {
        const owner = users.required(req);
        const input = await bytes(req, 12 * 1024 * 1024);
        const { savePhoto } = await import('./restaurante/images.mjs');
        const image = await savePhoto(owner, input, url.searchParams.get('tipo') === 'producto');
        return json(res, 201, { image });
      }
      const input = ['POST', 'PATCH', 'PUT'].includes(method) ? await body(req) : null;
      const restaurant = users.required(req);
      if (path === '/api/restaurante/panel' && method === 'GET') {
        return json(res, 200, { restaurant: publicRestaurant(restaurant), links: sharedAddresses(req), ...panel(store, restaurant) });
      }
      if (path === '/api/restaurante/pos' && method === 'GET') return json(res, 200, { ...panelPos(store, restaurant), bridgeReady });
      if (path === '/api/restaurante/pos/configuracion' && method === 'PUT') return json(res, 200, persist(billingProfile(restaurant, input)));
      if (path === '/api/restaurante/pos/caja' && method === 'POST') return json(res, 201, openShift(store, restaurant, input));
      const shift = shiftPath.exec(path);
      if (shift && method === 'PATCH') return json(res, 200, closeShift(store, restaurant, shift[1], input));
      if (path === '/api/restaurante/pos/ventas' && method === 'POST') return json(res, 201, recordSale(store, restaurant, input));
      const fiscal = fiscalPath.exec(path);
      if (fiscal && method === 'POST') return json(res, 200, await fiscalDocument(store, restaurant, fiscal[1], input));
      if (path === '/api/restaurante/perfil' && method === 'PUT') return json(res, 200, persist(updateProfile(restaurant, input)));
      const order = orderPath.exec(path);
      if (order && method === 'PATCH') return json(res, 200, updateOrder(store, restaurant, order[1], input));
      const edit = editPath.exec(path);
      if (edit) {
        if (edit[3] && method === 'PATCH' && edit[1] === 'categorias') return json(res, 200, persist(moveCategory(restaurant, edit[2], input.direction)));
        if (!edit[3] && ((!edit[2] && method === 'POST') || (edit[2] && method === 'PUT'))) {
          const save = edit[1] === 'categorias' ? editCategory : editDish;
          return json(res, 200, persist(save(restaurant, edit[2], input)));
        }
      }
      fail(404, 'Ruta no encontrada.');
    } catch (error) {
      if (!error.status) console.error(error);
      json(res, error.status || 500, error.status ? error.message : 'Ocurrió un error. Intenta de nuevo.');
    }
  };
}
