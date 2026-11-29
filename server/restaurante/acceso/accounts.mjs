import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import { field, fail, slug } from '../../compartido/http.mjs';
import { clientAddress, limiter, production } from '../../compartido/security.mjs';

const derive = promisify(scrypt);
const dummySalt = randomBytes(16).toString('hex');
const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const sessionTime = 12 * 60 * 60 * 1000;

export function publicRestaurant(restaurant) {
  const { account, ...profile } = restaurant;
  return profile;
}

function cookie(req, token, age) {
  const secure = production || req.socket.encrypted || process.env.TAFU_PUBLIC_URL?.startsWith('https://');
  return `tafu_restaurant=${token}; HttpOnly; SameSite=Lax; Path=/; Max-Age=${age}${secure ? '; Secure' : ''}`;
}

function sessionId(req) {
  return /(?:^|;\s*)tafu_restaurant=([a-f0-9]{48})(?:;|$)/.exec(req.headers.cookie || '')?.[1];
}

export function accounts(store) {
  const limit = limiter();

  async function start(req, res, id) {
    const previous = sessionId(req);
    if (previous) await store.deleteSession(previous);
    const token = randomBytes(24).toString('hex');
    await store.putSession(token, id, Date.now() + sessionTime);
    res.setHeader('Set-Cookie', cookie(req, token, sessionTime / 1000));
  }

  return {
    async register(req, res, data) {
      limit('register:' + clientAddress(req), 12, 900);
      const name = field(data.name, 80);
      const email = field(data.email, 160).toLowerCase();
      const handle = slug(data.slug || name);
      const password = typeof data.password === 'string' ? data.password : '';
      if (!name || !handle || !emailPattern.test(email) || password.length < 10 || password.length > 128) {
        fail(400, 'Completa el nombre, el correo y una contraseña de 10 a 128 caracteres.');
      }
      const salt = randomBytes(16).toString('hex');
      const passwordHash = (await derive(password, salt, 64)).toString('hex');
      const restaurant = {
        id: randomBytes(12).toString('hex'), slug: handle, name, location: '', description: '',
        image: '', whatsapp: '', delivery: false, published: false, categories: [], dishes: [],
        account: { email, salt, passwordHash }
      };
      await store.register(restaurant);
      await start(req, res, restaurant.id);
      return publicRestaurant(restaurant);
    },
    async login(req, res, data) {
      limit('login:' + clientAddress(req), 25, 300);
      const email = field(data.email, 160).toLowerCase();
      const password = typeof data.password === 'string' && data.password.length <= 128 ? data.password : '';
      const credentials = await store.login(email);
      const candidate = await derive(password, credentials?.salt || dummySalt, 64);
      if (!credentials || !timingSafeEqual(candidate, Buffer.from(credentials.passwordHash, 'hex'))) {
        fail(401, 'El correo o la contraseña no coinciden.');
      }
      const scope = await store.scope(credentials.id, ['categories', 'dishes']);
      const profile = scope?.read().restaurants.find(r => r.id === credentials.id);
      if (!profile) fail(401, 'La cuenta no está disponible.');
      await start(req, res, credentials.id);
      return publicRestaurant(profile);
    },
    async required(req) {
      const token = sessionId(req);
      const restaurantId = token && await store.getSession(token);
      if (!restaurantId) fail(401, 'Inicia sesión para abrir el panel.');
      return restaurantId;
    },
    async logout(req, res) {
      const token = sessionId(req);
      if (token) await store.deleteSession(token);
      res.setHeader('Set-Cookie', cookie(req, '', 0));
    }
  };
}
