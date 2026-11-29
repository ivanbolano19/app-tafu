import { randomBytes } from 'node:crypto';
import { fail, field } from '../../compartido/http.mjs';
import { lineas, total } from '../../cliente/lineas.mjs';
import { cajas } from './caja.mjs';

const paymentTypes = ['efectivo', 'tarjeta', 'transferencia'];
export const billingDefaults = {
  legalName: '', taxId: '', address: '', city: '', phone: '', prefix: 'POS', start: 1,
  footer: '', paper: '80', showSku: true
};

export function billingProfile(restaurant, input) {
  const prefix = field(input.prefix, 10).toUpperCase();
  if (!/^[A-Z0-9]{1,10}$/.test(prefix) || !Number.isSafeInteger(input.start) || input.start < 1 || input.start > 999999999) {
    fail(400, 'El prefijo POS admite letras y números. Escribe un inicio de 1 a 999999999.');
  }
  return {
    ...restaurant, billing: {
      legalName: field(input.legalName, 100), taxId: field(input.taxId, 24), address: field(input.address, 120),
      city: field(input.city, 90), phone: field(input.phone, 24), prefix, start: input.start, footer: field(input.footer, 140),
      paper: input.paper === '58' ? '58' : '80', showSku: input.showSku === true
    }
  };
}

export function resumen(items) {
  const taxes = new Map();
  let base = 0;
  for (const item of items) {
    const gross = item.price * item.quantity;
    const rate = item.taxRate || 0;
    const tax = Math.round(gross * rate / (10000 + rate));
    base += gross - tax;
    if (!rate || !item.taxType || item.taxType === 'ninguno') continue;
    const key = item.taxType + ':' + rate;
    const group = taxes.get(key) || { type: item.taxType, rate, base: 0, value: 0 };
    group.base += gross - tax;
    group.value += tax;
    taxes.set(key, group);
  }
  return { base, taxes: [...taxes.values()], total: total(items) };
}

export function receiptFor(store, restaurant, id) {
  const receipt = (store.read().receipts ?? []).find(item => item.restaurantId === restaurant.id && item.id === id);
  if (!receipt) fail(404, 'Comprobante no encontrado.');
  return receipt;
}

export async function recordSale(store, restaurant, input) {
  const state = store.read();
  const receipts = state.receipts ?? [];
  if (typeof input.requestId !== 'string' || !/^[a-f0-9-]{36}$/i.test(input.requestId)) fail(400, 'No se pudo identificar el cobro.');
  const previous = receipts.find(item => item.restaurantId === restaurant.id && item.requestId === input.requestId);
  if (previous) return previous;
  const shift = cajas(store, restaurant).find(item => item.id === input.shiftId && !item.closedAt);
  if (!shift) fail(409, 'Abre la caja para registrar el cobro.');
  if (!paymentTypes.includes(input.payment)) fail(400, 'Selecciona el medio de pago.');

  let order;
  let items;
  if (input.orderId) {
    order = state.orders.find(entry => entry.id === input.orderId && entry.restaurantId === restaurant.id);
    if (!order) fail(404, 'Pedido no encontrado.');
    if (order.receiptNumber || ['pendiente', 'cancelado'].includes(order.status)) fail(409, 'El pedido tiene un cobro o no está confirmado.');
    items = order.items;
  } else {
    items = lineas(restaurant, input.items);
    do {
      order = { id: randomBytes(5).toString('hex').toUpperCase() };
    } while (state.orders.some(item => item.id === order.id));
    order = {
      ...order, restaurantId: restaurant.id, mode: 'mostrador', status: 'entregado', name: '',
      phone: '', table: '', items, total: total(items), createdAt: new Date().toISOString()
    };
  }
  const issuer = { ...billingDefaults, ...restaurant.billing, tradeName: restaurant.name };
  const max = receipts.filter(item => item.restaurantId === restaurant.id && item.issuer.prefix === issuer.prefix)
    .reduce((value, item) => Math.max(value, item.sequence), 0);
  const sequence = Math.max(max + 1, issuer.start);
  if (sequence > 999999999) fail(409, 'La numeración de uso interno alcanzó el límite.');
  const number = issuer.prefix + '-' + String(sequence).padStart(6, '0');
  const buyer = { name: field(input.buyerName, 100) || order.name || 'Consumidor final', id: field(input.buyerId, 24), email: field(input.buyerEmail, 160) };
  const captured = {
    id: randomBytes(10).toString('hex'), restaurantId: restaurant.id, requestId: input.requestId,
    shiftId: shift.id, orderId: order.id, number, sequence, payment: input.payment, cashier: shift.cashier,
    issuedAt: new Date().toISOString(), issuer, buyer, items, ...resumen(items)
  };
  const chargedOrder = { ...order, receiptId: captured.id, receiptNumber: number };
  await store.save({
    ...state, receipts: [captured, ...receipts],
    orders: input.orderId ? state.orders.map(item => item.id === order.id ? chargedOrder : item) : [chargedOrder, ...state.orders]
  });
  return captured;
}

export async function setFiscal(store, restaurant, id, fiscal) {
  const state = store.read();
  const receipt = receiptFor(store, restaurant, id);
  const updated = { ...receipt, fiscal };
  await store.save({
    ...state,
    receipts: state.receipts.map(item => item.id === id ? updated : item),
    orders: state.orders.map(item => item.id === receipt.orderId ? { ...item, fiscalNumber: fiscal.number || '', fiscalStatus: fiscal.status } : item)
  });
  return updated;
}
