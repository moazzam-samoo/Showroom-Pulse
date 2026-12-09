import 'dart:io';
import 'dart:math';

import 'package:args/args.dart';
import 'package:http/http.dart' as http;
import 'package:license_admin/auth_admin.dart';
import 'package:license_admin/license_admin.dart';
import 'package:license_admin/payment_proof_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/release.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:showroom_license/showroom_license.dart';

/// Showroom Pulse license tool (developer only).
///
///   dart run bin/license_admin.dart keygen
///   dart run bin/license_admin.dart issue --showroom "Tahir Motors" \
///       --device <PC ID> --until +12m [--plan online --branches 3] \
///       [--feature custom-report] [--publish --service-account sa.json]
///   dart run bin/license_admin.dart inspect <file.lic | code>
///   dart run bin/license_admin.dart workspace-seed <ws-id> [--records 5]   (manual testing)
///   dart run bin/license_admin.dart workspace-count <ws-id>
///   dart run bin/license_admin.dart cleanup [--service-account sa.json]   (nightly on GitHub)
///   dart run bin/license_admin.dart update-keygen | update-public-key
///   dart run bin/license_admin.dart release --setup C:\InnoSetup\Output\ShowroomPulse_Setup_v1.0.7.exe
///       [--min-build 1] [--publish]   (dry run without --publish)
String get defaultKeyPath {
  final home = Platform.environment['USERPROFILE'] ??
      Platform.environment['HOME'] ??
      '.';
  return '$home${Platform.pathSeparator}.showroom_pulse${Platform.pathSeparator}license_signing.key';
}

/// The update key signs release manifests. It is NOT the license key: a leak
/// of one never lets anyone forge the other.
String get defaultUpdateKeyPath => File(defaultKeyPath).parent.uri.resolve('update_signing.key').toFilePath();

