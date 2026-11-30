import { body, fail, json } from '../compartido/http.mjs';
import { makeOrder } from './orders.mjs';

const menuPath = /^\/api\/cliente\/([a-z0-9-]+)(\/pedidos)?$/;

function card({ slug, name, location, city, description, image }) {
  return { slug, name, location, city, description, image };
}

export async function clientRoutes(store, req, res, path) {
  if (path === '/api/cartas' && req.method === 'GET') {
    const cards = (await store.directory()).map(card);
    return json(res, 200, cards.sort((left, right) => left.name.localeCompare(right.name, 'es')));
  }
  const menu = menuPath.exec(path);
  if (!menu) fail(404, 'Ruta no encontrada.');
  const input = menu[2] && req.method === 'POST' ? await body(req) : null;
  const id = await store.resolveSlug(menu[1]);
  const scope = id && await store.scope(id, input ? ['dishes', 'orders'] : ['categories', 'dishes']);
  const restaurant = scope?.read().restaurants.find(entry => entry.id === id && entry.published);
  if (!restaurant) fail(404, 'Esta carta todavía no está publicada o el enlace cambió.');
  if (!menu[2] && req.method === 'GET') {
    return json(res, 200, {
      ...card(restaurant), hours: restaurant.hours, delivery: restaurant.delivery, categories: restaurant.categories,
      dishes: restaurant.dishes.filter(dish => dish.available)
    });
  }
  if (input) {
    const { order, created } = await makeOrder(scope, restaurant, input);
    return json(res, created ? 201 : 200, { id: order.id, table: order.table, whatsappUrl: order.whatsappUrl });
  }
  fail(405, 'Operación no disponible.');
}
