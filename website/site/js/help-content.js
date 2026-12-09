// Help center articles (static content, not sample data).

export const HELP_CATEGORIES = [
  'Download & install',
  'Updates',
  'Licensing',
  'Cloud',
  'Backups',
  'Phone app'
];

export const HELP_ARTICLES = [
  {
    slug: 'install-windows',
    title: 'How to install Showroom Pulse on Windows 10 or 11',
    category: 'Download & install',
    summary: 'Download the setup file, run the installer, and open your showroom PC workspace in under 3 minutes.',
    url: '/help/install-update/#install-windows',
    keywords: 'install download setup windows 10 11 exe'
  },
  {
    slug: 'installer-wont-open',
    title: "Installer won't open",
    category: 'Download & install',
    summary: 'Fix Windows SmartScreen prompts, antivirus blocks, or incomplete setup downloads.',
    url: '/help/installer-wont-open/',
    keywords: 'smartscreen defender blocked open installer wont run crash'
  },
  {
    slug: 'get-your-license',
    title: 'How activation works without a license key',
    category: 'Licensing',
    summary: 'Send your PC ID from the app or via WhatsApp — Showroom Pulse unlocks automatically once approved.',
    url: '/help/install-update/#get-license',
    keywords: 'license key trial activate pc id whatsapp lifetime'
  },
  {
    slug: 'pc-id-changed',
    title: 'My PC ID changed',
    category: 'Licensing',
    summary: 'What to do after replacing a motherboard or reinstalling Windows on your showroom PC.',
    url: '/help/pc-id-changed/',
    keywords: 'pc id changed hardware motherboard unauthorized format pc'
  },
  {
    slug: 'update-windows',
    title: 'Update to the latest Windows version safely',
    category: 'Updates',
    summary: 'Check for updates in Settings -> Updates while keeping your local database and photos untouched.',
    url: '/help/install-update/#update-windows',
    keywords: 'update upgrade newer version database safe checkpoint'
  },
  {
    slug: 'setup-cloud',
    title: 'Set up Cloud and pair your Android owner app',
    category: 'Cloud',
    summary: 'Turn on Cloud sync on Windows and pair phones with a QR code scan.',
    url: '/help/install-update/#setup-cloud',
    keywords: 'cloud sync qr pair phone android setup'
  },
  {
    slug: 'backups-checkpoints',
    title: 'Automatic checkpoints and manual backups',
    category: 'Backups',
    summary: 'Restore a weekly snapshot or export a database copy from Documents\\ShowroomPulse.',
    url: '/help/install-update/#update-windows',
    keywords: 'backup restore checkpoint isar database documents'
  },
  {
    slug: 'install-android',
    title: 'Install the Android owner companion app',
    category: 'Phone app',
    summary: 'Check phone availability, QR pairing rules, masked CNIC view, and read-only safety.',
    url: '/help/install-update/#install-android',
    keywords: 'android phone google play companion read-only cnic'
  }
];
