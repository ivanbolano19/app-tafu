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

const { createApi } = await import('../server/api.mjs');
const { openStorage } = await import('../server/compartido/storage.mjs');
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
  const profile = await call(restaurantPath + '/productos', {
    method: 'POST', data: { name: 'Plato', category, available: true, image, variantes: [{ nombre: 'Mediana', precio: 12000, sku: 'QA-M' }] }
  });
  const item = profile.dishes[0];
  await call(restaurantPath + '/perfil', { method: 'PUT', data: { name: slug, published: true } });
  const menu = await call('/api/cliente/' + slug, { anonymous: true });
  assert.equal(menu.dishes[0].image, image);
  assert.equal(menu.account, undefined);
  await call(image, { anonymous: true });
  const { id } = await call('/api/cliente/' + slug + '/pedidos', {
    method: 'POST', anonymous: true, status: 201, data: {
      mode: 'mesa', table: '5', name: 'QA', requestId: randomUUID(),
      items: [{ id: item.id, variantId: item.variantes[0].id, price: 12000, quantity: 2 }]
    }
  });
  const shift = await call(restaurantPath + '/pos/caja', { method: 'POST', status: 201, data: { cashier: 'QA', opening: 50000 } });
  const sold = await call(restaurantPath + '/pos/ventas', {
    method: 'POST', status: 201, data: { requestId: randomUUID(), orderId: id, shiftId: shift.id, payment: 'efectivo' }
  });
  assert.equal(sold.items[0].sku, 'QA-M');
  assert.equal((await call(restaurantPath + '/panel')).orders[0].receiptNumber, sold.number);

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
    assert.equal((await call(restaurantPath + '/panel')).orders[0].id, id);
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
