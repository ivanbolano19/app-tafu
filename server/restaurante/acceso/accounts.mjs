import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import { field, fail, slug } from '../../compartido/http.mjs';

const derive = promisify(scrypt);
const dummySalt = randomBytes(16).toString('hex');
const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const sessionTime = 12 * 60 * 60 * 1000;
const hex = () => randomBytes(24).toString('hex');

export const publicRestaurant = restaurant => {
  const { account, ...profile } = restaurant;
  return profile;
};

function cookie(req, token, age) {
  const secure = req.socket.encrypted || process.env.TAFU_PUBLIC_URL?.startsWith('https://');
  return `tafu_restaurant=${token}; HttpOnly; SameSite=Lax; Path=/; Max-Age=${age}${secure ? '; Secure' : ''}`;
}

export function accounts(store) {
  const sessions = new Map();
  const attempts = new Map();

  function sessionId(req) {
    return /(?:^|;\s*)tafu_restaurant=([a-f0-9]{48})(?:;|$)/.exec(req.headers.cookie || '')?.[1];
  }

  function start(req, res, restaurant) {
    const now = Date.now();
    for (const [key, value] of sessions) if (value.expires <= now) sessions.delete(key);
    sessions.delete(sessionId(req));
    const token = hex();
    sessions.set(token, { id: restaurant.id, expires: now + sessionTime });
    res.setHeader('Set-Cookie', cookie(req, token, sessionTime / 1000));
    return publicRestaurant(restaurant);
  }

  function limit(key, max, seconds) {
    const now = Date.now();
    for (const [address, entry] of attempts) if (entry.expires <= now) attempts.delete(address);
    const entry = attempts.get(key) || { count: 0, expires: now + seconds * 1000 };
    if (entry.count >= max || (attempts.size >= 10000 && !attempts.has(key))) fail(429, 'Espera un momento antes de volver a intentarlo.');
    attempts.set(key, { ...entry, count: entry.count + 1 });
  }

  return {
    async register(req, res, data) {
      limit('register:' + req.socket.remoteAddress, 12, 900);
      const name = field(data.name, 80);
      const email = field(data.email, 160).toLowerCase();
      const handle = slug(data.slug || name);
      const password = typeof data.password === 'string' ? data.password : '';
      if (!name || !handle || !emailPattern.test(email) || password.length < 10 || password.length > 128) {
        fail(400, 'Completa el nombre, el correo y una contraseña de 10 a 128 caracteres.');
      }
      const salt = randomBytes(16).toString('hex');
      const passwordHash = (await derive(password, salt, 64)).toString('hex');
      const state = store.read();
      if (state.restaurants.some(r => r.account.email === email || r.slug === handle)) {
        fail(409, 'El correo o el enlace de la carta ya está en uso.');
      }
      const restaurant = {
        id: randomBytes(12).toString('hex'), slug: handle, name, location: '', description: '',
        image: '', whatsapp: '', delivery: false, published: false, categories: [], dishes: [],
        account: { email, salt, passwordHash }
      };
      store.save({ ...state, restaurants: [...state.restaurants, restaurant] });
      return start(req, res, restaurant);
    },
    async login(req, res, data) {
      limit('login:' + req.socket.remoteAddress, 25, 300);
      const email = field(data.email, 160).toLowerCase();
      const password = typeof data.password === 'string' && data.password.length <= 128 ? data.password : '';
      const restaurant = store.read().restaurants.find(r => r.account.email === email);
      const candidate = await derive(password, restaurant?.account.salt || dummySalt, 64);
      if (!restaurant || !timingSafeEqual(candidate, Buffer.from(restaurant.account.passwordHash, 'hex'))) {
        fail(401, 'El correo o la contraseña no coinciden.');
      }
      return start(req, res, restaurant);
    },
    required(req) {
      const token = sessionId(req);
      const session = sessions.get(token);
      if (!session || session.expires <= Date.now()) {
        sessions.delete(token);
        fail(401, 'Inicia sesión para abrir el panel.');
      }
      return store.read().restaurants.find(r => r.id === session.id);
    },
    logout(req, res) {
      sessions.delete(sessionId(req));
      res.setHeader('Set-Cookie', cookie(req, '', 0));
    }
  };
}
