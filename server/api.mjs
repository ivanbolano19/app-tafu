import { clientRoutes } from './cliente/rutas.mjs';
import { fail, json } from './compartido/http.mjs';
import { openStorage } from './compartido/storage.mjs';
import { accounts } from './restaurante/acceso/accounts.mjs';
import { readPhoto } from './restaurante/fotos/archivos.mjs';
import { publicAddress } from './restaurante/perfil/enlaces.mjs';
import { restaurantRoutes } from './restaurante/rutas.mjs';

export function createApi() {
  const store = openStorage();
  const users = accounts(store);

  return async (req, res, next) => {
    const url = new URL(req.url, 'http://localhost');
    const path = url.pathname;
    const method = req.method;
    if (!path.startsWith('/api/') && !path.startsWith('/uploads/')) return next();
    try {
      if (req.headers.origin && !['GET', 'HEAD'].includes(method)) {
        const origin = new URL(req.headers.origin);
        if (origin.host !== req.headers.host && origin.origin !== publicAddress) fail(403, 'Origen no permitido.');
      }
      if (path.startsWith('/uploads/')) return readPhoto(store, users, req, res, path);
      if (path === '/api/health' && method === 'GET') return json(res, 200, { app: 'tafu', version: 3 });
      if (path === '/api/cartas' || path.startsWith('/api/cliente/')) return await clientRoutes(store, req, res, path);
      if (path.startsWith('/api/restaurante/')) return await restaurantRoutes(store, users, req, res, url);
      fail(404, 'Ruta no encontrada.');
    } catch (error) {
      if (!error.status) console.error(error);
      json(res, error.status || 500, error.status ? error.message : 'Ocurrió un error. Intenta de nuevo.');
    }
  };
}
