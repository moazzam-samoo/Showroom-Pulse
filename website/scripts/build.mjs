import fs from 'node:fs/promises';
import path from 'node:path';
import { execSync } from 'node:child_process';

const WEBSITE_DIR = path.resolve(import.meta.dirname, '..');
const DIST_DIR = path.join(WEBSITE_DIR, 'dist');
const SHARED_DIR = path.join(WEBSITE_DIR, 'shared');
const SITE_DIR = path.join(WEBSITE_DIR, 'site');
const ADMIN_DIR = path.join(WEBSITE_DIR, 'admin');

// `npm run build` is the production build: no sample data may ship (plan §12.6).
// `npm run build:preview` keeps fixtures and preview-only notes for the preview channel.
const PREVIEW = process.argv.includes('--preview');
// Strings that only exist in sample data: site/js/fixtures.js and the admin mock store.
const FIXTURE_MARKERS = ['__SP_FIXTURE_DATA__', 'sp_admin_mock_v1'];

async function listFiles(dir) {
  const out = [];
  for (const entry of await fs.readdir(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) out.push(...(await listFiles(full)));
    else out.push(full);
  }
  return out;
}

// Removes elements marked data-preview-only (one line each), e.g. the privacy "Draft" badge.
async function stripPreviewOnly() {
  for (const file of await listFiles(DIST_DIR)) {
    if (!file.endsWith('.html')) continue;
    const html = await fs.readFile(file, 'utf8');
    const next = html.replace(/^[ \t]*<[^>\n]*data-preview-only[^\n]*\n/gm, '');
    if (next !== html) await fs.writeFile(file, next);
  }
}

async function findFixtures() {
  const hits = [];
  for (const file of await listFiles(DIST_DIR)) {
    if (!/\.(html|js|css|json)$/.test(file)) continue;
    const text = await fs.readFile(file, 'utf8');
    for (const marker of FIXTURE_MARKERS) {
      if (text.includes(marker)) hits.push(`${path.relative(WEBSITE_DIR, file)} (${marker})`);
    }
  }
  return hits;
}

async function exists(target) {
  try {
    await fs.access(target);
    return true;
  } catch {
    return false;
  }
}

async function main() {
  await fs.rm(DIST_DIR, { recursive: true, force: true });
  await fs.mkdir(DIST_DIR, { recursive: true });

  if (await exists(SITE_DIR)) {
    await fs.cp(SITE_DIR, DIST_DIR, { recursive: true });
    console.log('Copied site/ -> dist/');
  }

  await fs.cp(SHARED_DIR, path.join(DIST_DIR, 'shared'), { recursive: true });
  console.log('Copied shared/ -> dist/shared/');

  if (await exists(path.join(ADMIN_DIR, 'package.json'))) {
    console.log('Building admin/ -> dist/admin/...');
    // production → src/data/live (Firebase); preview → src/data/mock (sample data)
    execSync(`npm --prefix admin run build${PREVIEW ? ' -- --mode preview' : ''}`, {
      cwd: WEBSITE_DIR,
      stdio: 'inherit'
    });
  }

  if (PREVIEW) {
    console.log('Build complete (preview, sample data included): website/dist/');
    return;
  }

  // Production pages read Firebase: the live source replaces the sample one.
  const jsDir = path.join(DIST_DIR, 'js');
  if (await exists(path.join(jsDir, 'data-live.js'))) {
    await fs.copyFile(path.join(jsDir, 'data-live.js'), path.join(jsDir, 'data-source.js'));
    await fs.rm(path.join(jsDir, 'data-live.js'));
    await fs.rm(path.join(jsDir, 'fixtures.js'), { force: true });
  }

  await stripPreviewOnly();
  const hits = await findFixtures();
  if (hits.length) {
    console.error('Production build refused: sample data found (plan §12.6). Use npm run build:preview for the preview channel.');
    for (const hit of hits) console.error(`  ${hit}`);
    process.exitCode = 1;
    return;
  }
  console.log('Build complete (production): website/dist/');
}

main().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
