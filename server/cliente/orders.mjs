import { randomBytes } from 'node:crypto';
import { digits, fail, field, phonePattern, tablePattern } from '../compartido/http.mjs';

import { etiqueta } from '../../dominio/productos.mjs';
import { lineas, total } from './lineas.mjs';

const pesos = new Intl.NumberFormat('es-CO');
const money = amount => 'COP ' + pesos.format(amount);

export async function makeOrder(store, restaurant, input) {
  const state = store.read();
  if (typeof input.requestId !== 'string' || !/^[a-f0-9-]{36}$/i.test(input.requestId)) fail(400, 'No se pudo identificar el pedido.');
  const existing = state.orders.find(o => o.restaurantId === restaurant.id && o.requestId === input.requestId);
  if (existing) return { order: existing, created: false };
  const mode = input.mode;
  if (mode !== 'mesa' && mode !== 'domicilio') fail(400, 'Elige una modalidad de pedido.');
  const name = field(input.name, 80);
  const table = mode === 'mesa' ? field(input.table, 12) : '';
  const givenPhone = mode === 'domicilio' ? digits(input.phone) : '';
  const phone = /^3\d{9}$/.test(givenPhone) ? '57' + givenPhone : givenPhone;
  const address = mode === 'domicilio' ? field(input.address, 140) : '';
  const neighborhood = mode === 'domicilio' ? field(input.neighborhood, 80) : '';
  if (!name) fail(400, 'Escribe tu nombre.');
  if (mode === 'mesa' && !tablePattern.test(table)) fail(400, 'Escribe el número o nombre de la mesa.');
  if (mode === 'domicilio' && (!restaurant.delivery || !restaurant.whatsapp)) fail(409, 'Este restaurante no tiene domicilio habilitado.');
  if (mode === 'domicilio' && (!phonePattern.test(phone) || !address || !neighborhood)) fail(400, 'Completa el teléfono, la dirección y el barrio.');
  const items = lineas(restaurant, input.items);
  const order = {
    id: randomBytes(5).toString('hex').toUpperCase(), requestId: input.requestId,
    restaurantId: restaurant.id, mode, name, table, phone, address, neighborhood,
    notes: field(input.notes, 350), items, total: total(items),
    status: mode === 'mesa' ? 'recibido' : 'pendiente', createdAt: new Date().toISOString()
  };
  if (mode === 'domicilio') {
    const message = [
      `Hola, ${restaurant.name}. Quisiera confirmar el pedido #${order.id} a domicilio.`, '',
      ...items.map(item => `• ${item.quantity} × ${etiqueta(item.name, item.variantName)} — ${money(item.price * item.quantity)}`), '',
      `Subtotal de la carta: ${money(order.total)}`,
      `Nombre: ${name}`, `Teléfono: ${phone}`, `Dirección: ${address}`, `Barrio: ${neighborhood}`,
      ...(order.notes ? [`Observaciones: ${order.notes}`] : []), '',
      '¿Me confirman el costo de envío y el tiempo estimado?'
    ].join('\n');
    order.whatsappUrl = 'https://wa.me/' + restaurant.whatsapp + '?text=' + encodeURIComponent(message);
  }
  await store.save({ ...state, orders: [order, ...state.orders] });
  return { order, created: true };
}
