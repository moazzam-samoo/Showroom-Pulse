import fs from 'node:fs/promises';
import path from 'node:path';

const WEBSITE_DIR = path.resolve(import.meta.dirname, '..');
const DIST_DIR = path.join(WEBSITE_DIR, 'dist');

const BANNED_HOSTS = [
  'fonts.googleapis.com',
  'fonts.gstatic.com',
  'cdn.jsdelivr.net',
  'unpkg.com',
  'cdnjs.cloudflare.com'
];

async function listHtmlFiles(dir) {
  const entries = await fs.readdir(dir, { withFileTypes: true });
  const files = [];
  for (const entry of entries) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      files.push(...(await listHtmlFiles(full)));
    } else if (entry.isFile() && entry.name.endsWith('.html')) {
      files.push(full);
    }
  }
  return files;
}

async function exists(target) {
  try {
    await fs.access(target);
    return true;
  } catch {
    return false;
  }
}

function collectIds(html) {
  const ids = new Set();
  const re = /\bid=["']([^"']+)["']/gi;
  let m;
  while ((m = re.exec(html)) !== null) {
    ids.add(m[1]);
  }
  return ids;
}

async function main() {
  if (!(await exists(DIST_DIR))) {
    throw new Error('website/dist does not exist. Run `npm run build` first.');
  }

  const htmlFiles = await listHtmlFiles(DIST_DIR);
  if (!htmlFiles.length) {
    throw new Error('No HTML files found inside website/dist.');
  }

  const errors = [];
  const fileIdsCache = new Map();

  for (const htmlFile of htmlFiles) {
    const html = await fs.readFile(htmlFile, 'utf8');
    fileIdsCache.set(htmlFile, collectIds(html));
  }

  for (const htmlFile of htmlFiles) {
    const html = await fs.readFile(htmlFile, 'utf8');
    const relFromDist = path.relative(DIST_DIR, htmlFile).replace(/\\/g, '/');

    for (const host of BANNED_HOSTS) {
      if (html.includes(host)) {
        errors.push(`${relFromDist}: references banned external CDN host "${host}"`);
      }
    }

    const attrRe = /\b(?:href|src)=["']([^"']+)["']/gi;
    let m;
    while ((m = attrRe.exec(html)) !== null) {
      const ref = m[1].trim();
      if (
        !ref ||
        ref.startsWith('http://') ||
        ref.startsWith('https://') ||
        ref.startsWith('mailto:') ||
        ref.startsWith('tel:') ||
        ref.startsWith('data:') ||
        ref.startsWith('javascript:')
      ) {
        continue;
      }

      const [rawPath, hash] = ref.split('#');
      if (!rawPath && hash) {
        const ids = fileIdsCache.get(htmlFile);
        if (!ids.has(hash)) {
          errors.push(`${relFromDist}: missing in-page anchor "#${hash}"`);
        }
        continue;
      }

      const cleanTargetPath = rawPath.split('?')[0];
      let resolved;
      if (cleanTargetPath.startsWith('/')) {
        resolved = path.join(DIST_DIR, cleanTargetPath.slice(1));
      } else {
        resolved = path.resolve(path.dirname(htmlFile), cleanTargetPath);
      }

      if (!resolved.startsWith(DIST_DIR)) {
        errors.push(`${relFromDist}: path escapes dist -> ${ref}`);
        continue;
      }

      let targetFile = resolved;
      if (await exists(resolved)) {
        const st = await fs.stat(resolved);
        if (st.isDirectory()) {
          targetFile = path.join(resolved, 'index.html');
        }
      } else if (await exists(path.join(resolved, 'index.html'))) {
        targetFile = path.join(resolved, 'index.html');
      }

      if (!(await exists(targetFile))) {
        errors.push(`${relFromDist}: broken local link/asset "${ref}"`);
        continue;
      }

      if (hash && targetFile.endsWith('.html')) {
        let targetIds = fileIdsCache.get(targetFile);
        if (!targetIds) {
          targetIds = collectIds(await fs.readFile(targetFile, 'utf8'));
          fileIdsCache.set(targetFile, targetIds);
        }
        if (!targetIds.has(hash)) {
          errors.push(`${relFromDist}: broken fragment "#${hash}" in ${ref}`);
        }
      }
    }
  }

  if (errors.length) {
    console.error('Link check failed:\n' + errors.map((e) => ` - ${e}`).join('\n'));
    process.exitCode = 1;
    return;
  }

  console.log(`check-links passed across ${htmlFiles.length} HTML file(s) in website/dist/.`);
}

main().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