Future<void> main(List<String> argv) async {
  final parser = ArgParser()
    ..addOption('key', help: 'Signing key file', defaultsTo: defaultKeyPath)
    ..addFlag('help', abbr: 'h', negatable: false);
  parser.addCommand('keygen');
  parser.addCommand('public-key');
  parser.addCommand('issue', ArgParser()
    ..addOption('showroom', help: 'Showroom name')
    ..addMultiOption('device', help: 'PC id (repeat for more PCs)')
    ..addOption('until', help: 'YYYY-MM-DD, +<days>d or +<months>m')
    ..addOption('plan', allowed: ['offline', 'online'], defaultsTo: 'offline')
    ..addOption('branches', defaultsTo: '1')
    ..addMultiOption('feature', help: 'Custom feature key (repeatable)')
    ..addOption('id', help: 'Keep an existing license id when renewing')
    ..addOption('out', help: 'Folder for the .lic file', defaultsTo: '.')
    ..addFlag('publish', help: 'Upload to Firestore licenses/<PC id>')
    ..addOption('service-account', help: 'Firebase service account JSON'));
  parser.addCommand('inspect');
  parser.addCommand('workspace-seed', ArgParser()..addOption('records', defaultsTo: '5'));
  parser.addCommand('workspace-count');
  parser.addCommand('cleanup', ArgParser()
    ..addOption('service-account')
    ..addFlag('names', defaultsTo: true, help: 'Print showroom names (off on GitHub)'));
  parser.addCommand('website-admin', ArgParser()
    ..addOption('email', help: 'The Website Admin login (not a showroom owner email)')
    ..addOption('role', allowed: ['publisher', 'editor', 'none'], defaultsTo: 'publisher')
    ..addFlag('create', help: 'Create the login if it does not exist (password set with "Forgot password")')
    ..addOption('service-account'));
  parser.addCommand('update-keygen');
  parser.addCommand('update-public-key');
  parser.addCommand('release', ArgParser()
    ..addOption('setup', help: 'The built setup .exe (Inno Setup output)')
    ..addOption('repo-root', help: 'Folder with pubspec.yaml and installer/setup.iss', defaultsTo: '../..')
    ..addOption('min-build', help: 'Builds older than this must update', defaultsTo: '1')
    ..addOption('update-key', defaultsTo: defaultUpdateKeyPath)
    ..addFlag('publish', help: 'Upload to GitHub, check it, write the verified artifact (default: dry run)')
    ..addOption('service-account'));
  parser.addCommand('doctor', ArgParser()
    ..addOption('service-account')
    ..addOption('api-key', help: 'Web API key from lib/firebase_options.dart')
    ..addFlag('write-test', help: 'Write, read and delete a scratch document'));

  final ArgResults args;
  try {
    args = parser.parse(argv);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 64;
    return;
  }
  final command = args.command;
  if (args['help'] == true || command == null) {
    stdout.writeln('Commands: keygen | public-key | issue | inspect | doctor | workspace-seed | workspace-count | cleanup | website-admin | update-keygen | update-public-key | release\n${parser.usage}');
    stdout.writeln('issue options:\n${parser.commands['issue']!.usage}');
    return;
  }
  final keyFile = File(args['key'] as String);

  try {
    switch (command.name) {
      case 'keygen':
        final keys = createKeyFile(keyFile);
        stdout.writeln('Signing key saved to ${keyFile.path}');
        stdout.writeln('BACK IT UP (USB / password manager). Never commit or share it.');
        stdout.writeln('Public key for the app (license_public_key.dart):\n${keys.publicKey}');
      case 'public-key':
        stdout.writeln(LicenseKeys.fromPrivateKey(keyFile.readAsStringSync()).publicKey);
      case 'issue':
        await _issue(command, keyFile);
      case 'inspect':
        _inspect(command, keyFile);
      case 'doctor':
        await _doctor(command);
      case 'cleanup':
        await _cleanup(command);
      case 'website-admin':
        await _websiteAdmin(command);
      case 'update-keygen':
        final file = File(defaultUpdateKeyPath);
        final keys = createKeyFile(file);
        stdout.writeln('Update signing key saved to ${file.path}');
        stdout.writeln('BACK IT UP with the license key. Never commit or share it.');
        stdout.writeln('Update public key for the app (Phase 5 updater):\n${keys.publicKey}');
      case 'update-public-key':
        stdout.writeln(LicenseKeys.fromPrivateKey(File(defaultUpdateKeyPath).readAsStringSync()).publicKey);
      case 'release':
        await _release(command);
      case 'workspace-seed' || 'workspace-count':
        await _workspace(command);
    }
  } on Object catch (e) {
    stderr.writeln('Error: $e');
    exitCode = 1;
  }
}

Future<void> _issue(ArgResults a, File keyFile) async {
  if (!keyFile.existsSync()) {
    throw StateError('No signing key at ${keyFile.path}. Run "keygen" first.');
  }
  final data = buildLicense(
    showroom: (a['showroom'] as String?) ?? '',
    devices: a['device'] as List<String>,
    until: (a['until'] as String?) ?? '',
    plan: LicensePlan.values.byName(a['plan'] as String),
    branches: int.tryParse(a['branches'] as String) ?? 0,
    features: a['feature'] as List<String>,
    licenseId: a['id'] as String?,
  );
  final token = LicenseToken.sign(data, keyFile.readAsStringSync());
  final safeName = data.showroom.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
  final out = File('${a['out']}${Platform.pathSeparator}${safeName}_${data.licenseId}.lic');
  out.writeAsStringSync(token);
  stdout.writeln(describe(data));
  stdout.writeln('\nLicense file: ${out.path}');
  stdout.writeln('Renewal code (send by WhatsApp; paste in Settings → License):\n$token\n');

  if (a['publish'] == true) {
    final saPath = (a['service-account'] as String?) ?? defaultServiceAccountPath;
    final fs = await connectFirestore(File(saPath));
    try {
      await publishLicense(fs.store, token: token, data: data);
    } finally {
      fs.client.close();
    }
    stdout.writeln('Published. The app picks it up on its next online check '
        '(start, or every 6 hours), or at once with "Check online".');
  }
}

String get defaultServiceAccountPath =>
    File(defaultKeyPath).parent.uri.resolve('firebase-admin.json').toFilePath();

