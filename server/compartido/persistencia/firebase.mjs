import { createHash } from 'node:crypto';
import { isDeepStrictEqual } from 'node:util';
import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { fail } from '../http.mjs';

const collections = { categories: 'categorias', dishes: 'productos', orders: 'pedidos', receipts: 'comprobantes', shifts: 'turnos' };
const hash = value => createHash('sha256').update(value).digest('hex');
const valueOf = document => document.exists ? document.data() : null;
const newest = (left, right) => (right.createdAt || right.issuedAt || right.openedAt || '').localeCompare(left.createdAt || left.issuedAt || left.openedAt || '');
const metadata = restaurant => {
  const { categories, dishes, account, ...profile } = restaurant;
  return profile;
};

export function firebaseStorage() {
  const projectId = process.env.TAFU_FIREBASE_PROJECT;
  const storageBucket = process.env.TAFU_STORAGE_BUCKET;
  if (!projectId || !storageBucket) throw new Error('Configura TAFU_FIREBASE_PROJECT y TAFU_STORAGE_BUCKET.');
  const name = 'tafu:' + projectId + ':' + storageBucket;
  const existing = getApps().find(app => app.name === name);
  const app = existing || initializeApp({ projectId, storageBucket }, name);
  const db = getFirestore(app);
  if (!existing) db.settings({ ignoreUndefinedProperties: true });
  const bucket = getStorage(app).bucket();
  const restaurants = db.collection('restaurantes');
  const slugs = db.collection('tafuSlugs');
  const logins = db.collection('tafuLogins');
  const sessions = db.collection('tafuSesiones');

  async function scope(id, sections = []) {
    const ref = restaurants.doc(id);
    const keys = [...new Set(sections)];
    const snapshot = await db.runTransaction(async transaction => {
      const doc = await transaction.get(ref);
      if (!doc.exists) return null;
      const reads = await Promise.all(keys.map(key => transaction.get(ref.collection(collections[key]))));
      return { profile: doc.data(), reads };
    }, { readOnly: true });
    if (!snapshot) return null;

    let { revision, ...profile } = snapshot.profile;
    const records = Object.fromEntries(keys.map((key, index) => {
      const rows = snapshot.reads[index].docs.map(doc => doc.data());
      if (key === 'categories' || key === 'dishes') rows.sort((a, b) => a.position - b.position);
      return [key, key === 'categories' || key === 'dishes' ? rows.map(row => row.value) : rows.map(row => row.value).sort(newest)];
    }));
    let state = {
      restaurants: [{ ...profile, categories: records.categories ?? [], dishes: records.dishes ?? [] }],
      orders: records.orders ?? [], receipts: records.receipts ?? [], shifts: records.shifts ?? []
    };
    return {
      read: () => state,
      async save(next) {
        const previousRestaurant = state.restaurants[0];
        const nextRestaurant = next.restaurants[0];
        await db.runTransaction(async transaction => {
          const current = await transaction.get(ref);
          if (current.data()?.revision !== revision) fail(409, 'El restaurante cambió mientras guardabas. Actualiza e intenta nuevamente.');
          for (const key of keys) {
            const previous = previousRestaurant[key] ?? state[key];
            const updated = nextRestaurant[key] ?? next[key];
            const positionMatters = key === 'categories' || key === 'dishes';
            const oldRows = new Map(previous.map((value, position) => [value.id, { value, position }]));
            const parent = ref.collection(collections[key]);
            updated.forEach((value, position) => {
              const old = oldRows.get(value.id);
              oldRows.delete(value.id);
              if (!old || (positionMatters && position !== old.position) || !isDeepStrictEqual(old.value, value)) {
                transaction.set(parent.doc(value.id), positionMatters ? { value, position } : { value });
              }
            });
            for (const id of oldRows.keys()) transaction.delete(parent.doc(id));
          }
          transaction.set(ref, { ...metadata(nextRestaurant), revision: revision + 1 });
        });
        revision++;
        state = next;
      }
    };
  }

  return {
    scope,
    async health() { await restaurants.limit(1).get(); },
    async directory() {
      const result = await restaurants.where('published', '==', true).select('slug', 'name', 'location', 'city', 'description', 'image').get();
      return result.docs.map(doc => doc.data());
    },
    async resolveSlug(slug) { return valueOf(await slugs.doc(slug).get())?.id; },
    async login(email) { return valueOf(await logins.doc(hash(email)).get()); },
    async register(restaurant) {
      const slugRef = slugs.doc(restaurant.slug);
      const loginRef = logins.doc(hash(restaurant.account.email));
      await db.runTransaction(async transaction => {
        const [slug, email] = await transaction.getAll(slugRef, loginRef);
        if (slug.exists || email.exists) fail(409, 'El correo o el enlace de la carta ya está en uso.');
        transaction.create(slugRef, { id: restaurant.id });
        transaction.create(loginRef, { id: restaurant.id, ...restaurant.account });
        transaction.create(restaurants.doc(restaurant.id), { ...metadata(restaurant), revision: 0 });
      });
    },
    async getSession(token) {
      const session = valueOf(await sessions.doc(hash(token)).get());
      return session?.expiresAt.toMillis() > Date.now() ? session.id : null;
    },
    async putSession(token, id, expires) {
      await sessions.doc(hash(token)).create({ id, expiresAt: new Date(expires) });
    },
    async deleteSession(token) { await sessions.doc(hash(token)).delete(); },
    media: {
      async exists(owner, name) { return (await bucket.file(`restaurantes/${owner}/productos/${name}`).exists())[0]; },
      stream(owner, name) { return bucket.file(`restaurantes/${owner}/productos/${name}`).createReadStream(); },
      async put(owner, name, buffer) {
        await bucket.file(`restaurantes/${owner}/productos/${name}`).save(buffer, {
          resumable: false, contentType: 'image/webp', preconditionOpts: { ifGenerationMatch: 0 },
          metadata: { cacheControl: 'private, no-store' }
        });
      }
    }
  };
}
