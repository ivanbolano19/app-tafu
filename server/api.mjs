import { clientRoutes } from './cliente/rutas.mjs';
import { fail, json } from './compartido/http.mjs';
import { checkOrigin, clientAddress, limiter, responseHeaders } from './compartido/security.mjs';
import { openStorage } from './compartido/storage.mjs';
import { accounts } from './restaurante/acceso/accounts.mjs';
import { readPhoto } from './restaurante/fotos/archivos.mjs';
import { restaurantRoutes } from './restaurante/rutas.mjs';

export function createApi(ready = openStorage()) {
  const context = ready.then(store => ({ store, users: accounts(store) }));
  const limit = limiter();
  return async (req, res, next) => {
    let url;
    try { url = new URL(req.url, 'http://localhost'); }
    catch { return json(res, 400, 'Solicitud no válida.'); }
    const path = url.pathname;
    if (!path.startsWith('/api/') && !path.startsWith('/uploads/')) return next();
    responseHeaders(res);
    try {
      checkOrigin(req);
      const { store, users } = await context;
      if (/^\/api\/cliente\/[a-z0-9-]+\/pedidos$/.test(path) && req.method === 'POST') limit('order:' + path + ':' + clientAddress(req), 160, 120);
      if (path === '/api/restaurante/fotos' && req.method === 'POST') limit('photo:' + await users.required(req), 40, 600);
      if (path.startsWith('/uploads/')) return await readPhoto(store, users, req, res, path);
      if (path === '/api/health' && req.method === 'GET') return json(res, 200, { app: 'tafu', version: 3 });
      if (path === '/api/cartas' || path.startsWith('/api/cliente/')) return await clientRoutes(store, req, res, path);
      if (path.startsWith('/api/restaurante/')) return await restaurantRoutes(store, users, req, res, url);
      fail(404, 'Ruta no encontrada.');
    } catch (error) {
      if (!error.status) console.error('Error de solicitud:', error.code || error.name);
      if (res.headersSent) return res.destroy();
      json(res, error.status || 500, error.status ? error.message : 'Ocurrió un error. Intenta de nuevo.');
    }
  };
}