/// Read-only health check of the Firebase connection.
Future<void> _doctor(ArgResults a) async {
  final saPath = (a['service-account'] as String?) ?? defaultServiceAccountPath;
  final fs = await connectFirestore(File(saPath));
  try {
    stdout.writeln('Project            ${fs.projectId}');
    stdout.writeln('allowed_devices    ${(await fs.store.list('allowed_devices')).length} (old PCs)');
    stdout.writeln('licenses           ${(await fs.store.list('licenses')).length}');
    stdout.writeln('showrooms          ${(await fs.store.list('showrooms')).length}');
    if (a['write-test'] == true) {
      final id = 'probe-${DateTime.now().millisecondsSinceEpoch}';
      await fs.store.set('license_manager_selftest/$id', {'ok': true, 'at': DateTime.now().toUtc()});
      final read = await fs.store.get('license_manager_selftest/$id');
      final added = await fs.store.add('license_manager_selftest/$id/history', {'n': 1});
      final sub = await fs.store.list('license_manager_selftest/$id/history');
      await fs.store.delete('license_manager_selftest/$id/history/$added');
      await fs.store.delete('license_manager_selftest/$id');
      final gone = await fs.store.get('license_manager_selftest/$id');
      stdout.writeln('Write test         ${read?['ok'] == true && sub.length == 1 && gone == null ? 'OK (set, get, add, list, delete)' : 'FAILED'}');
    }
    final apiKey = a['api-key'] as String?;
    if (apiKey != null) {
      final plain = http.Client();
      final ok = await clientCanReadLicenses(plain, projectId: fs.projectId, apiKey: apiKey);
      plain.close();
      stdout.writeln('App can read licenses: ${ok == null ? 'unknown' : ok ? 'yes' : 'NO - add the Firestore rule'}');
    }
  } finally {
    fs.client.close();
  }
}

/// Deletes the online copy of every unpaid trial past its delete date
/// (plan §4.6). Run every night by .github/workflows/cloud-cleanup.yml.
Future<void> _cleanup(ArgResults a) async {
  final saPath = (a['service-account'] as String?) ?? defaultServiceAccountPath;
  final fs = await connectFirestore(File(saPath));
  try {
    final subs = SubscriptionRepository(fs.store, PlanRepository(fs.store));
    // A payment waiting for the check keeps its copy; old receipt pictures go.
    await PaymentProofRepository(fs.store, subs).beforeCleanup();
    await subs.removeOldPairings();
    final done = await subs.cleanup();
    stdout.writeln(SubscriptionRepository.report(done, names: a['names'] as bool));
  } finally {
    fs.client.close();
  }
}

/// Signs a Windows release; with --publish uploads and records it (Phase 3.2).
Future<void> _release(ArgResults a) async {
  final setupPath = a['setup'] as String?;
  if (setupPath == null) throw ArgumentError('release --setup <ShowroomPulse_Setup_vX.Y.Z.exe> [--min-build n] [--publish]');
  final root = Directory(a['repo-root'] as String);
  final version = readAppVersion(
    pubspec: File('${root.path}/pubspec.yaml').readAsStringSync(),
    setupIss: File('${root.path}/installer/setup.iss').readAsStringSync(),
    appVersionDart: File('${root.path}/lib/app/core/app_version.dart').readAsStringSync(),
  );
  final setupFile = File(setupPath);
  final expectedName = 'ShowroomPulse_Setup_v${version.version}.exe';
  if (setupFile.uri.pathSegments.last != expectedName) {
    throw ReleaseException('The setup is named ${setupFile.uri.pathSegments.last}; for ${version.version} it must be $expectedName. Build the installer again.');
  }
  final setup = setupFile.readAsBytesSync();
  final plan = planRelease(
    version: version,
    setup: setup,
    privateKey: File(a['update-key'] as String).readAsStringSync(),
    minSupportedBuild: int.parse(a['min-build'] as String),
  );
  stdout.writeln(plan.describe());
  if (a['publish'] != true) {
    stdout.writeln('\nDry run: nothing uploaded or written. Add --publish to release it.');
    return;
  }
  final token = Platform.environment['GITHUB_TOKEN'] ?? await _gitCredentialToken();
  if (token == null || token.isEmpty) throw const ReleaseException('Set GITHUB_TOKEN (or sign in to github.com with git) to upload.');
  final saPath = (a['service-account'] as String?) ?? defaultServiceAccountPath;
  final fs = await connectFirestore(File(saPath));
  final gh = http.Client();
  try {
    await publishRelease(plan, setup, host: GitHubReleaseHost(gh, token), store: fs.store, now: DateTime.now());
    stdout.writeln('\nUploaded, downloaded back and matched. Recorded windows_release_artifacts/${plan.artifactId}.');
    stdout.writeln('Now open the Website Admin, write the notes and publish ${version.version}.');
  } finally {
    gh.close();
    fs.client.close();
  }
}

