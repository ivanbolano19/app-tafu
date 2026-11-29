import { fail, json } from '../../compartido/http.mjs';
import { openShift, closeShift, panelPos } from './caja.mjs';
import { billingProfile, recordSale } from './comprobantes.mjs';
import { isBridgeReady, fiscalDocument } from './electronica.mjs';

const shiftPath = /^\/api\/restaurante\/pos\/caja\/([a-f0-9]{16})$/;
const fiscalPath = /^\/api\/restaurante\/pos\/ventas\/([a-f0-9]{20})\/electronico$/;

export async function posRoutes(store, persist, restaurant, input, method, path, res) {
  if (path === '/api/restaurante/pos' && method === 'GET') return json(res, 200, { ...panelPos(store, restaurant), bridgeReady: isBridgeReady(restaurant) });
  if (path === '/api/restaurante/pos/configuracion' && method === 'PUT') return json(res, 200, await persist(billingProfile(restaurant, input)));
  if (path === '/api/restaurante/pos/caja' && method === 'POST') return json(res, 201, await openShift(store, restaurant, input));
  const shift = shiftPath.exec(path);
  if (shift && method === 'PATCH') return json(res, 200, await closeShift(store, restaurant, shift[1], input));
  if (path === '/api/restaurante/pos/ventas' && method === 'POST') return json(res, 201, await recordSale(store, restaurant, input));
  const fiscal = fiscalPath.exec(path);
  if (fiscal && method === 'POST') return json(res, 200, await fiscalDocument(store, restaurant, fiscal[1], input));
  fail(404, 'Ruta no encontrada.');
}
