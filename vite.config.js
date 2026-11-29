import { defineConfig } from 'vite';
import { createApi } from './server/api.mjs';

export default defineConfig({
  plugins: [{
    name: 'tafu-api',
    configureServer(server) {
      server.middlewares.use(createApi());
    }
  }]
});
