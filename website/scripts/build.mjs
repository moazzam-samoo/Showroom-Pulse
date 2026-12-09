import fs from 'node:fs/promises';
import path from 'node:path';
import { execSync } from 'node:child_process';

const WEBSITE_DIR = path.resolve(import.meta.dirname, '..');
const DIST_DIR = path.join(WEBSITE_DIR, 'dist');
const SHARED_DIR = path.join(WEBSITE_DIR, 'shared');
const SITE_DIR = path.join(WEBSITE_DIR, 'site');
const ADMIN_DIR = path.join(WEBSITE_DIR, 'admin');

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
    execSync('npm --prefix admin run build', {
      cwd: WEBSITE_DIR,
      stdio: 'inherit'
    });
  }

  console.log('Build complete: website/dist/');
}

main().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
