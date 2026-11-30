import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { randomUUID } from 'node:crypto';
import { mkdtemp } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import sharp from 'sharp';

const firebase = process.argv.includes('--firebase-emulator');
if (firebase) {
  if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_STORAGE_EMULATOR_HOST) {
    throw new Error('Inicia los emuladores y configura sus direcciones antes de correr esta prueba.');
  }
  for (const name of ['FIRESTORE_EMULATOR_HOST', 'FIREBASE_STORAGE_EMULATOR_HOST']) {
    if (!/^127\.0\.0\.1:\d+$/.test(process.env[name])) throw new Error('Usa emuladores en loopback.');
  }
  process.env.TAFU_STORAGE_DRIVER = 'firebase';
  process.env.TAFU_FIREBASE_PROJECT = 'demo-tafu';
  process.env.TAFU_STORAGE_BUCKET = 'demo-tafu.appspot.com';
} else {
  process.env.TAFU_STORAGE_DRIVER = 'local';
  process.env.TAFU_DATA_FILE = join(await mkdtemp(join(tmpdir(), 'tafu-smoke-')), 'data.json');
}

const bridgeUrl = 'https://bridge.tafu.example/emision';
const documentUrl = 'https://bridge.tafu.example/documento.pdf';
const bridgeRequests = [];
const nativeFetch = globalThis.fetch;
process.env.TAFU_DIAN_BRIDGE_URL = bridgeUrl;
process.env.TAFU_DIAN_BRIDGE_TOKEN = 'test-bridge';
globalThis.fetch = (url, options) => {
  if (url !== bridgeUrl) return nativeFetch(url, options);
  bridgeRequests.push({ reference: options.headers['Idempotency-Key'], ...JSON.parse(options.body) });
  const result = bridgeRequests.length === 1 ? { status: 'pendiente' }
    : { status: 'validado', number: 'FISCAL-1', code: 'a'.repeat(96), representationUrl: documentUrl };
  return Promise.resolve(Response.json(result));
};

const { createApi } = await import('../server/api.mjs');
const { openStorage } = await import('../server/compartido/storage.mjs');
const { mainSubject } = await import('../server/restaurante/fotos/procesar.mjs');
const ready = openStorage();
let handler = createApi(ready);
const server = createServer((req, res) => handler(req, res));
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const origin = 'http://127.0.0.1:' + server.address().port;
const tag = randomUUID().slice(0, 8);
const slug = 'qa-' + tag;
let cookie = '';

async function call(path, { method = 'GET', data, binary, status = 200, anonymous = false, headers = {} } = {}) {
  if (data) headers['Content-Type'] = 'application/json';
  if (!anonymous && cookie) headers.Cookie = cookie;
  const res = await fetch(origin + path, { method, headers, body: binary ?? (data && JSON.stringify(data)) });
  assert.equal(res.status, status, path + (res.status === status ? '' : ' · ' + await res.text()));
  if (res.headers.get('set-cookie') && !anonymous) cookie = res.headers.get('set-cookie').split(';')[0];
  if (res.headers.get('content-type')?.startsWith('application/json')) return res.json();
  await res.arrayBuffer();
  return res.headers;
}

