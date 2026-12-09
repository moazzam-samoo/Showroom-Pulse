import fs from 'node:fs/promises';
import path from 'node:path';
import sharp from 'sharp';

const WEBSITE_DIR = path.resolve(import.meta.dirname, '..');
const SOURCE_DIR = path.resolve(WEBSITE_DIR, '..', 'assets', 'screenshots');
const OUT_DIR = path.resolve(WEBSITE_DIR, 'shared', 'assets', 'screenshots');

const ITEMS = [
  { src: 'Dashboard.png', out: 'dashboard.webp', maxWidth: 1280, kind: 'desktop' },
  { src: 'inventory.png', out: 'inventory.webp', maxWidth: 1280, kind: 'desktop' },
  { src: 'installments.png', out: 'installments.webp', maxWidth: 1280, kind: 'desktop' },
  { src: 'reports.png', out: 'reports.webp', maxWidth: 1280, kind: 'desktop' },
  { src: path.join('mobile', 'welcome.jpg'), out: 'mobile-welcome.webp', maxWidth: 540, kind: 'mobile' },
  { src: path.join('mobile', 'customer.jpg'), out: 'mobile-customer.webp', maxWidth: 540, kind: 'mobile' },
  { src: path.join('mobile', 'investment.jpg'), out: 'mobile-investment.webp', maxWidth: 540, kind: 'mobile' },
  { src: path.join('mobile', 'settings.jpg'), out: 'mobile-settings.webp', maxWidth: 540, kind: 'mobile' }
];

async function main() {
  await fs.mkdir(OUT_DIR, { recursive: true });
  const manifest = [];

  for (const item of ITEMS) {
    const inputPath = path.join(SOURCE_DIR, item.src);
    const outputPath = path.join(OUT_DIR, item.out);

    const info = await sharp(inputPath)
      .resize({ width: item.maxWidth, withoutEnlargement: true })
      .webp({ quality: 82, effort: 5 })
      .toFile(outputPath);

    manifest.push({
      filename: item.out,
      kind: item.kind,
      width: info.width,
      height: info.height,
      bytes: info.size
    });
    console.log(`${item.out}: ${info.width}x${info.height} (${(info.size / 1024).toFixed(1)} KB)`);
  }

  await fs.writeFile(
    path.join(OUT_DIR, 'manifest.json'),
    JSON.stringify(manifest, null, 2) + '\n',
    'utf8'
  );
  console.log('Wrote manifest.json');
}

main().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
