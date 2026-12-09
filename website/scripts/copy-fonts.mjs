import fs from 'node:fs/promises';
import path from 'node:path';
import subsetFont from 'subset-font';

const WEBSITE_DIR = path.resolve(import.meta.dirname, '..');
const ROBOTO_DIR = path.join(WEBSITE_DIR, 'node_modules', '@fontsource', 'roboto', 'files');
const MS_WOFF2 = path.join(WEBSITE_DIR, 'node_modules', 'material-symbols', 'material-symbols-outlined.woff2');
const OUT_FONTS_DIR = path.join(WEBSITE_DIR, 'shared', 'fonts');
const PUBLIC_LOGO = path.join(WEBSITE_DIR, 'public', 'assets', 'app_logo.svg');
const OUT_LOGO = path.join(WEBSITE_DIR, 'shared', 'assets', 'app_logo.svg');

const ROBOTO_FILES = [
  'roboto-latin-400-normal.woff2',
  'roboto-latin-500-normal.woff2',
  'roboto-latin-600-normal.woff2',
  'roboto-latin-700-normal.woff2',
  'roboto-symbols-400-normal.woff2'
];

const ICON_LIGATURES = [
  'menu', 'close', 'download', 'arrow_forward', 'arrow_back', 'chevron_right', 'chevron_left',
  'expand_more', 'expand_less', 'check', 'check_circle', 'info', 'warning', 'error',
  'content_copy', 'open_in_new', 'chat', 'phone_android', 'laptop_windows', 'desktop_windows',
  'update', 'help_outline', 'search', 'description', 'inventory_2', 'point_of_sale',
  'payments', 'groups', 'bar_chart', 'account_balance_wallet', 'cloud_sync', 'qr_code_2',
  'verified_user', 'lock', 'visibility', 'visibility_off', 'dashboard', 'rocket_launch',
  'android', 'edit_note', 'photo_library', 'credit_card', 'history', 'support_agent',
  'settings', 'logout', 'add', 'delete', 'upload', 'refresh', 'filter_list', 'schedule',
  'calendar_today', 'star', 'shield', 'gavel', 'person_remove', 'mail', 'call',
  'location_on', 'badge', 'keyboard_arrow_down', 'keyboard_arrow_right', 'arrow_upward',
  'sync_alt', 'store', 'storefront', 'receipt_long', 'workspace_premium', 'build',
  'construction', 'link', 'launch', 'done_all', 'more_vert', 'tune', 'laptop',
  'smartphone', 'cloud_off', 'wifi_off', 'file_download', 'folder_open', 'verified',
  'new_releases', 'article', 'support'
];

async function main() {
  await fs.mkdir(OUT_FONTS_DIR, { recursive: true });
  await fs.mkdir(path.dirname(OUT_LOGO), { recursive: true });

  for (const file of ROBOTO_FILES) {
    const src = path.join(ROBOTO_DIR, file);
    const dst = path.join(OUT_FONTS_DIR, file);
    await fs.copyFile(src, dst);
    const stat = await fs.stat(dst);
    console.log(`Copied ${file}: ${(stat.size / 1024).toFixed(1)} KB`);
  }

  const msOut = path.join(OUT_FONTS_DIR, 'material-symbols-outlined.woff2');
  const msBuffer = await fs.readFile(MS_WOFF2);
  const subsetText =
    Array.from(new Set((ICON_LIGATURES.join(' ') + ' abcdefghijklmnopqrstuvwxyz0123456789_ ').split(''))).join('');

  try {
    const subsetBuf = await subsetFont(msBuffer, subsetText, {
      targetFormat: 'woff2',
      variationAxes: {
        FILL: 0,
        wght: 400,
        GRAD: 0,
        opsz: 24
      }
    });
    await fs.writeFile(msOut, subsetBuf);
    console.log(`Subsetted material-symbols-outlined.woff2: ${(subsetBuf.length / 1024).toFixed(1)} KB`);
  } catch (err) {
    console.warn(`subset-font failed (${err.message}); copying full material-symbols-outlined.woff2`);
    await fs.copyFile(MS_WOFF2, msOut);
    const stat = await fs.stat(msOut);
    console.log(`Copied material-symbols-outlined.woff2: ${(stat.size / 1024).toFixed(1)} KB`);
  }

  await fs.copyFile(PUBLIC_LOGO, OUT_LOGO);
  console.log('Copied app_logo.svg into shared/assets/');
}

main().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