/// The github.com token git already keeps (Windows credential manager).
Future<String?> _gitCredentialToken() async {
  final p = await Process.start('git', ['credential', 'fill']);
  p.stdin.write('protocol=https\nhost=github.com\n\n');
  await p.stdin.close();
  final out = await p.stdout.transform(const SystemEncoding().decoder).join();
  await p.exitCode;
  for (final line in out.split('\n')) {
    if (line.startsWith('password=')) return line.substring(9).trim();
  }
  return null;
}

/// Gives a login the Website Admin role (claims read by firebase/firestore.rules).
Future<void> _websiteAdmin(ArgResults a) async {
  final email = (a['email'] as String?)?.trim() ?? '';
  if (!email.contains('@')) throw ArgumentError('website-admin --email <login> [--role publisher|editor|none] [--create]');
  final role = WebsiteRole.values.byName(a['role'] as String);
  final saPath = (a['service-account'] as String?) ?? defaultServiceAccountPath;
  final fs = await connectFirestore(File(saPath));
  try {
    final auth = AuthAdmin(fs.client, projectId: fs.projectId);
    var user = await auth.userByEmail(email);
    if (user == null) {
      if (a['create'] != true) throw StateError('No login $email. Add --create to make it.');
      // a random password nobody knows: the owner sets one with "Forgot password" on /admin/
      final rnd = Random.secure();
      final password = List.generate(32, (_) => rnd.nextInt(36).toRadixString(36)).join();
      await auth.createUser(email, password);
      user = await auth.userByEmail(email);
      stdout.writeln('Created $email. Open /admin/, choose "Forgot password" and set the password from the email.');
    }
    await auth.setWebsiteRole(user!.uid, role);
    stdout.writeln(role == WebsiteRole.none
        ? '$email has no Website Admin role now.'
        : '$email is a website ${role.name} now. Sign out and in again on /admin/ to use it.');
  } finally {
    fs.client.close();
  }
}

/// Manual testing of the Online tab: sample data in a workspace, and a count.
Future<void> _workspace(ArgResults a) async {
  if (a.rest.isEmpty) throw ArgumentError('${a.name} <ws-id>');
  final id = a.rest.first;
  final fs = await connectFirestore(File(defaultServiceAccountPath));
  try {
    final subs = SubscriptionRepository(fs.store, PlanRepository(fs.store));
    if (a.name == 'workspace-seed') {
      await subs.seedTestData(id, records: int.tryParse(a['records'] as String) ?? 5);
    }
    stdout.writeln('$id: ${await subs.cloudDocCount(id)} documents in the cloud');
  } finally {
    fs.client.close();
  }
}

void _inspect(ArgResults a, File keyFile) {
  if (a.rest.isEmpty) throw ArgumentError('inspect <file.lic | code>');
  final input = a.rest.first;
  final token = File(input).existsSync() ? File(input).readAsStringSync() : input;
  final pub = LicenseKeys.fromPrivateKey(keyFile.readAsStringSync()).publicKey;
  final data = LicenseToken.verify(token, pub);
  stdout.writeln('Genuine (signed with ${keyFile.path}).\n${describe(data)}');
}
// Authored by: Moazzam Samoo
