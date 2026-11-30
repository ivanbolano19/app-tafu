import { createServer } from 'node:http';
import { createReadStream, existsSync, statSync } from 'node:fs';
import { extname, resolve, sep } from 'node:path';
import { createApi } from './server/api.mjs';
import { responseHeaders } from './server/compartido/security.mjs';
import { openStorage, project } from './server/compartido/storage.mjs';

const mime = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.svg': 'image/svg+xml', '.png': 'image/png', '.ico': 'image/x-icon', '.json': 'application/json; charset=utf-8', '.wasm': 'application/wasm', '.woff2': 'font/woff2', '.ttf': 'font/ttf', '.otf': 'font/otf' };
const flutterWeb = resolve(project, 'build', 'web');
const dist = existsSync(resolve(flutterWeb, 'index.html')) ? flutterWeb : resolve(project, 'dist');
const ready = openStorage();
const storage = await ready;
await storage.health();
const api = createApi(ready);
const host = process.env.HOST || '127.0.0.1';
const port = Number(process.env.PORT || 4173);

createServer({ requestTimeout: 30_000, headersTimeout: 15_000 }, (req, res) => api(req, res, () => {
  responseHeaders(res, { csp: true });
  let asset;
  try { asset = resolve(dist, '.' + decodeURIComponent(new URL(req.url, 'http://localhost').pathname)); }
  catch { res.writeHead(400).end(); return; }
  if (asset !== dist && !asset.startsWith(dist + sep)) { res.writeHead(403).end(); return; }
  if (asset.endsWith('.map') || asset.slice(dist.length).split(sep).some(segment => segment.startsWith('.'))) { res.writeHead(404).end(); return; }
  if (!existsSync(asset) || !statSync(asset).isFile()) {
    if (extname(asset)) { res.writeHead(404).end(); return; }
    asset = resolve(dist, 'index.html');
  }
  if (!existsSync(asset)) { res.writeHead(503).end('Ejecuta npm run build.'); return; }
  res.writeHead(200, { 'Content-Type': mime[extname(asset)] || 'application/octet-stream', 'Cache-Control': 'no-cache' });
  if (req.method === 'HEAD') res.end();
  else createReadStream(asset).on('error', () => res.destroy()).pipe(res);
})).listen(port, host, () => console.log(`Tafu · http://${host}:${port}`));
