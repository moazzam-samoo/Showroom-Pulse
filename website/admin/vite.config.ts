import fs from 'node:fs';
import path from 'node:path';
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

const SHARED_DIR = path.resolve(__dirname, '../shared');

const MIME_MAP = {
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.webp': 'image/webp',
  '.woff2': 'font/woff2',
  '.json': 'application/json; charset=utf-8'
};

function serveSharedInDev() {
  return {
    name: 'serve-shared-in-dev',
    configureServer(server) {
      server.middlewares.use('/shared', (req, res, next) => {
        const cleanUrl = (req.url || '/').split('?')[0];
        const target = path.resolve(SHARED_DIR, cleanUrl.replace(/^\/+/, ''));
        if (!target.startsWith(SHARED_DIR) || !fs.existsSync(target) || fs.statSync(target).isDirectory()) {
          next();
          return;
        }
        const ext = path.extname(target).toLowerCase();
        res.setHeader('Content-Type', MIME_MAP[ext] || 'application/octet-stream');
        fs.createReadStream(target).pipe(res);
      });
    }
  };
}

export default defineConfig({
  base: '/admin/',
  plugins: [react(), serveSharedInDev()],
  build: {
    outDir: '../dist/admin',
    emptyOutDir: true
  },
  test: {
    environment: 'jsdom',
    setupFiles: './src/test/setup.ts'
  }
});
