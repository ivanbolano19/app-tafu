import { defineConfig } from 'vite';

const isCodespace = process.env.CODESPACES === 'true';
const previewHost = isCodespace && process.env.CODESPACE_NAME && process.env.GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN
  ? `${process.env.CODESPACE_NAME}-5173.${process.env.GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN}`
  : '';

export default defineConfig({
  build: { sourcemap: false },
  server: { port: 5173, strictPort: true, allowedHosts: previewHost ? [previewHost] : [] },
  plugins: [{
    name: 'tafu-api',
    async configureServer(server) {
      if (previewHost && !process.env.TAFU_PUBLIC_URL) process.env.TAFU_PUBLIC_URL = 'https://' + previewHost;
      const { openStorage } = await import('./server/compartido/storage.mjs');
      const { createApi } = await import('./server/api.mjs');
      const store = await openStorage();
      server.middlewares.use(createApi(Promise.resolve(store)));
    }
  }]
});
