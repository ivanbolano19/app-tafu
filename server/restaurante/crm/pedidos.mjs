import { fail } from '../../compartido/http.mjs';

const transitions = {
  pendiente: ['recibido', 'cancelado'],
  recibido: ['preparando', 'cancelado'],
  preparando: ['listo', 'cancelado'],
  listo: ['entregado', 'cancelado']
};

export async function updateOrder(store, restaurant, id, input) {
  const state = store.read();
  const order = state.orders.find(o => o.restaurantId === restaurant.id && o.id === id);
  if (!order) fail(404, 'Pedido no encontrado.');
  if (input.status === 'cancelado' && order.receiptNumber) fail(409, 'El pedido ya tiene un cobro en caja.');
  if (!transitions[order.status]?.includes(input.status)) fail(409, 'El pedido cambió de estado. Actualiza el panel.');
  const next = { ...order, status: input.status };
  await store.save({ ...state, orders: state.orders.map(o => o.id === id ? next : o) });
  return next;
}

export function panel(store, restaurant) {
  const orders = store.read().orders.filter(o => o.restaurantId === restaurant.id);
  const contacts = new Map();
  for (const order of orders) {
    if (!order.phone || ['pendiente', 'cancelado'].includes(order.status)) continue;
    const contact = contacts.get(order.phone);
    if (contact) contact.orders++;
    else contacts.set(order.phone, { name: order.name, phone: order.phone, orders: 1, lastOrder: order.createdAt });
  }
  return { orders, contacts: [...contacts.values()] };
}
