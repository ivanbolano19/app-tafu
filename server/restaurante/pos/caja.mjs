import { randomBytes } from 'node:crypto';
import { fail, field } from '../../compartido/http.mjs';

export function cajas(store, restaurant) {
  return (store.read().shifts ?? []).filter(shift => shift.restaurantId === restaurant.id);
}

function balance(shift, receipts) {
  const payments = { efectivo: 0, tarjeta: 0, transferencia: 0 };
  for (const receipt of receipts) if (receipt.shiftId === shift.id) payments[receipt.payment] += receipt.total;
  return { payments, expected: shift.opening + payments.efectivo };
}

export function panelPos(store, restaurant) {
  const receipts = (store.read().receipts ?? []).filter(receipt => receipt.restaurantId === restaurant.id);
  const shifts = cajas(store, restaurant).map(shift => ({ ...shift, ...balance(shift, receipts) }));
  return { active: shifts.find(shift => !shift.closedAt), shifts, receipts };
}

function cash(value) {
  if (!Number.isSafeInteger(value) || value < 0 || value > 1000000000) fail(400, 'Ingresa un valor de caja válido en pesos.');
  return value;
}

export async function openShift(store, restaurant, input) {
  if (cajas(store, restaurant).some(shift => !shift.closedAt)) fail(409, 'Ya hay una caja abierta.');
  const shift = {
    id: randomBytes(8).toString('hex'), restaurantId: restaurant.id, cashier: field(input.cashier, 60),
    opening: cash(input.opening), openedAt: new Date().toISOString()
  };
  if (!shift.cashier) fail(400, 'Escribe el nombre de quien abre caja.');
  const state = store.read();
  await store.save({ ...state, shifts: [shift, ...(state.shifts ?? [])] });
  return shift;
}

export async function closeShift(store, restaurant, id, input) {
  const shift = cajas(store, restaurant).find(item => item.id === id);
  if (!shift || shift.closedAt) fail(409, 'Esa caja ya está cerrada o no existe.');
  const counted = cash(input.counted);
  const state = store.read();
  const totals = balance(shift, (state.receipts ?? []).filter(item => item.restaurantId === restaurant.id));
  const closed = { ...shift, ...totals, counted, difference: counted - totals.expected, closedAt: new Date().toISOString() };
  await store.save({ ...state, shifts: state.shifts.map(item => item.id === id ? closed : item) });
  return closed;
}
