import { createReadStream, existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { mkdir, writeFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { fail } from './http.mjs';

export const project = fileURLToPath(new URL('../../', import.meta.url));
export const dataFile = resolve(process.env.TAFU_DATA_FILE || resolve(project, '.tafu', 'data-v2.json'));
export const dataDirectory = dirname(dataFile);
const uploads = resolve(dataDirectory, 'uploads');

function localStorage() {
  let data = existsSync(dataFile) ? JSON.parse(readFileSync(dataFile, 'utf8')) : { restaurants: [], orders: [] };
  const sessions = new Map();
  const scope = {
    read: () => data,
    save(next) {
      mkdirSync(dataDirectory, { recursive: true });
      const temporary = dataFile + '.tmp';
      writeFileSync(temporary, JSON.stringify(next, null, 2), { mode: 0o600 });
      renameSync(temporary, dataFile);
      data = next;
    }
  };
  return {
    scope: id => data.restaurants.some(restaurant => restaurant.id === id) ? scope : null,
    health() {},
    directory: () => data.restaurants.filter(restaurant => restaurant.published),
    resolveSlug: slug => data.restaurants.find(restaurant => restaurant.slug === slug)?.id,
    login(email) {
      const restaurant = data.restaurants.find(entry => entry.account.email === email);
      return restaurant && { id: restaurant.id, ...restaurant.account };
    },
    register(restaurant) {
      if (data.restaurants.some(entry => entry.slug === restaurant.slug || entry.account.email === restaurant.account.email)) {
        fail(409, 'El correo o el enlace de la carta ya está en uso.');
      }
      scope.save({ ...data, restaurants: [...data.restaurants, restaurant] });
    },
    getSession(token) {
      const session = sessions.get(token);
      if (session?.expires > Date.now()) return session.id;
      sessions.delete(token);
    },
    putSession(token, id, expires) {
      for (const [key, session] of sessions) if (session.expires <= Date.now()) sessions.delete(key);
      sessions.set(token, { id, expires });
    },
    deleteSession: token => sessions.delete(token),
    media: {
      exists: (owner, name) => existsSync(resolve(uploads, owner, name)),
      stream: (owner, name) => createReadStream(resolve(uploads, owner, name)),
      async put(owner, name, buffer) {
        await mkdir(resolve(uploads, owner), { recursive: true });
        await writeFile(resolve(uploads, owner, name), buffer, { flag: 'wx' });
      }
    }
  };
}

export async function openStorage() {
  const driver = process.env.TAFU_STORAGE_DRIVER || 'local';
  if (driver === 'firebase') {
    if (process.env.NODE_ENV === 'production' && (process.env.FIRESTORE_EMULATOR_HOST || process.env.FIREBASE_STORAGE_EMULATOR_HOST || process.env.STORAGE_EMULATOR_HOST)) {
      throw new Error('Producción requiere servicios de Firebase reales.');
    }
    const { firebaseStorage } = await import('./persistencia/firebase.mjs');
    return firebaseStorage();
  }
  if (driver !== 'local') throw new Error('TAFU_STORAGE_DRIVER debe ser local o firebase.');
  if (process.env.NODE_ENV === 'production') throw new Error('Producción requiere el almacenamiento Firebase.');
  return localStorage();
}
