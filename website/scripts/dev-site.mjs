import fs from 'node:fs/promises';
import http from 'node:http';
import path from 'node:path';

const WEBSITE_DIR = path.resolve(import.meta.dirname, '..');
const PORT = Number(process.env.PORT || 4173);
// HOST=0.0.0.0 lets a phone on the same Wi-Fi open it (manual testing); default stays local only.
const HOST = process.env.HOST || '127.0.0.1';
// SERVE=dist serves the built site (npm run build = live Firebase data) instead of site/ (sample data).
const SITE_ROOT = process.env.SERVE === 'dist' ? 'dist' : 'site';

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.webp': 'image/webp',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.woff2': 'font/woff2',
  '.ico': 'image/x-icon'
};

async function exists(filePath) {
  try {
    const stat = await fs.stat(filePath);
    return stat.isFile();
  } catch {
    return false;
  }
}

async function resolveTarget(urlPathname) {
  const cleanPath = decodeURIComponent(urlPathname.split('?')[0]);

  if (cleanPath === '/gallery' || cleanPath === '/gallery/') {
    return path.join(WEBSITE_DIR, 'shared', 'gallery', 'index.html');
  }

  if (cleanPath === '/admin' || cleanPath.startsWith('/admin/')) {
    const adminDistDir = path.join(WEBSITE_DIR, 'dist', 'admin');
    const rel = cleanPath === '/admin' ? '' : cleanPath.slice('/admin/'.length);
    const adminCandidate = path.resolve(adminDistDir, rel);
    if (adminCandidate.startsWith(adminDistDir) && (await exists(adminCandidate))) {
      return adminCandidate;
    }
    const adminIndex = path.join(adminDistDir, 'index.html');
    if (await exists(adminIndex)) return adminIndex;
    return null;
  }

  if (cleanPath.startsWith('/shared/')) {
    const rel = cleanPath.slice('/shared/'.length);
    const candidate = path.resolve(WEBSITE_DIR, 'shared', rel);
    if (!candidate.startsWith(path.join(WEBSITE_DIR, 'shared'))) return null;
    if (await exists(candidate)) return candidate;
    const indexCandidate = path.join(candidate, 'index.html');
    if (await exists(indexCandidate)) return indexCandidate;
    return null;
  }

  const siteDir = path.join(WEBSITE_DIR, SITE_ROOT);
  const rel = cleanPath.replace(/^\/+/, '');
  const siteCandidate = path.resolve(siteDir, rel);
  if (siteCandidate.startsWith(siteDir)) {
    if (await exists(siteCandidate)) return siteCandidate;
    const indexCandidate = path.join(siteCandidate, 'index.html');
    if (await exists(indexCandidate)) return indexCandidate;
  }

  return null;
}

const server = http.createServer(async (req, res) => {
  try {
    const url = new URL(req.url || '/', `http://localhost:${PORT}`);

    if (url.pathname === '/' && !(await exists(path.join(WEBSITE_DIR, SITE_ROOT, 'index.html')))) {
      res.writeHead(302, { Location: '/shared/gallery/' });
      res.end();
      return;
    }

    // Live build: Firebase config comes from Hosting's reserved URL; locally, ask the live site for it.
    if (SITE_ROOT === 'dist' && url.pathname === '/__/firebase/init.json') {
      const r = await fetch('https://showroompulse.web.app/__/firebase/init.json');
      res.writeHead(r.status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
      res.end(await r.text());
      return;
    }

    const filePath = await resolveTarget(url.pathname);
    if (!filePath) {
      const notFound = path.join(WEBSITE_DIR, SITE_ROOT, '404.html');
      if (await exists(notFound)) {
        const html = await fs.readFile(notFound);
        res.writeHead(404, { 'Content-Type': 'text/html; charset=utf-8' });
        res.end(html);
        return;
      }
      res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end('Not found');
      return;
    }

    const ext = path.extname(filePath).toLowerCase();
    const mime = MIME_TYPES[ext] || 'application/octet-stream';
    const data = await fs.readFile(filePath);
    res.writeHead(200, {
      'Content-Type': mime,
      'Cache-Control': 'no-store'
    });
    res.end(data);
  } catch (err) {
    res.writeHead(500, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end(`Server error: ${err.message}`);
  }
});

server.listen(PORT, HOST, () => {
  console.log(`Showroom Pulse dev server listening on http://${HOST}:${PORT}`);
  console.log(`Gallery URL: http://127.0.0.1:${PORT}/shared/gallery/`);
});