const restaurantPath = '/api/restaurante';
const register = handle => call(restaurantPath + '/registro', {
  method: 'POST', data: { name: handle, slug: handle, email: handle + '@tafu.example', password: 'Tafu-test-only-2026' }, status: 201
});
try {
  const probability = new Float32Array(32 * 24);
  for (let row = 4; row < 20; row++) probability.fill(.95, row * 32 + 7, row * 32 + 23);
  for (let row = 4; row < 8; row++) probability.fill(.99, row * 32 + 26, row * 32 + 30);
  probability[10 * 32 + 6] = .45;
  probability[10 * 32 + 5] = .26;
  const selected = mainSubject(probability, 32, 24);
  assert.equal(selected[10 * 32 + 15], 255);
  assert(selected[10 * 32 + 5] > 0 && selected[10 * 32 + 5] < 255);
  assert.equal(selected[5 * 32 + 28], 0);

  await register(slug);
  const ownerCookie = cookie;
  const categories = await call(restaurantPath + '/categorias', { method: 'POST', data: { name: 'Platos' } });
  const category = categories.categories[0].id;
  const pixels = Buffer.alloc(16 * 16 * 4);
  for (let i = 0; i < 256; i++) if (i % 16 < 8) { pixels[i * 4] = 200; pixels[i * 4 + 3] = 255; }
  const binary = await sharp(pixels, { raw: { width: 16, height: 16, channels: 4 } }).png().toBuffer();
  const { image } = await call(restaurantPath + '/fotos?tipo=producto', { method: 'POST', binary, status: 201 });
  await call(image, { anonymous: true, status: 401 });
  assert.equal((await call(image)).get('content-type'), 'image/webp');
  const protectedPhoto = await fetch(origin + image, { headers: { Cookie: ownerCookie } });
  const normalized = await sharp(Buffer.from(await protectedPhoto.arrayBuffer())).metadata();
  assert.deepEqual({ width: normalized.width, height: normalized.height, alpha: normalized.hasAlpha }, { width: 960, height: 960, alpha: true });
  const jpeg = await sharp({ create: { width: 160, height: 100, channels: 3, background: '#d3a461' } }).jpeg().toBuffer();
  const original = await call(restaurantPath + '/fotos?tipo=producto&recorte=0', { method: 'POST', binary: jpeg, status: 201 });
  const originalPhoto = await fetch(origin + original.image, { headers: { Cookie: ownerCookie } });
  const originalDimensions = await sharp(Buffer.from(await originalPhoto.arrayBuffer())).metadata();
  assert.deepEqual([originalDimensions.width, originalDimensions.height, originalDimensions.hasAlpha], [160, 100, false]);
  const profile = await call(restaurantPath + '/productos', {
    method: 'POST', data: { name: 'Plato', category, available: true, image, taxType: 'INC', taxRate: 800,
      variantes: [{ nombre: 'Mediana', precio: 12000, sku: 'QA-M' }] }
  });
  const item = profile.dishes[0];
  const publicFields = { name: slug, published: true, location: 'Calle de prueba', city: 'Medellín', hours: 'Lun a sáb, 12 a 9' };
  await call(restaurantPath + '/perfil', { method: 'PUT', data: publicFields });
  const issuer = { legalName: 'Restaurante de prueba SAS', taxId: '900123456-7', address: 'Dirección fiscal', city: 'Medellín',
    email: 'facturacion@tafu.example', branch: 'Centro', prefix: 'CAJA', start: 7, paper: '58', cashier: 'QA' };
  await call(restaurantPath + '/pos/configuracion', { method: 'PUT', data: issuer });
  const menu = await call('/api/cliente/' + slug, { anonymous: true });
  assert.equal(menu.city, publicFields.city);
  assert.equal(menu.hours, publicFields.hours);
  assert.equal(menu.dishes[0].image, image);
  assert.equal(menu.account, undefined);
  assert.equal(menu.billing, undefined);
  await call(image, { anonymous: true });
  const { id } = await call('/api/cliente/' + slug + '/pedidos', {
    method: 'POST', anonymous: true, status: 201, data: {
      mode: 'mesa', table: '5', name: 'QA', requestId: randomUUID(),
      items: [{ id: item.id, variantId: item.variantes[0].id, price: 12000, quantity: 2 }]
    }
  });
  const posPath = restaurantPath + '/pos';
  const sell = (data, status = 201) => call(posPath + '/ventas', { method: 'POST', status, data });
  const data = { requestId: randomUUID(), orderId: id, payment: 'efectivo', cashReceived: 30000,
    buyerName: 'Persona de prueba', buyerId: '12345', buyerIdType: 'CC' };
  await sell(data, 409);
  const shift = await call(posPath + '/caja', { method: 'POST', status: 201, data: { cashier: 'QA', opening: 50000 } });
  await call(posPath + '/caja', { method: 'POST', status: 409, data: { cashier: 'Otro', opening: 0 } });
  data.shiftId = shift.id;
  await sell({ ...data, cashReceived: 23000 }, 400);
  const sold = await sell(data);
  assert.equal(sold.number, 'CAJA-000007');
  assert.equal(sold.items[0].sku, 'QA-M');
  assert.equal(sold.table, '5');
  assert.equal(sold.buyer.idType, 'CC');
  assert.equal(sold.cashReceived, 30000);
  assert.equal(sold.change, 6000);
  assert.deepEqual(sold.taxes, [{ type: 'INC', rate: 800, base: 22222, value: 1778 }]);
  assert.equal((await sell(data)).id, sold.id);
  const counterSale = { shiftId: shift.id, requestId: randomUUID(), payment: 'tarjeta',
    items: [{ id: item.id, variantId: item.variantes[0].id, price: 12000, quantity: 1 }] };
  await sell(counterSale);
  const active = (await call(posPath)).active;
  assert.deepEqual(active.payments, { efectivo: 24000, tarjeta: 12000, transferencia: 0 });
  assert.equal(active.expected, 74000);
  assert.equal(active.sales, 2);
  const closed = await call(posPath + '/caja/' + shift.id, { method: 'PATCH', data: { counted: 73000 } });
  assert.equal(closed.difference, -1000);
  await sell({ ...counterSale, requestId: randomUUID() }, 409);
  await call(posPath + '/configuracion', { method: 'PUT', data: { ...issuer, legalName: 'Razón social nueva' } });
  const issue = (issueData, status = 200) => call(posPath + '/ventas/' + sold.id + '/electronico', { method: 'POST', data: issueData, status });
  const send = { type: 'pos_electronico', action: 'enviar' };
  assert.equal((await issue(send)).fiscal.status, 'pendiente');
  await issue({ ...send, action: 'registrar', number: 'OTRO', code: 'b'.repeat(96) }, 409);
  const issued = await issue(send);
  assert.equal(issued.issuer.legalName, issuer.legalName);
  assert.equal(issued.fiscal.status, 'validado');
  assert.equal(issued.fiscal.representationUrl, documentUrl);
  assert.equal(bridgeRequests[0].reference, bridgeRequests[1].reference);
  assert.equal(bridgeRequests[0].buyer.idType, 'CC');
  await issue(send, 409);
  assert.equal((await call(restaurantPath + '/panel')).orders.find(order => order.id === id).receiptNumber, sold.number);

  cookie = '';
  await register(slug + '-otro');
  assert.equal((await call(restaurantPath + '/panel')).orders.length, 0);
  await call(restaurantPath + '/pedidos/' + id, { method: 'PATCH', data: { status: 'preparando' }, status: 404 });
  await call(restaurantPath + '/perfil', { method: 'PUT', data: { name: 'Otro', image }, status: 400 });
  cookie = ownerCookie;

  if (firebase) {
    const store = await ready;
    const first = await store.scope(profile.id);
    const old = await store.scope(profile.id);
    await first.save(first.read());
    await assert.rejects(() => old.save(old.read()), error => error.status === 409);
    handler = createApi(Promise.resolve(await openStorage()));
    assert((await call(restaurantPath + '/panel')).orders.some(order => order.id === id));
  }
  await call(restaurantPath + '/perfil', { method: 'PUT', data: { name: slug }, status: 403, headers: { Origin: 'https://other.example' } });
  console.log(`OK (${process.env.TAFU_STORAGE_DRIVER}): acceso, fotos, carta, variantes, pedido, POS e aislamiento.`);
} finally {
  await new Promise(resolve => server.close(resolve));
  if (firebase) {
    const { getApps, deleteApp } = await import('firebase-admin/app');
    await Promise.all(getApps().map(deleteApp));
  }
}
