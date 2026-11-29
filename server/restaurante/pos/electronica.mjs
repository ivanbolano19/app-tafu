import { fail, field } from '../../compartido/http.mjs';
import { receiptFor, setFiscal } from './comprobantes.mjs';

const types = ['factura_electronica', 'pos_electronico'];
const endpoint = process.env.TAFU_DIAN_BRIDGE_URL;
const key = process.env.TAFU_DIAN_BRIDGE_TOKEN;
export const bridgeReady = Boolean(endpoint && key && /^https:\/\//i.test(endpoint));
const inFlight = new Set();

function fiscalData(input) {
  const number = field(input.number, 45);
  const code = field(input.code, 110).toLowerCase();
  if (!number || !/^[a-f0-9]{96}$/.test(code)) fail(400, 'Indica el número fiscal y el CUFE o CUDE de 96 caracteres.');
  return { number, code };
}

function distinct(store, restaurant, receipt, document) {
  if ((store.read().receipts ?? []).some(other => other.id !== receipt.id && other.restaurantId === restaurant.id &&
    other.fiscal?.number && (other.fiscal.code === document.code || (other.fiscal.type === document.type && other.fiscal.number === document.number)))) {
    fail(409, 'Ese documento electrónico ya está ligado a otra venta.');
  }
}

export async function fiscalDocument(store, restaurant, id, input) {
  const receipt = receiptFor(store, restaurant, id);
  const type = input.type;
  if (!types.includes(type)) fail(400, 'Selecciona factura electrónica o POS electrónico.');
  if (receipt.fiscal?.number) fail(409, 'La venta ya tiene un documento electrónico.');
  if (inFlight.has(id)) fail(409, 'Hay una solicitud en curso para esta venta.');
  if (receipt.fiscal?.status === 'pendiente' && receipt.fiscal.type !== type) fail(409, 'Consulta primero la solicitud electrónica pendiente.');
  if (input.action === 'registrar') {
    const result = { type, status: 'registrado', ...fiscalData(input), updatedAt: new Date().toISOString() };
    distinct(store, restaurant, receipt, result);
    return setFiscal(store, restaurant, id, result);
  }
  if (input.action !== 'enviar') fail(400, 'Selecciona cómo registrar el documento.');
  if (!bridgeReady) fail(409, 'Configura la conexión del proveedor para solicitar emisión electrónica.');
  if (!receipt.issuer.legalName || !receipt.issuer.taxId || !receipt.issuer.address || !receipt.issuer.city) fail(400, 'El comprobante necesita los datos completos del emisor.');
  const reference = 'tafu-' + receipt.id + '-' + type;
  inFlight.add(id);
  try {
    setFiscal(store, restaurant, id, { type, status: 'pendiente', reference, updatedAt: new Date().toISOString() });
    const response = await fetch(endpoint, {
      method: 'POST', redirect: 'error', signal: AbortSignal.timeout(12000),
      headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + key, 'Idempotency-Key': reference },
      body: JSON.stringify({
        reference, type, issuer: receipt.issuer, buyer: receipt.buyer, items: receipt.items, issuedAt: receipt.issuedAt,
        orderId: receipt.orderId, payment: receipt.payment, base: receipt.base, taxes: receipt.taxes, total: receipt.total
      })
    });
    if (!response.ok) fail(502, 'El proveedor no confirmó la solicitud. Consulta o reintenta con la misma referencia.');
    const result = await response.json();
    if (result.status === 'pendiente') return receiptFor(store, restaurant, id);
    if (result.status === 'rechazado') {
      return setFiscal(store, restaurant, id, { type, status: 'rechazado', reference, message: field(result.message, 300), updatedAt: new Date().toISOString() });
    }
    if (result.status !== 'validado') fail(502, 'El proveedor devolvió un estado desconocido.');
    const approved = { type, status: 'validado', reference, ...fiscalData(result), updatedAt: new Date().toISOString() };
    distinct(store, restaurant, receipt, approved);
    return setFiscal(store, restaurant, id, approved);
  } catch (error) {
    if (error.status >= 500) throw error;
    fail(502, 'Falta confirmación del proveedor. Puedes reintentar con la misma referencia.');
  } finally {
    inFlight.delete(id);
  }
}
